import 'dart:async';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/realtime/realtime_scope.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/widgets.dart';
import '../../data/models.dart';
import '../../data/providers.dart';
import '../help/post_details_screen.dart';

/// Short-lived signed links for private chat photos and files.
final _signedUrlProvider = FutureProvider.family<String, String>(
  (ref, path) => ref.watch(chatRepositoryProvider).signedUrl(path),
);

String _contentType(String name) {
  final ext = name.split('.').last.toLowerCase();
  const types = {
    'jpg': 'image/jpeg',
    'jpeg': 'image/jpeg',
    'png': 'image/png',
    'gif': 'image/gif',
    'webp': 'image/webp',
    'pdf': 'application/pdf',
    'doc': 'application/msword',
    'docx': 'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
    'ppt': 'application/vnd.ms-powerpoint',
    'pptx': 'application/vnd.openxmlformats-officedocument.presentationml.presentation',
    'xlsx': 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
    'txt': 'text/plain',
    'zip': 'application/zip',
  };
  return types[ext] ?? 'application/octet-stream';
}

class ChatScreen extends ConsumerStatefulWidget {
  const ChatScreen({super.key, required this.conversationId});
  final String conversationId;

  @override
  ConsumerState<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends ConsumerState<ChatScreen> {
  final _text = TextEditingController();
  final _scroll = ScrollController();
  RealtimeChannel? _typingChannel;
  Timer? _typingStopTimer, _typingSendThrottle;
  bool _otherTyping = false;
  bool _sending = false, _uploading = false;
  String? _otherId;
  Profile? _other;
  String _myStatus = 'accepted';
  int _lastCount = 0;
  late final StateController<String?> _openConversation;

  SupabaseClient get _c => Supabase.instance.client;
  String get _uid => _c.auth.currentUser?.id ?? '';

  @override
  void initState() {
    super.initState();
    _openConversation = ref.read(openConversationProvider.notifier);
    Future.microtask(() => _openConversation.state = widget.conversationId);
    _load();
    _connectTyping();
  }

  Future<void> _load() async {
    final chat = ref.read(chatRepositoryProvider);
    try {
      final results = await Future.wait([chat.otherMember(widget.conversationId), chat.myStatus(widget.conversationId)]);
      _otherId = results[0];
      _myStatus = results[1] ?? 'accepted';
      if (_otherId != null) _other = await ref.read(profileRepositoryProvider).byId(_otherId!);
      if (mounted) setState(() {});
      await _markRead();
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  Future<void> _markRead() async {
    if (_myStatus != 'accepted') return;
    try {
      await ref.read(chatRepositoryProvider).markRead(widget.conversationId);
      ref.invalidate(conversationsProvider);
    } catch (_) {}
  }

  // ---- Typing indicator over Realtime broadcast (nothing is stored) ----
  void _connectTyping() {
    _typingChannel = _c.channel('typing:${widget.conversationId}', opts: const RealtimeChannelConfig(self: false));
    _typingChannel!
        .onBroadcast(
          event: 'typing',
          callback: (payload) {
            final inner = payload['payload'];
            final from = (inner is Map ? inner['user_id'] : null) ?? payload['user_id'];
            if (from == _uid || !mounted) return;
            setState(() => _otherTyping = true);
            _typingStopTimer?.cancel();
            _typingStopTimer = Timer(const Duration(seconds: 3), () {
              if (mounted) setState(() => _otherTyping = false);
            });
          },
        )
        .subscribe();
  }

  void _onChanged(String _) {
    if (_typingSendThrottle?.isActive ?? false) return;
    _typingSendThrottle = Timer(const Duration(seconds: 2), () {});
    _typingChannel?.sendBroadcastMessage(event: 'typing', payload: {'user_id': _uid});
  }

  @override
  void dispose() {
    final open = _openConversation;
    Future.microtask(() => open.state = null);
    _typingStopTimer?.cancel();
    _typingSendThrottle?.cancel();
    if (_typingChannel != null) _c.removeChannel(_typingChannel!);
    _text.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _scrollToEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(_scroll.position.maxScrollExtent,
            duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
      }
    });
  }

  Future<void> _send() async {
    final body = _text.text.trim();
    if (body.isEmpty) return;
    HapticFeedback.selectionClick();
    setState(() => _sending = true);
    _text.clear();
    try {
      await ref.read(chatRepositoryProvider).send(widget.conversationId, body: body);
      ref.invalidate(conversationsProvider);
    } catch (e) {
      _text.text = body;
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _attach() async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(leading: const Icon(LucideIcons.image), title: const Text('Photo from gallery'), onTap: () => Navigator.pop(ctx, 'gallery')),
          ListTile(leading: const Icon(LucideIcons.camera), title: const Text('Take a photo'), onTap: () => Navigator.pop(ctx, 'camera')),
          ListTile(leading: const Icon(LucideIcons.paperclip), title: const Text('File (PDF, slides, notes…)'), onTap: () => Navigator.pop(ctx, 'file')),
          const SizedBox(height: 8),
        ]),
      ),
    );
    if (choice == null) return;

    Uint8List? bytes;
    String name;
    String type;
    if (choice == 'file') {
      final res = await FilePicker.platform.pickFiles(withData: true);
      final f = res?.files.single;
      if (f == null || f.bytes == null) return;
      bytes = f.bytes;
      name = f.name;
      type = _contentType(name).startsWith('image/') ? 'image' : 'file';
    } else {
      final x = await ImagePicker().pickImage(
        source: choice == 'camera' ? ImageSource.camera : ImageSource.gallery,
        maxWidth: 1600,
        imageQuality: 85,
      );
      if (x == null) return;
      bytes = await x.readAsBytes();
      name = x.name;
      type = 'image';
    }
    final data = bytes!;
    if (data.length > 10 * 1024 * 1024) {
      if (mounted) showError(context, 'Files must be under 10 MB');
      return;
    }

    setState(() => _uploading = true);
    try {
      final chat = ref.read(chatRepositoryProvider);
      final path = await chat.uploadAttachment(widget.conversationId, data, name, contentType: _contentType(name));
      await chat.send(widget.conversationId,
          body: _text.text.trim(), attachmentPath: path, attachmentName: name, attachmentType: type);
      _text.clear();
      ref.invalidate(conversationsProvider);
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _menu() async {
    final action = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          if (_otherId != null)
            ListTile(leading: const Icon(LucideIcons.user), title: const Text('View profile'), onTap: () => Navigator.pop(ctx, 'profile')),
          ListTile(leading: const Icon(LucideIcons.bellOff), title: const Text('Mute notifications'), onTap: () => Navigator.pop(ctx, 'mute')),
          ListTile(leading: const Icon(LucideIcons.flag), title: const Text('Report'), onTap: () => Navigator.pop(ctx, 'report')),
          ListTile(
            leading: Icon(LucideIcons.ban, color: ctx.cs.error),
            title: Text('Block', style: TextStyle(color: ctx.cs.error)),
            onTap: () => Navigator.pop(ctx, 'block'),
          ),
          const SizedBox(height: 8),
        ]),
      ),
    );
    if (!mounted || action == null) return;
    try {
      switch (action) {
        case 'profile':
          context.push('/profile/$_otherId');
        case 'mute':
          await ref.read(chatRepositoryProvider).setMuted(widget.conversationId, true);
          if (mounted) showSuccess(context, 'Notifications muted for this chat');
        case 'report':
          if (_otherId != null) await reportContent(context, ref, targetType: 'profile', targetId: _otherId!);
        case 'block':
          final name = _other?.firstName ?? 'this person';
          final ok = await confirmDialog(context,
              title: 'Block $name?',
              message: "$name won't be able to message you or send new requests. You can unblock them in Settings.",
              confirmLabel: 'Block',
              destructive: true);
          if (!ok || _otherId == null) return;
          await ref.read(profileRepositoryProvider).block(_otherId!);
          ref.invalidate(conversationsProvider);
          if (mounted) context.pop();
      }
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  Future<void> _respond(bool accept) async {
    try {
      await ref.read(chatRepositoryProvider).setStatus(widget.conversationId, accept ? 'accepted' : 'declined');
      ref.invalidate(conversationsProvider);
      if (!accept) {
        if (mounted) context.pop();
        return;
      }
      setState(() => _myStatus = 'accepted');
      await _markRead();
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final messages = ref.watch(messagesProvider(widget.conversationId));
    final otherReadAt = ref.watch(otherReadAtProvider(widget.conversationId)).valueOrNull;
    final online = _otherId != null && ref.watch(onlineUsersProvider).contains(_otherId);

    // New message arrived: scroll down and mark as read.
    ref.listen(messagesProvider(widget.conversationId), (prev, next) {
      final n = next.valueOrNull?.length ?? 0;
      if (n != _lastCount) {
        _lastCount = n;
        _scrollToEnd();
        _markRead();
      }
    });

    final status = _otherTyping ? 'typing…' : (online ? 'Active now' : (_other?.meta ?? ''));

    return Scaffold(
      appBar: BrandAppBar(
        title: InkWell(
          onTap: _otherId == null ? null : () => context.push('/profile/$_otherId'),
          child: Row(children: [
            InitialsAvatar(name: _other?.fullName ?? '…', imageUrl: _other?.avatarUrl, size: 38, online: online),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(_other?.fullName ?? 'Conversation', style: context.tt.titleMedium, overflow: TextOverflow.ellipsis),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 200),
                  child: Text(
                    status,
                    key: ValueKey(status),
                    style: context.tt.bodySmall?.copyWith(
                      color: _otherTyping || online ? context.cs.primary : null,
                      fontStyle: _otherTyping ? FontStyle.italic : null,
                    ),
                  ),
                ),
              ]),
            ),
          ]),
        ),
        actions: [IconButton(onPressed: _menu, icon: const Icon(LucideIcons.moreVertical))],
      ),
      body: Column(children: [
        Expanded(
          child: AsyncSection<List<ChatMessage>>(
            value: messages,
            skeletons: 4,
            onRetry: () => ref.invalidate(messagesProvider(widget.conversationId)),
            builder: (list) {
              if (list.isEmpty) {
                return MessageBlock('Say hello! Be thoughtful and never send passwords or private records.',
                    title: 'You are connected on LUnity', icon: LucideIcons.messageCircle);
              }
              if (_lastCount == 0) {
                _lastCount = list.length;
                _scrollToEnd();
              }
              return ListView.builder(
                controller: _scroll,
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
                itemCount: list.length + 1,
                itemBuilder: (_, i) {
                  if (i == 0) {
                    return Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: context.cs.primaryContainer,
                        borderRadius: BorderRadius.circular(AppTheme.radiusMd),
                      ),
                      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Icon(LucideIcons.shieldCheck, size: 20, color: context.cs.primary),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text("You're connected on LUnity", style: context.tt.titleMedium),
                            const SizedBox(height: 2),
                            Text('Be thoughtful. Never send passwords or private records.', style: context.tt.bodySmall),
                          ]),
                        ),
                      ]),
                    );
                  }
                  final m = list[i - 1];
                  final prev = i > 1 ? list[i - 2] : null;
                  final newDay = prev == null || prev.createdAt.toLocal().day != m.createdAt.toLocal().day;
                  final mine = m.senderId == _uid;
                  final read = otherReadAt != null && !otherReadAt.isBefore(m.createdAt);
                  return Column(children: [
                    if (newDay)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        child: Text(dayHeader(m.createdAt), style: context.tt.labelSmall),
                      ),
                    _Bubble(message: m, mine: mine, showStatus: mine, read: read),
                  ]);
                },
              );
            },
          ),
        ),
        if (_otherTyping)
          Padding(
            padding: const EdgeInsets.only(left: 16, bottom: 4),
            child: Align(alignment: Alignment.centerLeft, child: _TypingDots(color: context.muted)),
          ),
        if (_myStatus == 'pending')
          _RequestBar(name: _other?.firstName ?? 'This person', onAccept: () => _respond(true), onDecline: () => _respond(false))
        else
          _Composer(
            controller: _text,
            sending: _sending,
            uploading: _uploading,
            onChanged: _onChanged,
            onSend: _send,
            onAttach: _attach,
          ),
      ]),
    );
  }
}

