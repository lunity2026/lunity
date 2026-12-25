import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../core/realtime/realtime_scope.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/widgets.dart';
import '../../data/models.dart';
import '../../data/providers.dart';

class MessagesScreen extends ConsumerStatefulWidget {
  const MessagesScreen({super.key});

  @override
  ConsumerState<MessagesScreen> createState() => _MessagesScreenState();
}

class _MessagesScreenState extends ConsumerState<MessagesScreen> {
  int _tab = 0; // All, Unread
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final value = ref.watch(conversationsProvider);
    final requests = (value.valueOrNull ?? const <ConversationSummary>[]).where((c) => c.isRequest).toList();

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
        onRefresh: () => ref.refresh(conversationsProvider.future),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(AppTheme.pagePadding, 16, AppTheme.pagePadding, 32),
          children: [
            PageHeader(title: 'Messages', actions: [
              RoundIconButton(
                icon: LucideIcons.edit3,
                tooltip: 'New message',
                filled: true,
                onTap: () => context.go('/network'),
              ),
            ]),
            const SizedBox(height: 16),
            SearchField(hint: 'Search people or chats', onChanged: (v) => setState(() => _query = v.trim())),
            const SizedBox(height: 12),
            ChipBar(labels: const ['All', 'Unread'], selected: _tab, onSelected: (i) => setState(() => _tab = i)),
            const SizedBox(height: 12),
            if (requests.isNotEmpty)
              FadeSlideIn(
                index: 0,
                child: ResourceTile(
                  icon: LucideIcons.inbox,
                  title: 'Message requests',
                  subtitle: '${plural(requests.length, 'person')} would like to connect'.replaceFirst('persons', 'people'),
                  trailing: UnreadBadge(requests.length),
                  onTap: () => context.push('/requests'),
                ),
              ),
            const SizedBox(height: 12),
            AsyncSection<List<ConversationSummary>>(
              value: value,
              skeletons: 5,
              onRetry: () => ref.invalidate(conversationsProvider),
              builder: (all) {
                var list = all.where((c) => !c.isRequest).toList();
                if (_tab == 1) list = list.where((c) => c.unread > 0).toList();
                if (_query.isNotEmpty) {
                  final q = _query.toLowerCase();
                  list = list.where((c) => c.title.toLowerCase().contains(q) || c.lastBody.toLowerCase().contains(q)).toList();
                }
                if (list.isEmpty) {
                  return MessageBlock(
                    _tab == 1 ? 'No unread messages.' : 'No conversations yet. Find someone from your campus and say hello.',
                    title: _tab == 1 ? null : 'Your first hello starts here.',
                    icon: LucideIcons.messageCircle,
                    action: _tab == 1 ? null : FilledButton(onPressed: () => context.go('/network'), child: const Text('Find people')),
                  );
                }
                return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Card(
                    clipBehavior: Clip.antiAlias,
                    child: Column(children: [
                      for (var i = 0; i < list.length; i++) ...[
                        if (i > 0) const Divider(indent: 76),
                        FadeSlideIn(index: i, child: ConversationTile(c: list[i])),
                      ],
                    ]),
                  ),
                ]);
              },
            ),
          ],
        ),
      ),
      ),
    );
  }
}

class ConversationTile extends ConsumerWidget {
  const ConversationTile({super.key, required this.c});
  final ConversationSummary c;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final uid = ref.watch(currentUserIdProvider);
    final online = c.otherId != null && ref.watch(onlineUsersProvider).contains(c.otherId);
    final bold = c.unread > 0;
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(vertical: 6, horizontal: 14),
      shape: const RoundedRectangleBorder(),
      onTap: () async {
        await context.push('/chat/${c.id}');
        ref.invalidate(conversationsProvider);
      },
      leading: InitialsAvatar(name: c.title, imageUrl: c.otherAvatar, size: 48, online: online),
      title: Row(children: [
        Expanded(
          child: Text(c.title, style: context.tt.titleMedium, maxLines: 1, overflow: TextOverflow.ellipsis),
        ),
        Text(chatTime(c.lastAt), style: context.tt.labelSmall?.copyWith(color: bold ? context.cs.primary : null)),
      ]),
      subtitle: Row(children: [
        Expanded(
          child: Text(
            '${c.lastSender == uid ? 'You: ' : ''}${c.lastBody}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: context.tt.bodySmall?.copyWith(
              color: bold ? context.cs.onSurface : null,
              fontWeight: bold ? FontWeight.w600 : null,
            ),
          ),
        ),
        UnreadBadge(c.unread),
      ]),
    );
  }
}
