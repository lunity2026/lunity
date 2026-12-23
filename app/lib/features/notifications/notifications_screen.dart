import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/widgets.dart';
import '../../data/models.dart';
import '../../data/providers.dart';

IconData _iconFor(String type) {
  switch (type) {
    case 'follow':
      return LucideIcons.userPlus;
    case 'message':
      return LucideIcons.messageCircle;
    case 'reply':
      return LucideIcons.messageSquare;
    case 'announcement':
      return LucideIcons.megaphone;
    case 'event':
      return LucideIcons.calendarCheck;
    case 'role':
      return LucideIcons.shieldCheck;
    case 'club':
    case 'club_request':
      return LucideIcons.camera;
    case 'warning':
      return LucideIcons.alertTriangle;
    case 'report_update':
      return LucideIcons.shieldCheck;
    default:
      return LucideIcons.bell;
  }
}

/// Where a notification takes you when tapped.
String? routeFor(AppNotification n) {
  final d = n.data;
  if (d['conversation_id'] != null) return '/chat/${d['conversation_id']}';
  if (d['post_id'] != null) return '/post/${d['post_id']}';
  if (d['classroom_id'] != null) return '/classroom/${d['classroom_id']}';
  if (d['follower_id'] != null) return '/profile/${d['follower_id']}';
  if (d['club_id'] != null) return '/club/${d['club_id']}';
  if (d['club_request'] != null) return '/admin';
  return null;
}

class NotificationTile extends ConsumerWidget {
  const NotificationTile({super.key, required this.notification});
  final AppNotification notification;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final n = notification;
    return AppCard(
      color: n.isRead ? null : context.cs.primaryContainer.withValues(alpha: 0.45),
      onTap: () async {
        if (!n.isRead) {
          ref.read(notificationRepositoryProvider).markRead(n.id).then((_) => ref.invalidate(notificationsProvider));
        }
        final r = routeFor(n);
        if (r != null) {
          context.push(r);
        } else {
          // Admin messages, warnings and other notes with no page: show the full message.
          _showFull(context, n);
        }
      },
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        IconTile(_iconFor(n.type), size: 40),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(n.title, style: context.tt.titleMedium),
            const SizedBox(height: 2),
            Text([if (n.subtitle.isNotEmpty) n.subtitle, timeAgo(n.createdAt)].join(' · '),
                style: context.tt.bodySmall, maxLines: 2, overflow: TextOverflow.ellipsis),
          ]),
        ),
        if (!n.isRead)
          Container(
            width: 8,
            height: 8,
            margin: const EdgeInsets.only(top: 6, left: 8),
            decoration: BoxDecoration(color: context.cs.primary, shape: BoxShape.circle),
          ),
      ]),
    );
  }
}

/// Full view of a notification that has no page to open.
void _showFull(BuildContext context, AppNotification n) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            IconTile(_iconFor(n.type), size: 44),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(n.title, style: ctx.tt.titleLarge),
                Text(timeAgo(n.createdAt), style: ctx.tt.bodySmall),
              ]),
            ),
          ]),
          if (n.subtitle.isNotEmpty) ...[
            const SizedBox(height: 16),
            ConstrainedBox(
              constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(ctx).height * 0.5),
              child: SingleChildScrollView(child: LinkText(n.subtitle, style: ctx.tt.bodyLarge)),
            ),
          ],
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close')),
          ),
        ]),
      ),
    ),
  );
}

class NotificationsScreen extends ConsumerStatefulWidget {
  const NotificationsScreen({super.key});

  @override
  ConsumerState<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends ConsumerState<NotificationsScreen> {
  int _tab = 0; // 0 all, 1 unread

  Future<void> _markAll() async {
    try {
      await ref.read(notificationRepositoryProvider).markAllRead();
      ref.invalidate(notificationsProvider);
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final unread = ref.watch(unreadNotificationsProvider);
    return Scaffold(
      appBar: BrandAppBar(
        title: const Text('Notifications'),
        subtitle: "What's happening around you",
        actions: [if (unread > 0) TextButton(onPressed: _markAll, child: const Text('Mark all read'))],
      ),
      body: RefreshIndicator(
        onRefresh: () => ref.refresh(notificationsProvider.future),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(AppTheme.pagePadding, 16, AppTheme.pagePadding, 24),
          children: [
            ChipBar(
              labels: ['All activity', 'Unread · $unread'],
              selected: _tab,
              onSelected: (i) => setState(() => _tab = i),
            ),
            const SizedBox(height: 16),
            AsyncSection<List<AppNotification>>(
              value: ref.watch(notificationsProvider),
              skeletons: 5,
              onRetry: () => ref.invalidate(notificationsProvider),
              builder: (all) {
                final items = _tab == 1 ? all.where((n) => !n.isRead).toList() : all;
                if (items.isEmpty) {
                  return const MessageBlock("You're up to date. New campus activity will appear here.",
                      icon: LucideIcons.bellOff);
                }
                return CardList(gap: 10, children: [for (final n in items) NotificationTile(notification: n)]);
              },
            ),
            TextButton.icon(
              onPressed: () => context.push('/settings'),
              icon: const Icon(LucideIcons.settings2, size: 16),
              label: const Text('Manage notification preferences'),
            ),
          ],
        ),
      ),
    );
  }
}
