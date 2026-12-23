import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../core/realtime/realtime_scope.dart';
import '../../core/settings/app_settings.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/widgets.dart';
import '../../data/providers.dart';

/// Bottom navigation on phones, a navigation rail on tablets and desktop.
class MainShell extends ConsumerWidget {
  const MainShell({super.key, required this.shell});
  final StatefulNavigationShell shell;

  static const _items = [
    (LucideIcons.home, 'Home'),
    (LucideIcons.users, 'Network'),
    (LucideIcons.userCircle, 'Community'),
    (LucideIcons.bookOpen, 'Classroom'),
    (LucideIcons.messageCircle, 'Messages'),
  ];

  void _go(int i) => shell.goBranch(i, initialLocation: i == shell.currentIndex);

  Widget _icon(int i, int unread) {
    final icon = Icon(_items[i].$1, size: 22);
    if (i != 4 || unread == 0) return icon;
    return Badge(label: Text(unread > 99 ? '99+' : '$unread'), child: icon);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unread = ref.watch(unreadMessagesProvider);

    // New accounts finish their profile before using the app.
    final me = ref.watch(currentProfileProvider);
    final profile = me.valueOrNull;
    if (profile != null && !profile.profileCompleted && !me.isLoading) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) context.go('/complete-profile');
      });
    }
    final wide = MediaQuery.sizeOf(context).width >= 600;

    final body = Column(children: [
      const _OfflineBanner(),
      Expanded(child: shell),
    ]);

    // Every tab now uses the light page colour.
    return PageTone(
      child: RealtimeScope(
      child: wide
          ? Scaffold(
              body: Row(children: [
                NavigationRail(
                  leading: const Padding(
                    padding: EdgeInsets.only(top: 12, bottom: 20),
                    child: BrandMark(size: 42),
                  ),
                  selectedIndex: shell.currentIndex,
                  onDestinationSelected: _go,
                  labelType: NavigationRailLabelType.all,
                  destinations: [
                    for (var i = 0; i < _items.length; i++)
                      NavigationRailDestination(icon: _icon(i, unread), label: Text(_items[i].$2)),
                  ],
                ),
                const VerticalDivider(width: 1),
                Expanded(child: body),
              ]),
            )
          : Scaffold(
              body: body,
              bottomNavigationBar: NavigationBar(
                selectedIndex: shell.currentIndex,
                onDestinationSelected: _go,
                destinations: [
                  for (var i = 0; i < _items.length; i++)
                    NavigationDestination(icon: _icon(i, unread), label: _items[i].$2),
                ],
              ),
            ),
      ),
    );
  }
}

/// Thin banner while screens show saved data because the network is down.
class _OfflineBanner extends ConsumerWidget {
  const _OfflineBanner();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cache = ref.watch(localCacheProvider);
    return ValueListenableBuilder<bool>(
      valueListenable: cache.offline,
      builder: (context, offline, _) => AnimatedSize(
        duration: const Duration(milliseconds: 250),
        child: offline
            ? Material(
                color: context.cs.surfaceContainerHighest,
                child: SafeArea(
                  bottom: false,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    child: Row(children: [
                      Icon(LucideIcons.wifiOff, size: 16, color: context.muted),
                      const SizedBox(width: 8),
                      Expanded(child: Text("You're offline · showing saved data", style: context.tt.bodySmall)),
                      TextButton(onPressed: () => refreshAll(ref), child: const Text('Retry')),
                    ]),
                  ),
                ),
              )
            : const SizedBox(width: double.infinity),
      ),
    );
  }
}
