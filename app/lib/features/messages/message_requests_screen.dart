import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/widgets.dart';
import '../../data/models.dart';
import '../../data/providers.dart';

class MessageRequestsScreen extends ConsumerWidget {
  const MessageRequestsScreen({super.key});

  Future<void> _act(BuildContext context, WidgetRef ref, ConversationSummary c, String action) async {
    final chat = ref.read(chatRepositoryProvider);
    try {
      switch (action) {
        case 'accept':
          await chat.setStatus(c.id, 'accepted');
          ref.invalidate(conversationsProvider);
          if (context.mounted) context.push('/chat/${c.id}');
        case 'decline':
          await chat.setStatus(c.id, 'declined');
          ref.invalidate(conversationsProvider);
          if (context.mounted) showSuccess(context, 'Request declined');
        case 'block':
          final ok = await confirmDialog(context,
              title: 'Block ${c.title}?',
              message: "They won't be able to message you or send new requests. You can unblock them in Settings.",
              confirmLabel: 'Block',
              destructive: true);
          if (!ok || c.otherId == null) return;
          await ref.read(profileRepositoryProvider).block(c.otherId!);
          await chat.setStatus(c.id, 'declined');
          ref.invalidate(conversationsProvider);
      }
    } catch (e) {
      if (context.mounted) showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final value = ref.watch(conversationsProvider);
    return Scaffold(
      appBar: BrandAppBar(title: const Text('Message requests')),
      body: RefreshIndicator(
        onRefresh: () => ref.refresh(conversationsProvider.future),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(AppTheme.pagePadding, 16, AppTheme.pagePadding, 32),
          children: [
            AsyncSection<List<ConversationSummary>>(
              value: value,
              skeletons: 2,
              onRetry: () => ref.invalidate(conversationsProvider),
              builder: (all) {
                final list = all.where((c) => c.isRequest).toList();
                if (list.isEmpty) return const MessageBlock('No message requests.', icon: LucideIcons.inbox);
                return CardList(children: [
                  for (final c in list)
                    AppCard(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Row(children: [
                          InitialsAvatar(name: c.title, imageUrl: c.otherAvatar, size: 44),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(c.title, style: context.tt.titleMedium),
                              Text('${c.otherMeta} · ${chatTime(c.lastAt)}', style: context.tt.bodySmall),
                            ]),
                          ),
                        ]),
                        const SizedBox(height: 10),
                        Text(c.lastBody, style: context.tt.bodyMedium),
                        const SizedBox(height: 12),
                        Row(children: [
                          Expanded(child: FilledButton(onPressed: () => _act(context, ref, c, 'accept'), child: const Text('Accept'))),
                          const SizedBox(width: 10),
                          Expanded(child: OutlinedButton(onPressed: () => _act(context, ref, c, 'decline'), child: const Text('Decline'))),
                        ]),
                        Row(children: [
                          if (c.otherId != null)
                            TextButton(onPressed: () => context.push('/profile/${c.otherId}'), child: const Text('View profile')),
                          TextButton(
                            onPressed: () => _act(context, ref, c, 'block'),
                            style: TextButton.styleFrom(foregroundColor: context.cs.error),
                            child: const Text('Block or report'),
                          ),
                        ]),
                      ]),
                    ),
                ]);
              },
            ),
            const SizedBox(height: 8),
            Text('Declining removes a request from your inbox. Blocking prevents new requests and messages from that person.',
                style: context.tt.bodySmall, textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }
}
