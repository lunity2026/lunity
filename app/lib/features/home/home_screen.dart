import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/widgets.dart';
import '../../data/models.dart';
import '../../data/providers.dart';
import '../help/post_card.dart';
import 'campus_update_sheet.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  static String _greeting() {
    final h = DateTime.now().hour;
    if (h < 12) return 'Good morning';
    if (h < 17) return 'Good afternoon';
    return 'Good evening';
  }

  Future<void> _refresh(WidgetRef ref) async {
    refreshAll(ref);
    ref.invalidate(myUpcomingEventsProvider);
    await ref.read(currentProfileProvider.future);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tt;
    final profile = ref.watch(currentProfileProvider).valueOrNull;
    final unreadAlerts = ref.watch(unreadNotificationsProvider);

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          onRefresh: () => _refresh(ref),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(AppTheme.pagePadding, 16, AppTheme.pagePadding, 24),
            children: [
              // Top row: app logo with the name and greeting, then search, notifications and my photo.
              Row(children: [
                const BrandMark(size: 46),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('LUnity',
                        style: t.titleLarge?.copyWith(fontWeight: FontWeight.w800, color: context.cs.primary, height: 1.1)),
                    Text('${_greeting()}, ${profile?.firstName ?? 'there'}',
                        style: t.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis),
                  ]),
                ),
                RoundIconButton(icon: LucideIcons.search, tooltip: 'Search', size: 42, onTap: () => context.push('/search')),
                const SizedBox(width: 8),
                RoundIconButton(
                  icon: LucideIcons.bell,
                  tooltip: 'Notifications',
                  size: 42,
                  badge: unreadAlerts,
                  onTap: () => context.push('/notifications'),
                ),
                const SizedBox(width: 8),
                Tooltip(
                  message: 'My profile',
                  child: InkWell(
                    onTap: profile == null ? null : () => context.push('/profile/${profile.id}'),
                    customBorder: const CircleBorder(),
                    child: Hero(
                      tag: 'me-avatar',
                      child: InitialsAvatar(name: profile?.fullName ?? '…', size: 42, imageUrl: profile?.avatarUrl),
                    ),
                  ),
                ),
              ]),
              const SizedBox(height: 20),

              PageHeader(
                title: 'Home',
                trailingTitle: profile == null || profile.isStudent ? null : StatusChip(roleLabel(profile.role)),
              ),
              const SizedBox(height: 16),

              // Staff answer help posts, so their main card is the open-help count.
              if (profile != null && profile.role == 'staff') ...[
                const _OpenHelpCard(),
                const SizedBox(height: 4),
              ] else
                const _WeekCard(),

              // Teachers and admins: big shortcuts to post an update or make a classroom.
              if (canPostCampusUpdate(profile)) ...[
                const SizedBox(height: 14),
                Row(children: [
                  Expanded(
                    child: _ActionTile(
                      icon: LucideIcons.send,
                      label: 'Post campus update',
                      dark: true,
                      onTap: () => showCampusUpdateSheet(context, ref),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _ActionTile(
                      icon: LucideIcons.plus,
                      label: 'Create classroom',
                      onTap: () => context.go('/classrooms'),
                    ),
                  ),
                ]),
              ],

              if (profile?.isAdmin ?? false) ...[
                const SizedBox(height: 12),
                ResourceTile(
                  icon: LucideIcons.shieldCheck,
                  title: 'Admin panel',
                  subtitle: 'Reviews, reports and members',
                  onTap: () => context.push('/admin'),
                ),
              ],

              // Campus updates, as a horizontal row of cards.
              const SectionHeader('Campus updates'),
              AsyncSection<List<CampusUpdate>>(
                value: ref.watch(campusUpdatesProvider(5)),
                onRetry: () => ref.invalidate(campusUpdatesProvider),
                builder: (items) => items.isEmpty
                    ? const MessageBlock('No campus updates right now.')
                    : SizedBox(
                        height: 150,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          clipBehavior: Clip.none,
                          itemCount: items.length,
                          separatorBuilder: (_, __) => const SizedBox(width: 12),
                          itemBuilder: (_, i) => _UpdateCard(update: items[i]),
                        ),
                      ),
              ),

              // Recent help
              SectionHeader('Recent help', actionLabel: 'Open feed', onAction: () => context.push('/help')),
              AsyncSection<List<HelpPost>>(
                value: ref.watch(recentPostsProvider),
                onRetry: () => ref.invalidate(recentPostsProvider),
                builder: (posts) => posts.isEmpty
                    ? const MessageBlock('No questions yet. Ask the first one!', icon: LucideIcons.helpCircle)
                    : CardList(children: [for (final p in posts) PostCard(key: ValueKey(p.id), post: p, compact: true)]),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Small campus-update card in the horizontal row: soft tag, title, who and when.
class _UpdateCard extends StatelessWidget {
  const _UpdateCard({required this.update});
  final CampusUpdate update;

  @override
  Widget build(BuildContext context) {
    final t = context.tt;
    final who = update.authorName ?? 'Campus';
    return SizedBox(
      width: 230,
      child: AppCard(
        onTap: () => context.push('/update/${update.id}'),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            StatusChip(update.category, color: categoryColor(update.category)),
            const Spacer(),
            if (update.attachment != null)
              Icon(update.attachment!.isImage ? LucideIcons.image : LucideIcons.paperclip, size: 15, color: context.muted),
          ]),
          const SizedBox(height: 10),
          Expanded(
            child: Text(update.title, style: t.titleMedium?.copyWith(height: 1.3), maxLines: 3, overflow: TextOverflow.ellipsis),
          ),
          Text('$who · ${timeAgo(update.createdAt)}', style: t.labelSmall, maxLines: 1, overflow: TextOverflow.ellipsis),
        ]),
      ),
    );
  }
}