class _Bubble extends ConsumerWidget {
  const _Bubble({required this.message, required this.mine, required this.showStatus, required this.read});
  final ChatMessage message;
  final bool mine, showStatus, read;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final m = message;
    final bg = mine ? context.cs.primary : context.cs.surface;
    final fg = mine ? context.cs.onPrimary : context.cs.onSurface;
    final radius = BorderRadius.only(
      topLeft: const Radius.circular(20),
      topRight: const Radius.circular(20),
      bottomLeft: Radius.circular(mine ? 20 : 6),
      bottomRight: Radius.circular(mine ? 6 : 20),
    );
    final metaColor = mine ? context.cs.onPrimary.withValues(alpha: 0.8) : context.muted;

    Widget? attachment;
    if (m.attachmentPath != null) {
      final url = ref.watch(_signedUrlProvider(m.attachmentPath!));
      if (m.isImage) {
        attachment = ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: url.when(
            loading: () => Container(width: 200, height: 150, color: context.cs.surfaceContainerHighest),
            error: (_, __) => const SizedBox(width: 200, height: 60, child: Center(child: Icon(LucideIcons.imageOff))),
            data: (u) => GestureDetector(
              onTap: () => showDialog(
                context: context,
                builder: (_) => Dialog(child: InteractiveViewer(child: Image.network(u))),
              ),
              child: Image.network(u, width: 220, fit: BoxFit.cover),
            ),
          ),
        );
      } else {
        attachment = InkWell(
          onTap: () {
            final u = url.valueOrNull;
            if (u != null) launchUrl(Uri.parse(u), mode: LaunchMode.externalApplication);
          },
          child: Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: fg.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(10)),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(LucideIcons.fileText, color: fg, size: 20),
              const SizedBox(width: 8),
              Flexible(child: Text(m.attachmentName ?? 'File', style: TextStyle(color: fg, fontWeight: FontWeight.w600))),
              const SizedBox(width: 8),
              Icon(LucideIcons.download, color: fg, size: 16),
            ]),
          ),
        );
      }
    }

    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.78),
        child: Column(
          crossAxisAlignment: mine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
          children: [
            GestureDetector(
              onLongPress: m.body.isEmpty
                  ? null
                  : () {
                      Clipboard.setData(ClipboardData(text: m.body));
                      showSuccess(context, 'Message copied');
                    },
              child: Container(
                margin: const EdgeInsets.only(top: 6),
                padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
                decoration: BoxDecoration(
                  color: bg,
                  borderRadius: radius,
                  boxShadow: mine
                      ? null
                      : [BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 8, offset: const Offset(0, 2))],
                ),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  if (attachment != null) attachment,
                  if (attachment != null && m.body.isNotEmpty) const SizedBox(height: 6),
                  if (m.body.isNotEmpty)
                    LinkText(m.body, style: context.tt.bodyMedium?.copyWith(color: fg), linkColor: fg),
                  const SizedBox(height: 4),
                  Row(mainAxisSize: MainAxisSize.min, children: [
                    Text(clockTime(m.createdAt), style: context.tt.labelSmall?.copyWith(color: metaColor)),
                    if (showStatus) ...[
                      Text(read ? ' · Read ' : ' · Sent ', style: context.tt.labelSmall?.copyWith(color: metaColor)),
                      Icon(read ? LucideIcons.checkCheck : LucideIcons.check, size: 13, color: metaColor),
                    ],
                  ]),
                ]),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Composer extends StatelessWidget {
  const _Composer({
    required this.controller,
    required this.sending,
    required this.uploading,
    required this.onChanged,
    required this.onSend,
    required this.onAttach,
  });
  final TextEditingController controller;
  final bool sending, uploading;
  final ValueChanged<String> onChanged;
  final VoidCallback onSend, onAttach;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 6, 12, 6),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
            decoration: BoxDecoration(
              color: context.cs.surface,
              borderRadius: BorderRadius.circular(28),
              border: Border.all(color: context.line),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              IconButton(
                tooltip: 'Attach photo or file',
                onPressed: uploading ? null : onAttach,
                icon: uploading
                    ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                    : Icon(LucideIcons.paperclip, color: context.cs.primary),
              ),
              Expanded(
                child: TextField(
                  controller: controller,
                  onChanged: onChanged,
                  minLines: 1,
                  maxLines: 5,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    hintText: 'Write a message...',
                    filled: false,
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    contentPadding: EdgeInsets.symmetric(vertical: 14),
                  ),
                ),
              ),
              ValueListenableBuilder<TextEditingValue>(
                valueListenable: controller,
                builder: (_, v, __) {
                  final ready = !sending && v.text.trim().isNotEmpty;
                  return Padding(
                    padding: const EdgeInsets.all(4),
                    child: RoundIconButton(
                      icon: LucideIcons.send,
                      tooltip: 'Send',
                      size: 42,
                      filled: ready,
                      onTap: ready ? onSend : null,
                    ),
                  );
                },
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}

class _RequestBar extends StatelessWidget {
  const _RequestBar({required this.name, required this.onAccept, required this.onDecline});
  final String name;
  final VoidCallback onAccept, onDecline;

  @override
  Widget build(BuildContext context) => Material(
        color: context.cs.surface,
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text('$name wants to message you', style: context.tt.titleMedium),
              const SizedBox(height: 4),
              Text("They won't know you've seen it until you accept.", style: context.tt.bodySmall),
              const SizedBox(height: 12),
              Row(children: [
                Expanded(child: OutlinedButton(onPressed: onDecline, child: const Text('Decline'))),
                const SizedBox(width: 10),
                Expanded(child: FilledButton(onPressed: onAccept, child: const Text('Accept'))),
              ]),
            ]),
          ),
        ),
      );
}

/// Three bouncing dots while the other person types.
class _TypingDots extends StatefulWidget {
  const _TypingDots({required this.color});
  final Color color;

  @override
  State<_TypingDots> createState() => _TypingDotsState();
}

class _TypingDotsState extends State<_TypingDots> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        builder: (_, __) => Row(mainAxisSize: MainAxisSize.min, children: [
          for (var i = 0; i < 3; i++)
            Transform.translate(
              offset: Offset(0, -3 * (1 - ((_c.value * 3 - i).abs().clamp(0.0, 1.0)))),
              child: Container(
                width: 7,
                height: 7,
                margin: const EdgeInsets.symmetric(horizontal: 2),
                decoration: BoxDecoration(color: widget.color, shape: BoxShape.circle),
              ),
            ),
        ]),
      );
}
