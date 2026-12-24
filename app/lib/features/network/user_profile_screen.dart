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

    return Scaffold(
      appBar: BrandAppBar(
        title: const Text('Profile'),
        actions: [
          if (isMe) IconButton(onPressed: () => context.push('/settings'), icon: const Icon(LucideIcons.settings)),
          if (!isMe && profile.hasValue)
            IconButton(onPressed: () => _more(profile.value!), icon: const Icon(LucideIcons.moreVertical)),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(profileStatsProvider(widget.userId));
          ref.invalidate(userPostsProvider(widget.userId));
          await ref.refresh(profileProvider(widget.userId).future);
        },
        child: ListView(
          padding: const EdgeInsets.fromLTRB(AppTheme.pagePadding, 16, AppTheme.pagePadding, 32),
          children: [
            AsyncSection<Profile>(
              value: profile,
              skeletons: 2,
              onRetry: () => ref.invalidate(profileProvider(widget.userId)),
              builder: (p) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const SizedBox(height: 4),
                // Profile card: avatar beside the name, bio, interests and three stat boxes.
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: headerCardDecoration(context),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Container(
                        padding: const EdgeInsets.all(3),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: context.cs.primaryContainer, width: 3),
                        ),
                        child: InitialsAvatar(name: p.fullName, imageUrl: p.avatarUrl, size: 78, online: online),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(p.fullName, style: context.tt.titleLarge?.copyWith(fontSize: 20)),
                          const SizedBox(height: 2),
                          Text(p.designation ?? p.meta, style: context.tt.bodySmall),
                          const SizedBox(height: 8),
                          Wrap(spacing: 6, runSpacing: 6, children: [
                            StatusChip(roleLabel(p.role)),
                            if (online) const StatusChip('Active now', color: AppColors.success),
                          ]),
                        ]),
                      ),
                    ]),
                    const SizedBox(height: 16),
                    Row(children: [
                      Expanded(child: StatBlock(value: '${stats?.followers ?? '–'}', label: 'Followers', boxed: true)),
                      const SizedBox(width: 8),
                      Expanded(child: StatBlock(value: '${stats?.following ?? '–'}', label: 'Following', boxed: true)),
                      const SizedBox(width: 8),
                      Expanded(child: StatBlock(value: '${stats?.posts ?? '–'}', label: 'Posts', boxed: true)),
                    ]),
                    if ((p.bio ?? '').isNotEmpty) ...[
                      const SizedBox(height: 16),
                      Text('About', style: context.tt.titleMedium),
                      const SizedBox(height: 4),
                      LinkText(p.bio!, style: context.tt.bodyMedium),
                    ],
                    if (p.interests.isNotEmpty) ...[
                      const SizedBox(height: 14),
                      Text('Interests', style: context.tt.titleMedium),
                      const SizedBox(height: 8),
                      Wrap(spacing: 8, runSpacing: 8, children: [
                        for (final i in p.interests)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                            decoration: BoxDecoration(
                              color: context.cs.primaryContainer.withValues(alpha: context.isDark ? 1 : 0.6),
                              borderRadius: BorderRadius.circular(100),
                            ),
                            child: Text(i, style: context.tt.labelMedium?.copyWith(color: context.cs.primary)),
                          ),
                      ]),
                    ],
                  ]),
                ),
                const SizedBox(height: 16),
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
                ChipBar(labels: const ['Posts', 'About'], selected: _tab, onSelected: (i) => setState(() => _tab = i)),
                const SizedBox(height: 16),
                if (_tab == 0)
                  AsyncSection<List<HelpPost>>(
                    value: ref.watch(userPostsProvider(p.id)),
                    builder: (posts) => posts.isEmpty
                        ? const MessageBlock('No posts yet.', icon: LucideIcons.fileText)
                        : CardList(children: [for (final post in posts) PostCard(key: ValueKey(post.id), post: post, compact: true)]),
                  )
                else
                  AppCard(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      _About(LucideIcons.graduationCap, 'Role', p.role[0].toUpperCase() + p.role.substring(1)),
                      if (p.universityId.isNotEmpty)
                        _About(LucideIcons.badgeCheck, p.isStudent ? 'Student ID' : 'University ID', p.universityId),
                      if ((p.department ?? '').isNotEmpty) _About(LucideIcons.building2, 'Department', p.department!),
                      if ((p.batch ?? '').isNotEmpty) _About(LucideIcons.calendar, 'Batch', p.batch!),
                      _About(LucideIcons.mail, 'University email', p.email),
                    ]),
                  ),
              ]),
            ),
          ],
        ),
      ),
    );
  }
}

class _About extends StatelessWidget {
  const _About(this.icon, this.label, this.value);
  final IconData icon;
  final String label, value;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(children: [
          IconTile(icon, size: 36),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(label, style: context.tt.labelSmall),
              Text(value, style: context.tt.bodyMedium),
            ]),
          ),
        ]),
      );
}
