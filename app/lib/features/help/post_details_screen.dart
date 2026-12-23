import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/attachments.dart';
import '../../core/widgets/widgets.dart';
import '../../data/models.dart';
import '../../data/providers.dart';
import 'post_card.dart';

/// Opens the report sheet for any post, reply, profile or message.
Future<void> reportContent(BuildContext context, WidgetRef ref, {required String targetType, required String targetId}) async {
  const reasons = ['Spam', 'Harassment', 'Inappropriate content', 'Private information', 'Off-topic'];
  final reason = await showModalBottomSheet<String>(
    context: context,
    builder: (ctx) => SafeArea(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
          child: Text('Why are you reporting this?', style: ctx.tt.titleLarge),
        ),
        for (final r in reasons)
          ListTile(leading: const Icon(LucideIcons.flag, size: 18), title: Text(r), onTap: () => Navigator.pop(ctx, r)),
        const SizedBox(height: 8),
      ]),
    ),
  );
  if (reason == null) return;
  try {
    await ref.read(profileRepositoryProvider).report(targetType: targetType, targetId: targetId, reason: reason);
    if (context.mounted) showSuccess(context, 'Thanks. Campus moderators will review it.');
  } catch (e) {
    if (context.mounted) showError(context, e);
  }
}

class PostDetailsScreen extends ConsumerStatefulWidget {
  const PostDetailsScreen({super.key, required this.postId, this.spacePost = false});
  final String postId;

  /// True when opened from a club or community (its own page, separate from Help).
  final bool spacePost;

  @override
  ConsumerState<PostDetailsScreen> createState() => _PostDetailsScreenState();
}

class _PostDetailsScreenState extends ConsumerState<PostDetailsScreen> {
  /// Club or community post (also when opened from a notification link).
  bool get _space =>
      widget.spacePost || (ref.read(postProvider(widget.postId)).valueOrNull?.isSpacePost ?? false);

  final _reply = TextEditingController();
  bool _sending = false;
  PickedAttachment? _file;
  RealtimeChannel? _live;

  @override
  void initState() {
    super.initState();
    // New replies appear live.
    final c = Supabase.instance.client;
    _live = c.channel('replies:${widget.postId}')
      ..onPostgresChanges(
        event: PostgresChangeEvent.insert,
        schema: 'public',
        table: 'post_replies',
        filter: PostgresChangeFilter(type: PostgresChangeFilterType.eq, column: 'post_id', value: widget.postId),
        callback: (_) {
          if (mounted) ref.invalidate(repliesProvider(widget.postId));
        },
      )
      ..subscribe();
  }

  @override
  void dispose() {
    if (_live != null) Supabase.instance.client.removeChannel(_live!);
    _reply.dispose();
    super.dispose();
  }

  Future<void> _attach() async {
    final picked = await pickAttachment(context);
    if (picked != null && mounted) setState(() => _file = picked);
  }

