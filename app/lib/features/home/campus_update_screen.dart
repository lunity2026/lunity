import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/attachments.dart';
import '../../core/widgets/widgets.dart';
import '../../data/models.dart';
import '../../data/providers.dart';

/// Full view of one campus update (opened from the Campus updates row on Home).
class CampusUpdateScreen extends ConsumerWidget {
  const CampusUpdateScreen({super.key, required this.updateId});
  final String updateId;

  Future<void> _delete(BuildContext context, WidgetRef ref, CampusUpdate u) async {
    final ok = await confirmDialog(context,
        title: 'Delete this update?',
        message: 'It will be removed from everyone\'s Home page.',
        confirmLabel: 'Delete',
        destructive: true);
    if (!ok) return;
    try {
      await ref.read(campusRepositoryProvider).deleteUpdate(u.id);
      ref.invalidate(campusUpdatesProvider);
      if (context.mounted) {
        showSuccess(context, 'Update deleted');
        context.pop();
      }
    } catch (e) {
      if (context.mounted) showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final value = ref.watch(campusUpdateProvider(updateId));
    final me = ref.watch(currentProfileProvider).valueOrNull;
    final u = value.valueOrNull;
    final canDelete = u != null && me != null && (me.isAdmin || u.createdById == me.id);

    return Scaffold(
      appBar: BrandAppBar(
        title: const Text('Campus update'),
        actions: [
          if (canDelete)
            PopupMenuButton<String>(
              onSelected: (_) => _delete(context, ref, u!),
              itemBuilder: (_) => const [PopupMenuItem(value: 'delete', child: Text('Delete update'))],
            ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () => ref.refresh(campusUpdateProvider(updateId).future),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(AppTheme.pagePadding, 12, AppTheme.pagePadding, 32),
          children: [
            AsyncSection<CampusUpdate>(
              value: value,
              skeletons: 2,
              onRetry: () => ref.invalidate(campusUpdateProvider(updateId)),
              builder: (u) {
                final t = context.tt;
                return Container(
                  padding: const EdgeInsets.all(18),
                  decoration: headerCardDecoration(context),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      const IconTile(LucideIcons.megaphone, size: 40),
                      const SizedBox(width: 10),
                      StatusChip(u.category),
                      const Spacer(),
                      Text(timeAgo(u.createdAt), style: t.labelSmall),
                    ]),
                    const SizedBox(height: 14),
                    Text(u.title, style: t.headlineSmall),
                    const SizedBox(height: 12),
                    Row(children: [
                      InitialsAvatar(name: u.authorName ?? 'LUnity', size: 34),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(u.authorName ?? 'Campus office', style: t.titleSmall),
                          Text(
                            [
                              if (u.authorRole != null) roleLabel(u.authorRole!),
                              DateFormat('d MMM yyyy, h:mm a').format(u.createdAt.toLocal()),
                            ].join(' · '),
                            style: t.bodySmall,
                          ),
                        ]),
                      ),
                    ]),
                    if (u.body.isNotEmpty) ...[
                      const SizedBox(height: 16),
                      const Divider(),
                      const SizedBox(height: 16),
                      LinkText(u.body, style: t.bodyLarge),
                    ],
                    if (u.attachment != null) ...[
                      const SizedBox(height: 16),
                      AttachmentView(u.attachment!),
                    ],
                  ]),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
