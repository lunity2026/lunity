import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/notification_routes.dart';
import '../../core/widgets/widgets.dart';
import '../../data/models.dart';
import '../../data/providers.dart';

/// Kept for older imports: where a notification takes you when tapped.
String? routeFor(AppNotification n) => notificationRoute(n);

/// Marks one notification read or unread and refreshes the list and badge.
Future<void> _setRead(BuildContext context, WidgetRef ref, AppNotification n, bool read) async {
  try {
    final repo = ref.read(notificationRepositoryProvider);
    read ? await repo.markRead(n.id) : await repo.markUnread(n.id);
    ref.invalidate(notificationsProvider);
  } catch (e) {
    if (context.mounted) showError(context, e);
  }
}

/// Sender's photo with a small activity icon, or a plain icon for system notices.
class _NotificationAvatar extends StatelessWidget {
  const _NotificationAvatar(this.n);
  final AppNotification n;

  @override
  Widget build(BuildContext context) {
    final icon = notificationIcon(n.type);
    if (n.actorName == null) return IconTile(icon, size: 46);
    return SizedBox(
      width: 50,
      height: 50,
      child: Stack(clipBehavior: Clip.none, children: [
        InitialsAvatar(name: n.actorName!, imageUrl: n.actorAvatar, size: 46),
        Positioned(
          right: -2,
          bottom: -2,
          child: Container(
            width: 22,
            height: 22,
            decoration: BoxDecoration(
              color: context.cs.primary,
              shape: BoxShape.circle,
              border: Border.all(color: context.cs.surface, width: 2),
            ),
            child: Icon(icon, size: 11, color: Colors.white),
          ),
        ),
      ]),
    );
  }
}

class NotificationTile extends ConsumerWidget {
  const NotificationTile({super.key, required this.notification});
  final AppNotification notification;

  Future<void> _menu(BuildContext context, WidgetRef ref) async {
    final n = notification;
    final choice = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(
            leading: Icon(n.isRead ? LucideIcons.mail : LucideIcons.mailOpen),
            title: Text(n.isRead ? 'Mark as unread' : 'Mark as read'),
            onTap: () => Navigator.pop(ctx, 'toggle'),
          ),
          if (n.actorId != null)
            ListTile(
              leading: const Icon(LucideIcons.user),
              title: Text('View ${n.actorName ?? 'profile'}'),
              onTap: () => Navigator.pop(ctx, 'profile'),
            ),
          const SizedBox(height: 8),
        ]),
      ),
    );
    if (!context.mounted) return;
    if (choice == 'toggle') await _setRead(context, ref, n, !n.isRead);
    if (choice == 'profile' && context.mounted) context.push('/profile/${n.actorId}');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final n = notification;
    final t = context.tt;
    return AppCard(
      padding: const EdgeInsets.fromLTRB(14, 12, 4, 12),
      color: n.isRead ? null : context.cs.primaryContainer.withValues(alpha: context.isDark ? 0.6 : 0.45),
      onTap: () {
        if (!n.isRead) _setRead(context, ref, n, true);
        final r = notificationRoute(n);
        if (r != null) {
          context.push(r);
        } else {
          // Admin messages, warnings and other notes with no page: show the full message.
          _showFull(context, n);
        }
      },
      child: GestureDetector(
        onLongPress: () => _menu(context, ref),
        behavior: HitTestBehavior.translucent,
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _NotificationAvatar(n),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(n.title,
                  style: t.titleSmall?.copyWith(fontWeight: n.isRead ? FontWeight.w500 : FontWeight.w700),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis),
              if (n.subtitle.isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(n.subtitle, style: t.bodySmall, maxLines: 2, overflow: TextOverflow.ellipsis),
              ],
              const SizedBox(height: 4),
              Row(children: [
                Icon(LucideIcons.clock, size: 12, color: context.muted),
                const SizedBox(width: 4),
                Text(timeAgo(n.createdAt), style: t.labelSmall),
              ]),
            ]),
          ),
          Column(children: [
            if (!n.isRead)
              Container(
                width: 9,
                height: 9,
                margin: const EdgeInsets.only(top: 6, right: 4),
                decoration: BoxDecoration(color: context.cs.primary, shape: BoxShape.circle),
              ),
            IconButton(
              tooltip: 'More',
              visualDensity: VisualDensity.compact,
              icon: Icon(LucideIcons.moreVertical, size: 18, color: context.muted),
              onPressed: () => _menu(context, ref),
            ),
          ]),
        ]),
      ),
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
            _NotificationAvatar(n),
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
      if (mounted) showSuccess(context, 'All notifications marked as read');
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  /// Splits the list into Today / This week / Earlier.
  List<Widget> _grouped(List<AppNotification> items) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final weekAgo = today.subtract(const Duration(days: 7));
    final groups = <String, List<AppNotification>>{'Today': [], 'This week': [], 'Earlier': []};
    for (final n in items) {
      final d = n.createdAt.toLocal();
      final key = !d.isBefore(today) ? 'Today' : (!d.isBefore(weekAgo) ? 'This week' : 'Earlier');
      groups[key]!.add(n);
    }
    return [
      for (final e in groups.entries)
        if (e.value.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.only(top: 8, bottom: 8),
            child: Text(e.key.toUpperCase(),
                style: context.tt.labelSmall?.copyWith(fontWeight: FontWeight.w700, letterSpacing: 0.8)),
          ),
          CardList(gap: 10, children: [for (final n in e.value) NotificationTile(key: ValueKey(n.id), notification: n)]),
          const SizedBox(height: 8),
        ],
    ];
  }

  @override
  Widget build(BuildContext context) {
    final unread = ref.watch(unreadNotificationsProvider);
    return Scaffold(
      appBar: BrandAppBar(
        title: const Text('Notifications'),
        subtitle: unread == 0 ? "You're all caught up" : '$unread unread',
      ),
      body: RefreshIndicator(
        onRefresh: () => ref.refresh(notificationsProvider.future),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(AppTheme.pagePadding, 12, AppTheme.pagePadding, 24),
          children: [
            Row(children: [
              Expanded(
                child: ChipBar(
                  labels: ['All', 'Unread · $unread'],
                  selected: _tab,
                  onSelected: (i) => setState(() => _tab = i),
                ),
              ),
              if (unread > 0) TextButton(onPressed: _markAll, child: const Text('Mark all read')),
            ]),
            const SizedBox(height: 8),
            AsyncSection<List<AppNotification>>(
              value: ref.watch(notificationsProvider),
              skeletons: 5,
              onRetry: () => ref.invalidate(notificationsProvider),
              builder: (all) {
                final items = _tab == 1 ? all.where((n) => !n.isRead).toList() : all;
                if (items.isEmpty) {
                  return Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: MessageBlock(
                      _tab == 1
                          ? 'No unread notifications.'
                          : "You're up to date. Messages, likes, comments, follows and club activity will appear here.",
                      icon: LucideIcons.bellOff,
                    ),
                  );
                }
                return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: _grouped(items));
              },
            ),
            const SizedBox(height: 4),
            Text('Tip: press and hold a notification to mark it read or unread.',
                textAlign: TextAlign.center, style: context.tt.labelSmall),
          ],
        ),
      ),
    );
  }
}
