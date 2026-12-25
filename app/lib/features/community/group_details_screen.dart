import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/widgets.dart';
import '../../core/widgets/space_photo.dart';
import '../../data/models.dart';
import '../../data/providers.dart';
import '../help/help_feed_screen.dart';
import '../help/post_card.dart';
import '../network/member_list.dart';
import 'community_screen.dart';

class GroupDetailsScreen extends ConsumerWidget {
  const GroupDetailsScreen({super.key, required this.communityId, this.initialTab = 0});
  final String communityId;
  final int initialTab; // 1 = Members (opened from a join-request notification)

  Future<void> _compose(BuildContext context, WidgetRef ref) async {
    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => ComposePostSheet(spaceType: 'community', spaceId: communityId, heading: 'Create post'),
    );
    if (ok == true) ref.invalidate(spacePostsProvider(('community', communityId)));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final group = ref.watch(communityProvider(communityId));
    final g = group.valueOrNull;
    final isAdmin = ref.watch(currentProfileProvider).valueOrNull?.isAdmin ?? false;

    return DefaultTabController(
      length: 2,
      initialIndex: initialTab,
      child: Scaffold(
        appBar: BrandAppBar(title: Text(g?.name ?? 'Community')),
        floatingActionButton: (g?.isMember ?? false)
            ? FloatingActionButton.extended(
                onPressed: () => _compose(context, ref),
                icon: const Icon(LucideIcons.pencil),
                label: const Text('Create post'),
              )
            : null,
        body: AsyncSection<Community>(
          value: group,
          skeletons: 4,
          onRetry: () => ref.invalidate(communityProvider(communityId)),
          builder: (c) => NestedScrollView(
            headerSliverBuilder: (_, __) => [
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(AppTheme.pagePadding, 16, AppTheme.pagePadding, 12),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: headerCardDecoration(context),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Row(children: [
                          EditableSpacePhoto(
                            url: c.photoUrl,
                            icon: c.isPublic ? LucideIcons.users : LucideIcons.lock,
                            canEdit: c.canModerate || isAdmin,
                            onUpload: (p) async {
                              await ref.read(communityRepositoryProvider).uploadSpacePhoto('community', c.id, p.bytes, p.extension);
                              ref.invalidate(communityProvider(c.id));
                              ref.invalidate(communitiesProvider);
                            },
                            onRemove: () async {
                              await ref.read(communityRepositoryProvider).clearSpacePhoto('community', c.id);
                              ref.invalidate(communityProvider(c.id));
                              ref.invalidate(communitiesProvider);
                            },
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text('Community · ${c.isPublic ? 'Public' : 'Private'} group', style: context.tt.labelSmall),
                              const SizedBox(height: 2),
                              Text(c.name, style: context.tt.titleLarge),
                            ]),
                          ),
                        ]),
                        const SizedBox(height: 6),
                        LinkText(c.description, style: context.tt.bodyMedium),
                        const SizedBox(height: 10),
                        Wrap(spacing: 8, children: [
                          StatusChip(plural(c.memberCount, 'member')),
                          StatusChip(c.isPublic ? 'Public' : 'Private'),
                          if (c.myRole != null && c.isMember) StatusChip(c.myRole![0].toUpperCase() + c.myRole!.substring(1)),
                        ]),
                        const SizedBox(height: 12),
                        CommunityJoinButton(community: c, expand: true),
                      ]),
                    ),
                    if (c.canModerate) ...[
                      const SizedBox(height: 12),
                      ResourceTile(
                        icon: LucideIcons.shieldCheck,
                        title: 'You are viewing as ${c.myRole}',
                        subtitle: 'Review requests in Members, keep discussions helpful and enforce community rules.',
                      ),
                    ],
                  ]),
                ),
              ),
              const SliverToBoxAdapter(
                child: PillTabBar(
                  margin: EdgeInsets.fromLTRB(AppTheme.pagePadding, 0, AppTheme.pagePadding, 8),
                  tabs: [Tab(text: 'Posts'), Tab(text: 'Members')],
                ),
              ),
            ],
            body: TabBarView(children: [
              _GroupPosts(community: c),
              // Private group: the member list is for members only too.
              if (!c.isPublic && !c.isMember)
                const Padding(
                  padding: EdgeInsets.fromLTRB(AppTheme.pagePadding, 16, AppTheme.pagePadding, 96),
                  child: MessageBlock('This is a private community. Members, posts and activity are visible to members only.',
                      title: 'Private community', icon: LucideIcons.lock),
                )
              else
              MemberList(
                value: ref.watch(communityMembersProvider(c.id)),
                onApprove: c.canModerate
                    ? (m) async {
                        try {
                          await ref.read(communityRepositoryProvider).approve(c.id, m.profile.id);
                          ref.invalidate(communityMembersProvider(c.id));
                        } catch (e) {
                          if (context.mounted) showError(context, e);
                        }
                      }
                    : null,
                onDecline: c.canModerate
                    ? (m) async {
                        try {
                          await ref.read(communityRepositoryProvider).remove(c.id, m.profile.id);
                          ref.invalidate(communityMembersProvider(c.id));
                          if (context.mounted) showSuccess(context, 'Request declined');
                        } catch (e) {
                          if (context.mounted) showError(context, e);
                        }
                      }
                    : null,
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

class _GroupPosts extends ConsumerWidget {
  const _GroupPosts({required this.community});
  final Community community;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final key = ('community', community.id);
    // Posts are for members only, in public and private groups.
    if (!community.isMember) {
      return const Padding(
        padding: EdgeInsets.fromLTRB(AppTheme.pagePadding, 16, AppTheme.pagePadding, 96),
        child: MessageBlock('Join this community to see and share posts.',
            title: 'Members only', icon: LucideIcons.lock),
      );
    }
    return RefreshIndicator(
      onRefresh: () => ref.refresh(spacePostsProvider(key).future),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(AppTheme.pagePadding, 16, AppTheme.pagePadding, 96),
        children: [
          AsyncSection<List<HelpPost>>(
            value: ref.watch(spacePostsProvider(key)),
            onRetry: () => ref.invalidate(spacePostsProvider(key)),
            builder: (posts) => posts.isEmpty
                ? const MessageBlock('No posts yet. Start the first conversation.', icon: LucideIcons.messagesSquare)
                : CardList(children: [for (final p in posts) PostCard(key: ValueKey(p.id), post: p)]),
          ),
        ],
      ),
    );
  }
}