/// Tag colour for a campus-update category.
Color categoryColor(String category) {
  switch (category.toLowerCase()) {
    case 'exam':
    case 'exams':
    case 'urgent':
      return AppColors.accent;
    case 'event':
    case 'events':
      return AppColors.primary;
    case 'holiday':
    case 'closure':
      return const Color(0xFF2A6FB0);
    default:
      return AppColors.primaryLight;
  }
}

/// Big shortcut tile (teachers and admins): dark ink or white.
class _ActionTile extends StatelessWidget {
  const _ActionTile({required this.icon, required this.label, required this.onTap, this.dark = false});
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool dark;

  @override
  Widget build(BuildContext context) {
    final bg = dark ? (context.isDark ? AppColors.primaryDark : AppColors.text) : context.cs.surface;
    final fg = dark ? Colors.white : context.cs.onSurface;
    return Material(
      color: bg,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppTheme.radiusLg),
        side: dark ? BorderSide.none : BorderSide(color: context.line),
      ),
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          height: 92,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              Icon(icon, size: 22, color: dark ? Colors.white : context.cs.primary),
              Text(label, style: context.tt.labelLarge?.copyWith(color: fg), maxLines: 2),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Staff home: how many help posts are still open, with a button to the feed.
class _OpenHelpCard extends ConsumerWidget {
  const _OpenHelpCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tt;
    final posts = ref.watch(helpFeedProvider(null)).valueOrNull;
    final open = posts?.where((p) => !p.isResolved).length;
    return TealCard(
      onTap: () => context.push('/help'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Help requests you can answer', style: t.bodySmall?.copyWith(color: Colors.white.withValues(alpha: 0.85))),
        const SizedBox(height: 10),
        Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
          Text(open == null ? '–' : '$open',
              style: t.displaySmall?.copyWith(color: Colors.white, fontSize: 40, height: 1)),
          const SizedBox(width: 8),
          Text('open in the feed', style: t.bodyMedium?.copyWith(color: Colors.white.withValues(alpha: 0.85))),
        ]),
        const SizedBox(height: 14),
        OnTealButton(label: 'Open help feed', onPressed: () => context.push('/help')),
      ]),
    );
  }
}

/// "Next up" teal card: next event from my clubs, with a one-tap join.
class _WeekCard extends ConsumerWidget {
  const _WeekCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tt;
    final events = ref.watch(myUpcomingEventsProvider).valueOrNull ?? const <ClubEvent>[];
    final next = events.isEmpty ? null : events.first;
    final soft = Colors.white.withValues(alpha: 0.85);

    if (next == null) {
      return TealCard(
        image: kCampusPhoto,
        onTap: () => context.push('/clubs'),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const OnTealPill('Next up'),
          const SizedBox(height: 12),
          Text('No upcoming events', style: t.titleLarge?.copyWith(color: Colors.white, fontSize: 20)),
          const SizedBox(height: 4),
          Text('Join a club to see its events here.', style: t.bodySmall?.copyWith(color: soft)),
          const SizedBox(height: 14),
          OnTealButton(label: 'Explore clubs', onPressed: () => context.push('/clubs')),
        ]),
      );
    }

    return TealCard(
      image: kCampusPhoto,
      onTap: () => context.push('/club/${next.clubId}'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          OnTealPill(events.length > 1 ? 'Next up · ${events.length} upcoming' : 'Next up'),
          const Spacer(),
          Flexible(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(color: const Color(0xB30F4F46), borderRadius: BorderRadius.circular(100)),
              child: Text(eventLabel(next.startsAt),
                  style: t.labelMedium?.copyWith(color: Colors.white), maxLines: 1, overflow: TextOverflow.ellipsis),
            ),
          ),
        ]),
        const SizedBox(height: 12),
        Text(next.title,
            style: t.titleLarge?.copyWith(color: Colors.white, fontSize: 20, height: 1.25),
            maxLines: 2,
            overflow: TextOverflow.ellipsis),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(
            child: Text(
              [if (next.location.isNotEmpty) next.location, if (next.attendees > 0) '${next.attendees} going'].join(' · '),
              style: t.bodySmall?.copyWith(color: soft),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(width: 10),
          _RsvpButton(event: next),
        ]),
      ]),
    );
  }
}

class _RsvpButton extends ConsumerStatefulWidget {
  const _RsvpButton({required this.event});
  final ClubEvent event;

  @override
  ConsumerState<_RsvpButton> createState() => _RsvpButtonState();
}

class _RsvpButtonState extends ConsumerState<_RsvpButton> {
  late bool _going = widget.event.going;

  Future<void> _toggle() async {
    final next = !_going;
    setState(() => _going = next);
    try {
      await ref.read(clubRepositoryProvider).rsvp(widget.event.id, next);
    } catch (e) {
      if (mounted) {
        setState(() => _going = !next);
        showError(context, e);
      }
    }
  }

  @override
  Widget build(BuildContext context) => FilledButton.icon(
        style: FilledButton.styleFrom(
          backgroundColor: Colors.white,
          foregroundColor: AppColors.text,
          minimumSize: const Size(0, 40),
          padding: const EdgeInsets.symmetric(horizontal: 14),
          shape: const StadiumBorder(),
        ),
        onPressed: _toggle,
        icon: Icon(_going ? LucideIcons.check : LucideIcons.plus, size: 16),
        label: Text(_going ? 'Going' : 'Join event'),
      );
}
