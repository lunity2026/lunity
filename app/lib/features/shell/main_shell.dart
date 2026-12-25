import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../core/realtime/realtime_scope.dart';
import '../../core/settings/app_settings.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/widgets.dart';
import '../../data/providers.dart';

/// Floating dark pill navigation on phones, a navigation rail on tablets and desktop.
class MainShell extends ConsumerWidget {
  const MainShell({super.key, required this.shell});
  final StatefulNavigationShell shell;

  static const _items = [
    (LucideIcons.home, 'Home'),
    (LucideIcons.users, 'Network'),
    (LucideIcons.layoutGrid, 'Community'),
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
              bottomNavigationBar: _PillNav(
                items: _items,
                selected: shell.currentIndex,
                unread: unread,
                onSelect: _go,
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


/// Dark floating pill with icon-only tabs; the open tab sits in a white circle.
class _PillNav extends StatelessWidget {
  const _PillNav({required this.items, required this.selected, required this.unread, required this.onSelect});
  final List<(IconData, String)> items;
  final int selected;
  final int unread;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final dark = context.isDark;
    final pill = dark ? const Color(0xFF223130) : const Color(0xFF12302B);
    return ColoredBox(
      color: Theme.of(context).scaffoldBackgroundColor,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
          child: Center(
            heightFactor: 1,
            child: Container(
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(
                color: pill,
                borderRadius: BorderRadius.circular(100),
                boxShadow: dark
                    ? null
                    : const [BoxShadow(color: Color(0x470F2F2A), blurRadius: 30, offset: Offset(0, 12))],
              ),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                for (var i = 0; i < items.length; i++) ...[
                  if (i > 0) const SizedBox(width: 6),
                  _PillNavItem(
                    icon: items[i].$1,
                    label: items[i].$2,
                    active: i == selected,
                    badge: i == 4 ? unread : 0,
                    onTap: () => onSelect(i),
                  ),
                ],
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

class _PillNavItem extends StatelessWidget {
  const _PillNavItem({required this.icon, required this.label, required this.active, required this.badge, required this.onTap});
  final IconData icon;
  final String label;
  final bool active;
  final int badge;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final fg = active ? const Color(0xFF12302B) : Colors.white.withValues(alpha: 0.78);
    Widget glyph = Icon(icon, size: 22, color: fg);
    if (badge > 0) {
      glyph = Badge(label: Text(badge > 99 ? '99+' : '$badge'), child: glyph);
    }
    return Semantics(
      button: true,
      selected: active,
      label: label,
      child: Tooltip(
        message: label,
        child: InkWell(
          onTap: onTap,
          customBorder: const CircleBorder(),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOut,
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: active ? Colors.white : Colors.transparent,
            ),
            child: Center(child: ExcludeSemantics(child: glyph)),
          ),
        ),
      ),
    );
  }
}
