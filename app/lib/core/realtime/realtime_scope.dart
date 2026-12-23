import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../data/models.dart';
import '../../data/providers.dart';
import '../utils/notification_routes.dart';
import '../settings/app_settings.dart';
import '../theme/app_theme.dart';

/// User ids that are online right now (Supabase Realtime presence).
final onlineUsersProvider = StateProvider<Set<String>>((_) => const {});

/// Conversation the user is looking at, so we don't alert for it.
final openConversationProvider = StateProvider<String?>((_) => null);

/// Wraps the signed-in part of the app:
/// - presence: who is online (green dots),
/// - live notifications: new rows in `notifications` refresh badges and show an in-app alert.
class RealtimeScope extends ConsumerStatefulWidget {
  const RealtimeScope({super.key, required this.child});
  final Widget child;

  @override
  ConsumerState<RealtimeScope> createState() => _RealtimeScopeState();
}

class _RealtimeScopeState extends ConsumerState<RealtimeScope> {
  RealtimeChannel? _presence;
  RealtimeChannel? _inbox;

  SupabaseClient get _c => Supabase.instance.client;

  @override
  void initState() {
    super.initState();
    // Give new accounts their demo data, then connect.
    ref.read(demoSeedProvider.future).then((_) {
      if (!mounted) return;
      refreshAll(ref);
    });
    _connect();
  }

  void _connect() {
    final uid = _c.auth.currentUser?.id;
    if (uid == null) return;

    _presence = _c.channel('lunity-online', opts: RealtimeChannelConfig(key: uid));
    _presence!
        .onPresenceSync((_) {
          final ids = <String>{};
          for (final s in _presence!.presenceState()) {
            ids.add(s.key);
          }
          if (mounted) ref.read(onlineUsersProvider.notifier).state = ids;
        })
        .subscribe((status, _) async {
          if (status == RealtimeSubscribeStatus.subscribed) {
            await _presence!.track({'user_id': uid, 'at': DateTime.now().toIso8601String()});
          }
        });

    _inbox = _c.channel('inbox:$uid');
    _inbox!
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'notifications',
          filter: PostgresChangeFilter(type: PostgresChangeFilterType.eq, column: 'user_id', value: uid),
          callback: _onNotification,
        )
        // Read / unread changes (e.g. from another device) keep the badge in sync.
        .onPostgresChanges(
          event: PostgresChangeEvent.update,
          schema: 'public',
          table: 'notifications',
          filter: PostgresChangeFilter(type: PostgresChangeFilterType.eq, column: 'user_id', value: uid),
          callback: (_) {
            if (mounted) ref.invalidate(notificationsProvider);
          },
        )
        .subscribe();
  }

  void _onNotification(PostgresChangePayload payload) {
    if (!mounted) return;
    ref.invalidate(notificationsProvider);
    final row = payload.newRecord;
    final type = row['type'] as String? ?? '';
    final data = (row['data'] as Map?)?.cast<String, dynamic>() ?? const {};
    if (type == 'message' || type == 'message_request') ref.invalidate(conversationsProvider);
    // Keep the screens behind the notification fresh too.
    if (data['club_id'] != null) {
      ref.invalidate(clubsProvider);
      ref.invalidate(clubProvider(data['club_id'].toString()));
      ref.invalidate(clubMembersProvider(data['club_id'].toString()));
      ref.invalidate(clubInviteProvider(data['club_id'].toString()));
    }
    if (data['community_id'] != null) {
      ref.invalidate(communitiesProvider);
      ref.invalidate(communityMembersProvider(data['community_id'].toString()));
    }
    if (type == 'follow') ref.invalidate(followingIdsProvider);

    String? target;
    try {
      target = notificationRoute(AppNotification.fromMap(row.cast<String, dynamic>()));
    } catch (_) {
      target = null;
    }

    // In-app alert, unless the user is already looking at that chat or turned alerts off.
    if (!ref.read(boolPrefProvider(prefInAppAlerts))) return;
    if (type == 'message' && data['conversation_id'] == ref.read(openConversationProvider)) return;

    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;
    final router = GoRouter.of(context);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        duration: const Duration(seconds: 4),
        content: Row(children: [
          Icon(notificationIcon(type), size: 18, color: context.cs.onInverseSurface),
          const SizedBox(width: 10),
          Expanded(
            child: Text('${row['title'] ?? ''}${(row['body'] ?? '') == '' ? '' : '\n${row['body']}'}',
                maxLines: 2, overflow: TextOverflow.ellipsis),
          ),
        ]),
        action: SnackBarAction(
          label: 'Open',
          onPressed: () => router.push(target ?? '/notifications'),
        ),
      ));
  }

  @override
  void dispose() {
    if (_presence != null) _c.removeChannel(_presence!);
    if (_inbox != null) _c.removeChannel(_inbox!);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
