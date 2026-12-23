import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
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
            padding: const EdgeInsets.fromLTRB(AppTheme.pagePadding, 12, AppTheme.pagePadding, 28),
            children: [
              // Top bar: logo and page name, notifications and my avatar.
              Row(children: [
                const BrandMark(size: 40),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('LUnity', style: t.titleMedium?.copyWith(fontWeight: FontWeight.w800, color: context.cs.primary)),
                    Text('Home', style: t.bodySmall),
                  ]),
                ),
                _RoundButton(
                  tooltip: 'Notifications',
                  onTap: () => context.push('/notifications'),
                  child: Badge(
                    isLabelVisible: unreadAlerts > 0,
                    label: Text('$unreadAlerts'),
                    child: Icon(LucideIcons.bell, size: 20, color: context.cs.onSurface),
                  ),
                ),
                const SizedBox(width: 10),
                InkWell(
                  onTap: () => context.push('/settings'),
                  customBorder: const CircleBorder(),
                  child: Hero(
                    tag: 'me-avatar',
                    child: InitialsAvatar(name: profile?.fullName ?? '…', size: 42, imageUrl: profile?.avatarUrl),
                  ),
                ),
              ]),
              const SizedBox(height: 22),

              // Greeting
              Text('Hello, ${profile?.firstName ?? 'there'}! 👋', style: t.headlineSmall),
              const SizedBox(height: 4),
              Text(
                profile == null
                    ? 'Find what is happening on campus today'
                    : '${roleLabel(profile.role)} · ${DateFormat('EEEE, d MMMM').format(DateTime.now())}',
                style: t.bodyMedium?.copyWith(color: context.muted),
              ),
              const SizedBox(height: 16),

              SearchField(
                hint: 'Search people, classes, clubs…',
                onTap: () => context.push('/search'),
                onFilter: () => context.push('/search'),
              ),
              const SizedBox(height: 18),

              const _CampusBanner(),

              if (profile?.isAdmin ?? false) ...[
                const SizedBox(height: 14),
                ResourceTile(
                  icon: LucideIcons.shieldCheck,
                  title: 'Admin workspace',
                  subtitle: 'Role approvals, reports and campus announcements',
                  onTap: () => context.push('/admin'),
                ),
              ],

              // Next event
              SectionHeader('Upcoming event', actionLabel: 'View all', onAction: () => context.push('/clubs')),
              const _WeekCard(),

              // Campus updates, as a horizontal row of cards.
              // Teachers and admins get a "Post campus update" button; students and staff only read.
              const SectionHeader('Campus updates'),
              if (canPostCampusUpdate(profile)) ...[
                OutlinedButton.icon(
                  onPressed: () => showCampusUpdateSheet(context, ref),
                  icon: const Icon(LucideIcons.megaphone, size: 18),
                  label: const Text('Post campus update'),
                ),
                const SizedBox(height: 12),
              ],
              AsyncSection<List<CampusUpdate>>(
                value: ref.watch(campusUpdatesProvider(5)),
                onRetry: () => ref.invalidate(campusUpdatesProvider),
                builder: (items) => items.isEmpty
                    ? const MessageBlock('No campus updates right now.')
                    : SizedBox(
                        height: 168,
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
              SectionHeader('Recent help', actionLabel: 'View all', onAction: () => context.push('/help')),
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

/// Teal promo card under the search box (like an "Admissions open" banner).
class _CampusBanner extends StatelessWidget {
  const _CampusBanner();

  @override
  Widget build(BuildContext context) {
    final t = context.tt;
    return Container(
      decoration: BoxDecoration(
        gradient: AppColors.brandGradient,
        borderRadius: BorderRadius.circular(AppTheme.radiusLg + 2),
        boxShadow: [BoxShadow(color: AppColors.primary.withValues(alpha: 0.28), blurRadius: 22, offset: const Offset(0, 10))],
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(children: [
        Positioned(
          right: -36,
          top: -36,
          child: Container(
            width: 150,
            height: 150,
            decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white.withValues(alpha: 0.08)),
          ),
        ),
        Positioned(
          right: 18,
          bottom: 18,
          child: Icon(LucideIcons.graduationCap, size: 64, color: Colors.white.withValues(alpha: 0.18)),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(100),
              ),
              child: Text('LEADING UNIVERSITY',
                  style: t.labelSmall?.copyWith(color: Colors.white, letterSpacing: 1.1, fontWeight: FontWeight.w700)),
            ),
            const SizedBox(height: 12),
            Text('Your campus,\nall in one place', style: t.titleLarge?.copyWith(color: Colors.white, fontSize: 20, height: 1.2)),
            const SizedBox(height: 6),
            Padding(
              padding: const EdgeInsets.only(right: 70),
              child: Text('Join clubs, get help and meet people from every department.',
                  style: t.bodySmall?.copyWith(color: Colors.white.withValues(alpha: 0.85))),
            ),
            const SizedBox(height: 14),
            FilledButton(
              onPressed: () => context.go('/community'),
              style: FilledButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: AppColors.primary,
                minimumSize: const Size(0, 40),
                padding: const EdgeInsets.symmetric(horizontal: 16),
              ),
              child: const Row(mainAxisSize: MainAxisSize.min, children: [
                Text('Explore community'),
                SizedBox(width: 6),
                Icon(LucideIcons.arrowRight, size: 16),
              ]),
            ),
          ]),
        ),
      ]),
    );
  }
}

