import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../core/theme/app_colors.dart';
import '../../core/realtime/realtime_scope.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/widgets.dart';
import '../../data/models.dart';
import '../../data/providers.dart';
import '../help/post_card.dart';
import '../help/post_details_screen.dart';
import 'person_card.dart';

class UserProfileScreen extends ConsumerStatefulWidget {
  const UserProfileScreen({super.key, required this.userId});
  final String userId;

  @override
  ConsumerState<UserProfileScreen> createState() => _UserProfileScreenState();
}

class _UserProfileScreenState extends ConsumerState<UserProfileScreen> {
  int _tab = 0; // Posts, About
  bool _busy = false;

  Future<void> _toggleFollow(bool following) async {
    setState(() => _busy = true);
    try {
      final repo = ref.read(profileRepositoryProvider);
      if (following) {
        await repo.unfollow(widget.userId);
      } else {
        await repo.follow(widget.userId);
      }
      ref.invalidate(profileStatsProvider(widget.userId));
      ref.invalidate(followingIdsProvider);
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _more(Profile p) async {
    final action = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(leading: const Icon(LucideIcons.flag), title: const Text('Report profile'), onTap: () => Navigator.pop(ctx, 'report')),
          ListTile(
            leading: Icon(LucideIcons.ban, color: ctx.cs.error),
            title: Text('Block ${p.firstName}', style: TextStyle(color: ctx.cs.error)),
            onTap: () => Navigator.pop(ctx, 'block'),
          ),
          const SizedBox(height: 8),
        ]),
      ),
    );
    if (!mounted || action == null) return;
    if (action == 'report') {
      await reportContent(context, ref, targetType: 'profile', targetId: p.id);
    } else {
      final ok = await confirmDialog(context,
          title: 'Block ${p.firstName}?',
          message: "${p.firstName} won't be able to message you or send new requests. You can unblock them in Settings.",
          confirmLabel: 'Block',
          destructive: true);
      if (!ok) return;
      try {
        await ref.read(profileRepositoryProvider).block(p.id);
        ref.invalidate(followingIdsProvider);
        if (mounted) {
          showSuccess(context, '${p.firstName} is blocked');
          context.pop();
        }
      } catch (e) {
        if (mounted) showError(context, e);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final uid = ref.watch(currentUserIdProvider);
    final isMe = widget.userId == uid;
    final profile = ref.watch(profileProvider(widget.userId));
    final stats = ref.watch(profileStatsProvider(widget.userId)).valueOrNull;
    final online = ref.watch(onlineUsersProvider).contains(widget.userId);

    final canPop = Navigator.of(context).canPop();
    return PageTone(
      teal: true,
      child: Scaffold(
        body: RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(profileStatsProvider(widget.userId));
            ref.invalidate(userPostsProvider(widget.userId));
            await ref.refresh(profileProvider(widget.userId).future);
          },
          child: ListView(
            padding: const EdgeInsets.only(bottom: 32),
            children: [
              Stack(children: [
                // Teal band with the page title and round buttons.
                Container(
                  height: 210,
                  color: context.isDark ? AppColors.primaryDark : AppColors.primary,
                  child: Stack(children: [
                    Positioned(
                      right: -50,
                      top: -60,
                      child: Container(
                        width: 190,
                        height: 190,
                        decoration: const BoxDecoration(shape: BoxShape.circle, color: AppColors.primaryLight),
                      ),
                    ),
                    Positioned(
                      left: -40,
                      bottom: -90,
                      child: Container(
                        width: 160,
                        height: 160,
                        decoration: const BoxDecoration(shape: BoxShape.circle, color: AppColors.primaryDark),
                      ),
                    ),
                    SafeArea(
                      bottom: false,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(AppTheme.pagePadding, 12, AppTheme.pagePadding, 0),
                        child: Row(children: [
                          if (canPop) ...[
                            RoundIconButton(
                              icon: LucideIcons.chevronLeft,
                              tooltip: 'Back',
                              onTeal: true,
                              onTap: () => context.pop(),
                            ),
                            const SizedBox(width: 12),
                          ],
                          Expanded(
                            child: Text(isMe ? 'My profile' : 'Profile',
                                style: context.tt.displaySmall?.copyWith(color: Colors.white, fontSize: 28)),
                          ),
                          if (isMe)
                            RoundIconButton(
                              icon: LucideIcons.settings,
                              tooltip: 'Settings',
                              onTeal: true,
                              onTap: () => context.push('/settings'),
                            ),
                          if (!isMe && profile.hasValue)
                            RoundIconButton(
                              icon: LucideIcons.moreVertical,
                              tooltip: 'More',
                              onTeal: true,
                              onTap: () => _more(profile.value!),
                            ),
                        ]),
                      ),
                    ),
                  ]),
                ),
                // White profile card overlapping the band.
                Padding(
                  padding: EdgeInsets.fromLTRB(
                      AppTheme.pagePadding, 130 + MediaQuery.paddingOf(context).top * 0.5, AppTheme.pagePadding, 0),
                  child: AsyncSection<Profile>(
                    value: profile,
                    skeletons: 1,
                    onRetry: () => ref.invalidate(profileProvider(widget.userId)),
                    builder: (p) => Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: context.cs.surface,
                        borderRadius: BorderRadius.circular(AppTheme.radiusLg + 4),
                        boxShadow: context.isDark
                            ? null
                            : const [BoxShadow(color: Color(0x1A0F3D36), blurRadius: 28, offset: Offset(0, 10))],
                      ),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Row(children: [
                          InitialsAvatar(name: p.fullName, imageUrl: p.avatarUrl, size: 76, online: online, square: true),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(p.fullName,
                                  style: context.tt.titleLarge?.copyWith(fontSize: 20, fontWeight: FontWeight.w800),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis),
                              const SizedBox(height: 2),
                              Text(
                                [roleLabel(p.role), if ((p.designation ?? '').isNotEmpty) p.designation! else p.meta]
                                    .where((e) => e.isNotEmpty)
                                    .join(' · '),
                                style: context.tt.bodySmall,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 8),
                              Wrap(spacing: 6, runSpacing: 6, children: [
                                const StatusChip('Verified · Leading University'),
                                if (online) const StatusChip('Active now', color: AppColors.success),
                              ]),
                            ]),
                          ),
                        ]),
                        const SizedBox(height: 16),
                        Row(children: [
                          Expanded(child: _Stat(value: '${stats?.posts ?? '–'}', label: 'Posts')),
                          const SizedBox(width: 8),
                          Expanded(child: _Stat(value: '${stats?.followers ?? '–'}', label: 'Followers')),
                          const SizedBox(width: 8),
                          Expanded(child: _Stat(value: '${stats?.following ?? '–'}', label: 'Following')),
                        ]),
                      ]),
                    ),
                  ),
                ),
              ]),
              if (profile.hasValue) _body(context, profile.value!, stats, isMe),
            ],
          ),
        ),
      ),
    );
  }

  Widget _body(BuildContext context, Profile p, ProfileStats? stats, bool isMe) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppTheme.pagePadding, 16, AppTheme.pagePadding, 0),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (isMe)
          OutlinedButton.icon(
            onPressed: () => context.push('/edit-profile'),
            icon: const Icon(LucideIcons.pencil, size: 16),
            label: const Text('Edit your profile'),
          )
        else
          Row(children: [
            Expanded(
              child: (stats?.iFollow ?? false)
                  ? OutlinedButton(onPressed: _busy ? null : () => _toggleFollow(true), child: const Text('Following'))
                  : FilledButton(onPressed: _busy ? null : () => _toggleFollow(false), child: const Text('Follow')),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => openChatWith(context, ref, p.id),
                icon: const Icon(LucideIcons.messageCircle, size: 16),
                label: const Text('Message'),
              ),
            ),
          ]),
        const SizedBox(height: 16),
        PillSwitch(labels: const ['Posts', 'About'], selected: _tab, onChanged: (i) => setState(() => _tab = i)),
        const SizedBox(height: 16),
        if (_tab == 0)
          AsyncSection<List<HelpPost>>(
            value: ref.watch(userPostsProvider(p.id)),
            builder: (posts) => posts.isEmpty
                ? const MessageBlock('No posts yet.', icon: LucideIcons.fileText)
                : CardList(children: [for (final post in posts) PostCard(key: ValueKey(post.id), post: post, compact: true)]),
          )
        else ...[
          AppCard(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Builder(builder: (_) {
              final rows = <(String, String)>[
                ('Email', p.email),
                ('Role', roleLabel(p.role)),
                if (p.universityId.isNotEmpty) (p.isStudent ? 'Student ID' : 'University ID', p.universityId),
                if ((p.department ?? '').isNotEmpty) ('Department', p.department!),
                if ((p.batch ?? '').isNotEmpty) ('Batch', p.batch!),
              ];
              return Column(children: [
                for (var i = 0; i < rows.length; i++) _About(rows[i].$1, rows[i].$2, last: i == rows.length - 1),
              ]);
            }),
          ),
          if ((p.bio ?? '').isNotEmpty) ...[
            const SectionHeader('About me'),
            AppCard(child: LinkText(p.bio!, style: context.tt.bodyMedium)),
          ],
          if (p.interests.isNotEmpty) ...[
            const SectionHeader('Interests'),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final i in p.interests) StatusChip(i),
            ]),
          ],
          if (isMe) const _UpcomingActivities(),
        ],
      ]),
    );
  }
}

