import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../core/theme/app_colors.dart';
import '../../core/realtime/realtime_scope.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/attachments.dart';
import '../../core/widgets/widgets.dart';
import '../../data/models.dart';
import '../../data/providers.dart';

class PostCard extends ConsumerStatefulWidget {
  const PostCard({super.key, required this.post, this.compact = false, this.showThreadLink = true});
  final HelpPost post;
  final bool compact;

  /// Hidden on the Help discussion page, where the thread is already open.
  final bool showThreadLink;

  @override
  ConsumerState<PostCard> createState() => _PostCardState();
}

class _PostCardState extends ConsumerState<PostCard> {
  late bool _reacted = widget.post.reactedByMe;
  late int _count = widget.post.helpfulCount;

  Future<void> _toggle() async {
    HapticFeedback.lightImpact();
    // Optimistic update, rolled back on failure.
    final next = !_reacted;
    setState(() {
      _reacted = next;
      _count += next ? 1 : -1;
    });
    try {
      await ref.read(postsRepositoryProvider).setHelpful(widget.post.id, next);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _reacted = !next;
        _count += next ? -1 : 1;
      });
      showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.post;
    final t = context.tt;
    final online = ref.watch(onlineUsersProvider).contains(p.authorId);
    return AppCard(
      padding: const EdgeInsets.all(18),
      // Club and community posts open their own page, separate from Help.
      onTap: () => context.push(p.isSpacePost ? '/space-post/${p.id}' : '/post/${p.id}'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              GestureDetector(
                onTap: () => context.push('/profile/${p.authorId}'),
                child: InitialsAvatar(name: p.authorName, online: online),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(p.authorName, style: t.titleMedium, maxLines: 1, overflow: TextOverflow.ellipsis),
                    Text(
                      [if (p.authorMeta.isNotEmpty) p.authorMeta, timeAgo(p.createdAt)].join(' · '),
                      style: t.bodySmall,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
          // Topic and Open/Resolved belong to Help questions only.
          if (!p.isSpacePost) ...[
            const SizedBox(height: 12),
            Wrap(spacing: 6, children: [
              StatusChip(p.isResolved ? 'Resolved' : 'Open',
                  color: p.isResolved ? AppColors.success : context.cs.primary),
              StatusChip(p.topicLabel, color: AppColors.textMuted),
            ]),
          ],
          const SizedBox(height: 12),
          Text(p.title, style: t.titleMedium?.copyWith(fontSize: 16.5, fontWeight: FontWeight.w700, letterSpacing: -0.2)),
          if (p.body.isNotEmpty) ...[
            const SizedBox(height: 6),
            LinkText(
              p.body,
              style: t.bodyMedium,
              // Full text on the post's own page; a short preview in feeds.
              maxLines: widget.showThreadLink ? (widget.compact ? 2 : 3) : null,
              overflow: widget.showThreadLink ? TextOverflow.ellipsis : null,
            ),
          ],
          if (p.attachment != null) ...[
            const SizedBox(height: 10),
            AttachmentView(p.attachment!, compact: widget.compact),
          ],
          const SizedBox(height: 12),
          const Divider(height: 1),
          const SizedBox(height: 4),
          Row(
            children: [
              InkWell(
                onTap: _toggle,
                borderRadius: BorderRadius.circular(8),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
                  child: Row(children: [
                    AnimatedScale(
                      scale: _reacted ? 1.2 : 1,
                      duration: const Duration(milliseconds: 180),
                      child: Icon(LucideIcons.heart, size: 18, color: _reacted ? context.cs.primary : context.muted),
                    ),
                    const SizedBox(width: 6),
                    Text(p.isSpacePost ? '$_count ${_count == 1 ? 'like' : 'likes'}' : '$_count helpful', style: t.bodySmall),
                  ]),
                ),
              ),
              const SizedBox(width: 16),
              Icon(LucideIcons.messageCircle, size: 18, color: context.muted),
              const SizedBox(width: 6),
              Text(p.isSpacePost ? plural(p.replyCount, 'comment') : plural(p.replyCount, 'reply').replaceFirst('replys', 'replies'),
                  style: t.bodySmall),
              if (widget.showThreadLink) ...[
                const Spacer(),
                Text(p.isSpacePost ? 'View post' : 'View thread', style: t.labelMedium?.copyWith(color: context.cs.primary)),
                const SizedBox(width: 2),
                Icon(LucideIcons.chevronRight, size: 16, color: context.cs.primary),
              ],
            ],
          ),
        ],
      ),
    );
  }
}
