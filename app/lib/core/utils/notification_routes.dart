import 'package:flutter/widgets.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../data/models.dart';

/// Where a notification takes you when tapped (null = show it in a sheet).
String? notificationRoute(AppNotification n) {
  final d = n.data;
  String? s(String k) => d[k]?.toString();

  if (s('conversation_id') != null) {
    return (d['request'] == true || n.type == 'message_request') ? '/requests' : '/chat/${s('conversation_id')}';
  }
  if (s('post_id') != null) {
    return d['space_post'] == true ? '/space-post/${s('post_id')}' : '/post/${s('post_id')}';
  }
  if (s('classroom_id') != null) return '/classroom/${s('classroom_id')}';
  if (s('club_request') != null) return '/admin';
  if (s('club_id') != null) {
    return d['tab'] == 'members' ? '/club/${s('club_id')}?tab=members' : '/club/${s('club_id')}';
  }
  if (s('community_id') != null) {
    return d['tab'] == 'members' ? '/group/${s('community_id')}?tab=members' : '/group/${s('community_id')}';
  }
  if (s('update_id') != null) return '/update/${s('update_id')}';
  if (n.type == 'follow') {
    final who = s('follower_id') ?? n.actorId;
    if (who != null) return '/profile/$who';
  }
  return null;
}

/// Small badge icon shown on the sender's photo.
IconData notificationIcon(String type) {
  switch (type) {
    case 'follow':
      return LucideIcons.userPlus;
    case 'message':
    case 'message_request':
      return LucideIcons.messageCircle;
    case 'reply':
    case 'comment':
      return LucideIcons.messageSquare;
    case 'like':
      return LucideIcons.heart;
    case 'announcement':
      return LucideIcons.megaphone;
    case 'discussion':
      return LucideIcons.messagesSquare;
    case 'event':
      return LucideIcons.calendarCheck;
    case 'role':
      return LucideIcons.shieldCheck;
    case 'club':
    case 'club_request':
    case 'club_join_request':
    case 'club_join_approved':
    case 'club_join_declined':
    case 'club_invite':
    case 'club_invite_accepted':
    case 'club_invite_declined':
      return LucideIcons.sparkles;
    case 'community_join_request':
    case 'community_join_approved':
    case 'community_join_declined':
      return LucideIcons.users;
    case 'warning':
      return LucideIcons.alertTriangle;
    case 'report_update':
      return LucideIcons.flag;
    default:
      return LucideIcons.bell;
  }
}