/// Number in a light grey box (profile card).
class _Stat extends StatelessWidget {
  const _Stat({required this.value, required this.label});
  final String value, label;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
        decoration: BoxDecoration(
          color: context.isDark ? context.cs.surfaceContainerHighest : AppColors.canvas,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(value, style: context.tt.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
          Text(label, style: context.tt.labelSmall, maxLines: 1, overflow: TextOverflow.ellipsis),
        ]),
      );
}

/// My next club events, shown on my own profile's About tab.
class _UpcomingActivities extends ConsumerWidget {
  const _UpcomingActivities();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final events = ref.watch(myUpcomingEventsProvider).valueOrNull ?? const <ClubEvent>[];
    if (events.isEmpty) return const SizedBox.shrink();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const SectionHeader('Upcoming activities'),
      for (final e in events.take(3))
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: AppCard(
            color: context.isDark ? context.cs.primaryContainer : AppColors.primaryContainer,
            onTap: () => context.push('/club/${e.clubId}'),
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(e.title, style: context.tt.titleSmall, maxLines: 1, overflow: TextOverflow.ellipsis),
                  const SizedBox(height: 2),
                  Text([eventLabel(e.startsAt), if (e.location.isNotEmpty) e.location].join(' · '),
                      style: context.tt.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis),
                ]),
              ),
              if (e.going) ...[const SizedBox(width: 8), StatusChip('Going', color: context.cs.primary)],
            ]),
          ),
        ),
    ]);
  }
}

class _About extends StatelessWidget {
  const _About(this.label, this.value, {this.last = false});
  final String label, value;
  final bool last;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          border: last ? null : Border(bottom: BorderSide(color: context.line)),
        ),
        child: Row(children: [
          Text(label, style: context.tt.bodySmall),
          const SizedBox(width: 16),
          Expanded(
            child: Text(value,
                textAlign: TextAlign.right,
                style: context.tt.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
                maxLines: 2,
                overflow: TextOverflow.ellipsis),
          ),
        ]),
      );
}