/// Small campus-update card in the horizontal row.
class _UpdateCard extends StatelessWidget {
  const _UpdateCard({required this.update});
  final CampusUpdate update;

  @override
  Widget build(BuildContext context) {
    final t = context.tt;
    return SizedBox(
      width: 250,
      child: Container(
        decoration: softCardDecoration(context),
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(AppTheme.radiusLg),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => context.push('/update/${update.id}'),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  const IconTile(LucideIcons.megaphone, size: 36),
                  const SizedBox(width: 10),
                  Expanded(child: Text(update.category, style: t.labelMedium?.copyWith(color: context.cs.primary))),
                  Text(timeAgo(update.createdAt), style: t.labelSmall),
                ]),
                const SizedBox(height: 10),
                Text(update.title, style: t.titleMedium, maxLines: 2, overflow: TextOverflow.ellipsis),
                const SizedBox(height: 4),
                Expanded(child: Text(update.body, style: t.bodySmall, maxLines: 2, overflow: TextOverflow.ellipsis)),
                if (update.attachment != null)
                  Row(children: [
                    Icon(update.attachment!.isImage ? LucideIcons.image : LucideIcons.paperclip,
                        size: 14, color: context.muted),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(update.attachment!.isImage ? 'Photo attached' : update.attachment!.name,
                          style: t.labelSmall, maxLines: 1, overflow: TextOverflow.ellipsis),
                    ),
                  ]),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// "Upcoming event" card: next event from my clubs, with details and a one-tap join.
class _WeekCard extends ConsumerWidget {
  const _WeekCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tt;
    final events = ref.watch(myUpcomingEventsProvider).valueOrNull ?? const <ClubEvent>[];
    final next = events.isEmpty ? null : events.first;

    if (next == null) {
      return AppCard(
        child: Row(children: [
          const IconTile(LucideIcons.calendarDays, size: 46),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('No upcoming events', style: t.titleMedium),
              const SizedBox(height: 2),
              Text('Join a club to see its events here.', style: t.bodySmall),
            ]),
          ),
          OutlinedButton(
            onPressed: () => context.push('/clubs'),
            style: OutlinedButton.styleFrom(minimumSize: const Size(0, 38), padding: const EdgeInsets.symmetric(horizontal: 14)),
            child: const Text('Explore'),
          ),
        ]),
      );
    }

    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const IconTile(LucideIcons.calendarDays, size: 46),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(next.title, style: t.titleMedium, maxLines: 2, overflow: TextOverflow.ellipsis),
              const SizedBox(height: 2),
              Text(next.location.isEmpty ? 'Club event' : next.location,
                  style: t.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis),
            ]),
          ),
          if (events.length > 1) StatusChip('${events.length} upcoming'),
        ]),
        const SizedBox(height: 12),
        // Date strip
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: context.cs.primaryContainer.withValues(alpha: context.isDark ? 1 : 0.55),
            borderRadius: BorderRadius.circular(AppTheme.radiusMd),
          ),
          child: Row(children: [
            Icon(LucideIcons.clock, size: 16, color: context.cs.primary),
            const SizedBox(width: 8),
            Expanded(child: Text(eventLabel(next.startsAt), style: t.labelMedium)),
            if (next.attendees > 0) Text('${next.attendees} going', style: t.labelSmall),
          ]),
        ),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(
            child: OutlinedButton(
              onPressed: () => context.push('/club/${next.clubId}'),
              style: OutlinedButton.styleFrom(minimumSize: const Size(0, 44)),
              child: const Text('View details'),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(child: _RsvpButton(event: next)),
        ]),
      ]),
    );
  }
}

/// White round icon button with a soft shadow (top bar).
class _RoundButton extends StatelessWidget {
  const _RoundButton({required this.child, required this.onTap, required this.tooltip});
  final Widget child;
  final VoidCallback onTap;
  final String tooltip;

  @override
  Widget build(BuildContext context) => Tooltip(
        message: tooltip,
        child: Container(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: context.cs.surface,
            boxShadow: context.isDark ? null : AppColors.cardShadow,
          ),
          child: Material(
            color: Colors.transparent,
            shape: const CircleBorder(),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: onTap,
              child: SizedBox(width: 42, height: 42, child: Center(child: child)),
            ),
          ),
        ),
      );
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
        style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
        onPressed: _toggle,
        icon: Icon(_going ? LucideIcons.check : LucideIcons.plus, size: 16),
        label: Text(_going ? 'Going' : 'Join event'),
      );
}