  Future<void> _send() async {
    final text = _reply.text.trim();
    if (text.isEmpty && _file == null) return;
    setState(() => _sending = true);
    try {
      final attachment = _file == null ? null : await _file!.upload(ref);
      await ref.read(postsRepositoryProvider).reply(widget.postId, text, attachment: attachment);
      _reply.clear();
      if (mounted) setState(() => _file = null);
      FocusScope.of(context).unfocus();
      ref.invalidate(repliesProvider(widget.postId));
      ref.invalidate(helpFeedProvider);
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _menu(HelpPost post, String uid) async {
    final mine = post.authorId == uid;
    final action = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          if (mine && !post.isSpacePost)
            ListTile(
              leading: Icon(post.isResolved ? LucideIcons.rotateCcw : LucideIcons.checkCircle2),
              title: Text(post.isResolved ? 'Mark as open' : 'Mark as resolved'),
              onTap: () => Navigator.pop(ctx, 'status'),
            ),
          if (mine)
            ListTile(
              leading: Icon(LucideIcons.trash2, color: ctx.cs.error),
              title: Text('Delete post', style: TextStyle(color: ctx.cs.error)),
              onTap: () => Navigator.pop(ctx, 'delete'),
            ),
          if (!mine)
            ListTile(leading: const Icon(LucideIcons.flag), title: const Text('Report this post'), onTap: () => Navigator.pop(ctx, 'report')),
          const SizedBox(height: 8),
        ]),
      ),
    );
    if (!mounted || action == null) return;
    final repo = ref.read(postsRepositoryProvider);
    try {
      if (action == 'status') {
        await repo.setStatus(post.id, post.isResolved ? 'open' : 'resolved');
        ref.invalidate(postProvider(post.id));
        ref.invalidate(helpFeedProvider);
      } else if (action == 'delete') {
        final ok = await confirmDialog(context,
            title: 'Delete this post?', message: 'Replies will be deleted too. This cannot be undone.', confirmLabel: 'Delete', destructive: true);
        if (!ok) return;
        await repo.delete(post.id);
        ref.invalidate(helpFeedProvider);
        ref.invalidate(spacePostsProvider);
        ref.invalidate(recentPostsProvider);
        if (mounted) context.pop();
      } else if (action == 'report') {
        if (mounted) await reportContent(context, ref, targetType: 'post', targetId: post.id);
      }
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final uid = ref.watch(currentUserIdProvider);
    final post = ref.watch(postProvider(widget.postId));
    final replies = ref.watch(repliesProvider(widget.postId));

    return Scaffold(
      appBar: BrandAppBar(
        title: Text(post.valueOrNull?.pageTitle ?? (_space ? 'Post' : 'Help discussion')),
        actions: [
          if (post.hasValue)
            IconButton(icon: const Icon(LucideIcons.moreVertical), onPressed: () => _menu(post.value!, uid)),
        ],
      ),
      body: Column(children: [
        Expanded(
          child: RefreshIndicator(
            onRefresh: () async {
              ref.invalidate(postProvider(widget.postId));
              await ref.refresh(repliesProvider(widget.postId).future);
            },
            child: ListView(
              padding: const EdgeInsets.fromLTRB(AppTheme.pagePadding, 16, AppTheme.pagePadding, 24),
              children: [
                AsyncSection<HelpPost>(
                  value: post,
                  skeletons: 1,
                  onRetry: () => ref.invalidate(postProvider(widget.postId)),
                  builder: (p) => PostCard(key: ValueKey('${p.id}${p.status}'), post: p, showThreadLink: false),
                ),
                const SizedBox(height: 8),
                AsyncSection<List<Reply>>(
                  value: replies,
                  onRetry: () => ref.invalidate(repliesProvider(widget.postId)),
                  builder: (list) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    SectionHeader('${_space ? 'Comments' : 'Replies'} · ${list.length}'),
                    if (list.isEmpty)
                      MessageBlock(_space ? 'No comments yet. Be the first.' : 'No replies yet. Share what you know.',
                          icon: LucideIcons.messageSquare)
                    else
                      CardList(gap: 10, children: [for (final r in list) _ReplyCard(reply: r, mine: r.authorId == uid)]),
                  ]),
                ),
                const SizedBox(height: 8),
              ],
            ),
          ),
        ),
        // Reply composer
        Material(
          color: context.cs.surface,
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                if (_file != null) ...[
                  PendingAttachment(value: _file!, onRemove: _sending ? null : () => setState(() => _file = null)),
                  const SizedBox(height: 8),
                ],
                Row(children: [
                AttachButton(onPressed: _sending ? null : _attach, active: _file != null),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _reply,
                    minLines: 1,
                    maxLines: 4,
                    textInputAction: TextInputAction.newline,
                    decoration: InputDecoration(hintText: _space ? 'Write a comment…' : 'Add to the discussion…'),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                  onPressed: _sending ? null : _send,
                  icon: _sending
                      ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(LucideIcons.send, size: 18),
                ),
              ]),
              ]),
            ),
          ),
        ),
      ]),
    );
  }
}

class _ReplyCard extends ConsumerWidget {
  const _ReplyCard({required this.reply, required this.mine});
  final Reply reply;
  final bool mine;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final r = reply;
    final expert = r.authorRole == 'teacher' || r.authorRole == 'staff';
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          GestureDetector(
            onTap: () => context.push('/profile/${r.authorId}'),
            child: InitialsAvatar(name: r.authorName, size: 36),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(r.authorName, style: context.tt.titleMedium),
              Text('${r.authorMeta} · ${timeAgo(r.createdAt)}', style: context.tt.bodySmall),
            ]),
          ),
          if (expert) const StatusChip('Helpful answer'),
          PopupMenuButton<String>(
            icon: Icon(LucideIcons.moreHorizontal, size: 18, color: context.muted),
            onSelected: (v) async {
              if (v == 'delete') {
                try {
                  await ref.read(postsRepositoryProvider).deleteReply(r.id);
                  ref.invalidate(repliesProvider);
                } catch (e) {
                  if (context.mounted) showError(context, e);
                }
              } else {
                await reportContent(context, ref, targetType: 'reply', targetId: r.id);
              }
            },
            itemBuilder: (_) => [
              if (mine) const PopupMenuItem(value: 'delete', child: Text('Delete reply')),
              if (!mine) const PopupMenuItem(value: 'report', child: Text('Report reply')),
            ],
          ),
        ]),
        if (r.body.isNotEmpty) ...[
          const SizedBox(height: 10),
          LinkText(r.body, style: context.tt.bodyMedium),
        ],
        if (r.attachment != null) ...[
          const SizedBox(height: 10),
          AttachmentView(r.attachment!, compact: true),
        ],
      ]),
    );
  }
}
