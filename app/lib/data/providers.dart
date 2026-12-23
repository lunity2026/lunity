import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/settings/app_settings.dart';
import 'models.dart';
import 'repositories.dart';

final supabaseProvider = Provider<SupabaseClient>((_) => Supabase.instance.client);

final authStateProvider = StreamProvider<AuthState>(
  (ref) => ref.watch(supabaseProvider).auth.onAuthStateChange,
);

/// Current user id ('' when signed out). Rebuilds dependents on sign in/out.
final currentUserIdProvider = Provider<String>((ref) {
  ref.watch(authStateProvider);
  return ref.watch(supabaseProvider).auth.currentUser?.id ?? '';
});

// ---- Repositories ----
final authRepositoryProvider = Provider((ref) => AuthRepository(ref.watch(supabaseProvider)));
final profileRepositoryProvider =
    Provider((ref) => ProfileRepository(ref.watch(supabaseProvider), ref.watch(localCacheProvider)));
final postsRepositoryProvider =
    Provider((ref) => PostsRepository(ref.watch(supabaseProvider), ref.watch(localCacheProvider)));
final campusRepositoryProvider =
    Provider((ref) => CampusRepository(ref.watch(supabaseProvider), ref.watch(localCacheProvider)));
final classroomRepositoryProvider =
    Provider((ref) => ClassroomRepository(ref.watch(supabaseProvider), ref.watch(localCacheProvider)));
final communityRepositoryProvider =
    Provider((ref) => CommunityRepository(ref.watch(supabaseProvider), ref.watch(localCacheProvider)));
final clubRepositoryProvider =
    Provider((ref) => ClubRepository(ref.watch(supabaseProvider), ref.watch(localCacheProvider)));
final chatRepositoryProvider =
    Provider((ref) => ChatRepository(ref.watch(supabaseProvider), ref.watch(localCacheProvider)));
final notificationRepositoryProvider =
    Provider((ref) => NotificationRepository(ref.watch(supabaseProvider), ref.watch(localCacheProvider)));
final adminRepositoryProvider =
    Provider((ref) => AdminRepository(ref.watch(supabaseProvider), ref.watch(localCacheProvider)));
final searchRepositoryProvider =
    Provider((ref) => SearchRepository(ref.watch(supabaseProvider), ref.watch(localCacheProvider)));
final demoRepositoryProvider = Provider((ref) => DemoRepository(ref.watch(supabaseProvider)));

// ---- Me ----
final currentProfileProvider = FutureProvider<Profile?>((ref) {
  ref.watch(currentUserIdProvider);
  return ref.watch(profileRepositoryProvider).current();
});

/// Teacher/staff role waiting for admin approval ('teacher' / 'staff'), or null.
final myPendingRoleProvider =
    FutureProvider.autoDispose<String?>((ref) => ref.watch(profileRepositoryProvider).myPendingRole());

/// Runs once after sign-in: gives a new account its demo chats and memberships.
final demoSeedProvider = FutureProvider<void>((ref) async {
  final uid = ref.watch(currentUserIdProvider);
  if (uid.isEmpty) return;
  await ref.watch(demoRepositoryProvider).ensure();
});

// ---- Home ----
final campusUpdatesProvider = FutureProvider.family<List<CampusUpdate>, int>(
  (ref, limit) => ref.watch(campusRepositoryProvider).updates(limit: limit),
);
final campusUpdateProvider = FutureProvider.autoDispose.family<CampusUpdate, String>(
  (ref, id) => ref.watch(campusRepositoryProvider).updateById(id),
);
final latestNotificationProvider = FutureProvider<AppNotification?>((ref) async {
  final all = await ref.watch(notificationsProvider.future);
  return all.isEmpty ? null : all.first;
});
final myUpcomingEventsProvider = FutureProvider<List<ClubEvent>>((ref) async {
  final clubs = await ref.watch(myClubsProvider.future);
  if (clubs.isEmpty) return const [];
  return ref.watch(clubRepositoryProvider).events(clubIds: clubs.map((c) => c.id).toList(), limit: 5);
});

