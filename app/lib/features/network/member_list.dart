import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../core/realtime/realtime_scope.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/widgets.dart';
import '../../data/models.dart';

/// Members of a classroom, community or club, with role chips and online dots.
/// [onApprove] / [onDecline] show Approve / Decline on pending members (for moderators).
class MemberList extends ConsumerWidget {
  const MemberList({super.key, required this.value, this.onApprove, this.onDecline, this.shrinkWrap = false});
  final AsyncValue<List<SpaceMember>> value;
  final Future<void> Function(SpaceMember m)? onApprove;
  final Future<void> Function(SpaceMember m)? onDecline;
  final bool shrinkWrap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final online = ref.watch(onlineUsersProvider);
    final content = AsyncSection<List<SpaceMember>>(
      value: value,
      skeletons: 4,
      builder: (list) {
        if (list.isEmpty) return const MessageBlock('No members yet.', icon: LucideIcons.users);
        final pending = list.where((m) => m.status == 'pending').toList();
        final active = list.where((m) => m.status != 'pending').toList();
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (pending.isNotEmpty && onApprove != null) ...[
            Text('Requests · ${pending.length}', style: context.tt.titleMedium),
            const SizedBox(height: 8),
            for (final m in pending) _tile(context, m, online.contains(m.profile.id), approve: true),
            const SizedBox(height: 16),
          ],
          Text('Members · ${active.length}', style: context.tt.titleMedium),
          const SizedBox(height: 8),
          for (final m in active) _tile(context, m, online.contains(m.profile.id)),
        ]);
      },
    );
    if (shrinkWrap) return content;
    return ListView(padding: const EdgeInsets.fromLTRB(AppTheme.pagePadding, 16, AppTheme.pagePadding, 96), children: [content]);
  }

  Widget _tile(BuildContext context, SpaceMember m, bool isOnline, {bool approve = false}) {
    final special = m.role != 'member' && m.role != 'student';
    return ListTile(
      contentPadding: EdgeInsets.zero,
      onTap: () => context.push('/profile/${m.profile.id}'),
      leading: InitialsAvatar(name: m.profile.fullName, imageUrl: m.profile.avatarUrl, online: isOnline),
      title: Text(m.profile.fullName, style: context.tt.titleMedium),
      subtitle: Text(m.profile.designation ?? m.profile.meta, maxLines: 1, overflow: TextOverflow.ellipsis),
      trailing: approve
          ? Row(mainAxisSize: MainAxisSize.min, children: [
              if (onDecline != null)
                IconButton(
                  tooltip: 'Decline',
                  onPressed: () => onDecline!(m),
                  icon: Icon(LucideIcons.x, size: 20, color: context.muted),
                ),
              FilledButton(onPressed: () => onApprove!(m), child: const Text('Approve')),
            ])
          : (special ? StatusChip(m.role[0].toUpperCase() + m.role.substring(1)) : null),
    );
  }
}
