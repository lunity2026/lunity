import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/widgets.dart';
import '../../data/models.dart';
import '../../data/providers.dart';

class BlockedScreen extends ConsumerWidget {
  const BlockedScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: BrandAppBar(title: const Text('Blocked accounts')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(AppTheme.pagePadding, 16, AppTheme.pagePadding, 32),
        children: [
          Text('Blocked people cannot message you or send requests.', style: context.tt.bodySmall),
          const SizedBox(height: 16),
          AsyncSection<List<Profile>>(
            value: ref.watch(blockedProvider),
            onRetry: () => ref.invalidate(blockedProvider),
            builder: (list) => list.isEmpty
                ? const MessageBlock('You have not blocked anyone.', icon: LucideIcons.shieldCheck)
                : CardList(gap: 8, children: [
                    for (final p in list)
                      AppCard(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                        child: ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: InitialsAvatar(name: p.fullName, imageUrl: p.avatarUrl),
                          title: Text(p.fullName),
                          subtitle: Text(p.meta),
                          trailing: OutlinedButton(
                            onPressed: () async {
                              try {
                                await ref.read(profileRepositoryProvider).unblock(p.id);
                                ref.invalidate(blockedProvider);
                                if (context.mounted) showSuccess(context, '${p.firstName} is unblocked');
                              } catch (e) {
                                if (context.mounted) showError(context, e);
                              }
                            },
                            style: OutlinedButton.styleFrom(minimumSize: const Size(0, 40)),
                            child: const Text('Unblock'),
                          ),
                        ),
                      ),
                  ]),
          ),
        ],
      ),
    );
  }
}