// ---- Help feed and posts ----
/// Argument = topic filter ('academic' | 'campus_life') or null for all.
final helpFeedProvider = FutureProvider.family<List<HelpPost>, String?>(
  (ref, topic) => ref.watch(postsRepositoryProvider).feed(topic: topic),
);
final recentPostsProvider = FutureProvider<List<HelpPost>>(
  (ref) => ref.watch(postsRepositoryProvider).feed(limit: 2),
);
final postProvider = FutureProvider.autoDispose.family<HelpPost, String>(
  (ref, id) => ref.watch(postsRepositoryProvider).byId(id),
);
final repliesProvider = FutureProvider.autoDispose.family<List<Reply>, String>(
  (ref, id) => ref.watch(postsRepositoryProvider).replies(id),
);
/// Posts inside a community or club. Arg = (spaceType, spaceId).
final spacePostsProvider = FutureProvider.autoDispose.family<List<HelpPost>, (String, String)>(
  (ref, a) => ref.watch(postsRepositoryProvider).feed(spaceType: a.$1, spaceId: a.$2),
);
final userPostsProvider = FutureProvider.autoDispose.family<List<HelpPost>, String>(
  (ref, id) => ref.watch(postsRepositoryProvider).byAuthor(id),
);

// ---- Classrooms ----
final myClassroomsProvider =
    FutureProvider<List<Classroom>>((ref) => ref.watch(classroomRepositoryProvider).list(mine: true));
final classroomProvider = FutureProvider.autoDispose.family<Classroom, String>(
  (ref, id) => ref.watch(classroomRepositoryProvider).byId(id),
);
final classroomPostsProvider = FutureProvider.autoDispose.family<List<ClassroomPost>, String>(
  (ref, id) => ref.watch(classroomRepositoryProvider).posts(id),
);
final classroomMembersProvider = FutureProvider.autoDispose.family<List<SpaceMember>, String>(
  (ref, id) => ref.watch(classroomRepositoryProvider).members(id),
);
final classroomJoinCodeProvider = FutureProvider.autoDispose.family<String?, String>(
  (ref, id) => ref.watch(classroomRepositoryProvider).joinCode(id),
);

// ---- Communities ----
final communitiesProvider = FutureProvider<List<Community>>((ref) => ref.watch(communityRepositoryProvider).list());
final communityProvider = FutureProvider.autoDispose.family<Community, String>(
  (ref, id) => ref.watch(communityRepositoryProvider).byId(id),
);
final communityMembersProvider = FutureProvider.autoDispose.family<List<SpaceMember>, String>(
  (ref, id) => ref.watch(communityRepositoryProvider).members(id),
);

// ---- Clubs ----
final clubsProvider = FutureProvider<List<Club>>((ref) => ref.watch(clubRepositoryProvider).list());
final clubRequestsProvider =
    FutureProvider.autoDispose<List<Club>>((ref) => ref.watch(clubRepositoryProvider).pendingRequests());
final myClubsProvider = FutureProvider<List<Club>>((ref) async {
  final all = await ref.watch(clubsProvider.future);
  return all.where((c) => c.isMember).toList();
});
final clubProvider = FutureProvider.autoDispose.family<Club, String>(
  (ref, id) => ref.watch(clubRepositoryProvider).byId(id),
);
final clubEventsProvider = FutureProvider.autoDispose.family<List<ClubEvent>, String>(
  (ref, id) => ref.watch(clubRepositoryProvider).events(clubId: id),
);
final clubMembersProvider = FutureProvider.autoDispose.family<List<SpaceMember>, String>(
  (ref, id) => ref.watch(clubRepositoryProvider).members(id),
);
final clubInviteProvider = FutureProvider.autoDispose.family<ClubInvite?, String>(
  (ref, clubId) => ref.watch(clubRepositoryProvider).myInvite(clubId),
);

