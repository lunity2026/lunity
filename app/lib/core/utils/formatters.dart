import 'package:intl/intl.dart';

String timeAgo(DateTime t) {
  final d = DateTime.now().difference(t);
  if (d.inMinutes < 1) return 'just now';
  if (d.inMinutes < 60) return '${d.inMinutes} min ago';
  if (d.inHours < 24) return '${d.inHours} hour${d.inHours == 1 ? '' : 's'} ago';
  if (d.inDays < 7) return '${d.inDays} day${d.inDays == 1 ? '' : 's'} ago';
  return DateFormat('d MMM').format(t.toLocal());
}

String eventLabel(DateTime t) => DateFormat("EEE, d MMM 'at' h a").format(t.toLocal());

String greeting() {
  final h = DateTime.now().hour;
  if (h < 12) return 'Good morning';
  if (h < 17) return 'Good afternoon';
  return 'Good evening';
}

String initials(String name) {
  final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
  if (parts.isEmpty) return '?';
  if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
  return (parts.first.substring(0, 1) + parts[1].substring(0, 1)).toUpperCase();
}

String roleLabel(String role) =>
    role.isEmpty ? role : role[0].toUpperCase() + role.substring(1);

/// "9:32 AM" today, "Yesterday", weekday this week, else "12 Oct".
String chatTime(DateTime t) {
  final l = t.toLocal();
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final day = DateTime(l.year, l.month, l.day);
  final diff = today.difference(day).inDays;
  if (diff == 0) return DateFormat('h:mm a').format(l);
  if (diff == 1) return 'Yesterday';
  if (diff < 7) return DateFormat('EEE').format(l);
  return DateFormat('d MMM').format(l);
}

String clockTime(DateTime t) => DateFormat('h:mm a').format(t.toLocal());

/// "TODAY · 5 OCTOBER" style day separators in chat.
String dayHeader(DateTime t) {
  final l = t.toLocal();
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final day = DateTime(l.year, l.month, l.day);
  final diff = today.difference(day).inDays;
  final date = DateFormat('d MMMM').format(l).toUpperCase();
  if (diff == 0) return 'TODAY · $date';
  if (diff == 1) return 'YESTERDAY · $date';
  return DateFormat('EEEE').format(l).toUpperCase() + ' · $date';
}

String eventRange(DateTime start, DateTime? end) {
  final s = start.toLocal();
  final day = DateFormat('EEE, d MMM').format(s);
  final from = DateFormat('h:mm').format(s);
  if (end == null) return '$day · ${DateFormat('h:mm a').format(s)}';
  return '$day · $from–${DateFormat('h:mm a').format(end.toLocal())}';
}

String plural(int n, String word) => '$n $word${n == 1 ? '' : 's'}';
