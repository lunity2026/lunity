import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/realtime/realtime_scope.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/widgets.dart';
import '../../data/models.dart';
import '../../data/providers.dart';

/// Opens (or creates) the chat with [userId]. People you don't follow
/// receive it as a message request.
Future<void> openChatWith(BuildContext context, WidgetRef ref, String userId) async {
  try {
    final id = await ref.read(chatRepositoryProvider).startDirect(userId);
    ref.invalidate(conversationsProvider);
    if (context.mounted) context.push('/chat/$id');
  } catch (e) {
    if (context.mounted) showError(context, e);
  }
}

/// Person card with Follow and Message buttons (Card / Person resource).
class PersonCard extends ConsumerStatefulWidget {
  const PersonCard({super.key, required this.person, this.subtitle, this.showActions = true});
  final Profile person;
  final String? subtitle;
  final bool showActions;

  @override
  ConsumerState<PersonCard> createState() => _PersonCardState();
}

class _PersonCardState extends ConsumerState<PersonCard> {
  bool? _following; // local optimistic state
  bool _busy = false;

  Future<void> _toggleFollow(bool now) async {
    setState(() {
      _following = !now;
      _busy = true;
    });
    try {
      final repo = ref.read(profileRepositoryProvider);
      if (now) {
        await repo.unfollow(widget.person.id);
      } else {
        await repo.follow(widget.person.id);
      }
      ref.invalidate(followingIdsProvider);
    } catch (e) {
      if (mounted) {
        setState(() => _following = now);
        showError(context, e);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.person;
    final ids = ref.watch(followingIdsProvider).valueOrNull ?? const <String>{};
    final following = _following ?? ids.contains(p.id);
    final online = ref.watch(onlineUsersProvider).contains(p.id);

    return AppCard(
      onTap: () => context.push('/profile/${p.id}'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          InitialsAvatar(name: p.fullName, imageUrl: p.avatarUrl, size: 54, online: online),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(p.fullName, style: context.tt.titleMedium),
              Text(widget.subtitle ?? (p.designation ?? p.meta),
                  style: context.tt.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis),
            ]),
          ),
        ]),
        if (widget.showActions) ...[
          const SizedBox(height: 12),
          Row(children: [
            Expanded(
              child: OutlinedButton(
                onPressed: () => openChatWith(context, ref, p.id),
                style: OutlinedButton.styleFrom(minimumSize: const Size(0, 42)),
                child: const Text('Message'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: following
                  ? OutlinedButton(
                      onPressed: _busy ? null : () => _toggleFollow(true),
                      style: OutlinedButton.styleFrom(minimumSize: const Size(0, 42)),
                      child: const Text('Following'),
                    )
                  : FilledButton(
                      onPressed: _busy ? null : () => _toggleFollow(false),
                      style: FilledButton.styleFrom(minimumSize: const Size(0, 42)),
                      child: const Text('Follow'),
                    ),
            ),
          ]),
        ],
      ]),
    );
  }
}