// ---- People ----
final followingIdsProvider = FutureProvider<Set<String>>((ref) {
  ref.watch(currentUserIdProvider);
  return ref.watch(profileRepositoryProvider).followingIds();
});
/// Arg = role filter: null (everyone), 'teacher', 'staff', 'student'.
final peopleProvider = FutureProvider.family<List<Profile>, String?>(
  (ref, role) => ref.watch(profileRepositoryProvider).people(role: role),
);
final profileProvider = FutureProvider.autoDispose.family<Profile, String>(
  (ref, id) => ref.watch(profileRepositoryProvider).byId(id),
);
final profileStatsProvider = FutureProvider.autoDispose.family<ProfileStats, String>(
  (ref, id) => ref.watch(profileRepositoryProvider).stats(id),
);
final blockedProvider = FutureProvider.autoDispose<List<Profile>>((ref) => ref.watch(profileRepositoryProvider).blocked());

// ---- Messages ----
final conversationsProvider =
    FutureProvider<List<ConversationSummary>>((ref) => ref.watch(chatRepositoryProvider).conversations());
final unreadMessagesProvider = Provider<int>((ref) {
  final list = ref.watch(conversationsProvider).valueOrNull ?? const [];
  return list.where((c) => !c.isRequest).fold<int>(0, (a, c) => a + c.unread);
});
final messagesProvider = StreamProvider.autoDispose.family<List<ChatMessage>, String>(
  (ref, id) => ref.watch(chatRepositoryProvider).messages(id),
);
final otherReadAtProvider = StreamProvider.autoDispose.family<DateTime?, String>(
  (ref, id) => ref.watch(chatRepositoryProvider).otherReadAt(id),
);

// ---- Notifications ----
final notificationsProvider =
    FutureProvider<List<AppNotification>>((ref) => ref.watch(notificationRepositoryProvider).list());
final unreadNotificationsProvider = Provider<int>((ref) {
  final list = ref.watch(notificationsProvider).valueOrNull ?? const [];
  return list.where((n) => !n.isRead).length;
});

// ---- Search ----
final searchProvider = FutureProvider.autoDispose.family<SearchResults, String>(
  (ref, q) => ref.watch(searchRepositoryProvider).search(q),
);

// ---- Admin ----
final adminStatsProvider = FutureProvider.autoDispose<AdminStats>((ref) => ref.watch(adminRepositoryProvider).stats());
final roleRequestsProvider =
    FutureProvider.autoDispose<List<RoleRequest>>((ref) => ref.watch(adminRepositoryProvider).roleRequests());
final reportsProvider = FutureProvider.autoDispose<List<Report>>((ref) => ref.watch(adminRepositoryProvider).reports());
final auditProvider = FutureProvider.autoDispose<List<AuditEntry>>((ref) => ref.watch(adminRepositoryProvider).audit());

// ---- Sign-up wizard state (steps 1 -> 3) ----
class SignupDraft {
  const SignupDraft({
    this.fullName = '',
    this.universityId = '',
    this.email = '',
    this.password = '',
    this.role = 'student',
  });
  final String fullName, universityId, email, password, role;

  SignupDraft copyWith({String? fullName, String? universityId, String? email, String? password, String? role}) =>
      SignupDraft(
        fullName: fullName ?? this.fullName,
        universityId: universityId ?? this.universityId,
        email: email ?? this.email,
        password: password ?? this.password,
        role: role ?? this.role,
      );
}

class SignupDraftNotifier extends Notifier<SignupDraft> {
  @override
  SignupDraft build() => const SignupDraft();
  void set(SignupDraft d) => state = d;
  void setRole(String role) => state = state.copyWith(role: role);
  void clear() => state = const SignupDraft();
}

final signupDraftProvider = NotifierProvider<SignupDraftNotifier, SignupDraft>(SignupDraftNotifier.new);

/// Refreshes every list after a change that touches many screens.
void refreshAll(WidgetRef ref) {
  ref.invalidate(currentProfileProvider);
  ref.invalidate(campusUpdatesProvider);
  ref.invalidate(helpFeedProvider);
  ref.invalidate(recentPostsProvider);
  ref.invalidate(myClassroomsProvider);
  ref.invalidate(communitiesProvider);
  ref.invalidate(clubsProvider);
  ref.invalidate(conversationsProvider);
  ref.invalidate(notificationsProvider);
  ref.invalidate(followingIdsProvider);
  ref.invalidate(peopleProvider);
}
