import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/settings/app_settings.dart';
import 'models.dart';

/// Shared helpers for every repository.
abstract class _Repo {
  _Repo(this.c, this.cache);
  final SupabaseClient c;
  final LocalCache cache;

  String get uid => c.auth.currentUser?.id ?? '';

  /// Network first, saved copy when offline. Keys are per user.
  Future<List<Map<String, dynamic>>> cached(String key, Future<List<Map<String, dynamic>>> Function() fetch) =>
      cache.rows('${uid}_$key', fetch);

  /// Uploads a community or club photo to space-photos/<kind>/<id>/ and saves its link.
  Future<String> uploadSpacePhoto(String kind, String id, Uint8List bytes, String extension) async {
    final e = extension.toLowerCase();
    final ext = e == 'png' ? 'png' : (e == 'webp' ? 'webp' : 'jpg');
    final type = ext == 'png' ? 'image/png' : (ext == 'webp' ? 'image/webp' : 'image/jpeg');
    final path = '$kind/$id/photo_${DateTime.now().millisecondsSinceEpoch}.$ext';
    await c.storage.from('space-photos').uploadBinary(path, bytes, fileOptions: FileOptions(upsert: true, contentType: type));
    final url = c.storage.from('space-photos').getPublicUrl(path);
    await c.rpc('set_space_photo', params: {'p_kind': kind, 'p_id': id, 'p_url': url});
    return url;
  }

  /// Removes a community or club photo (falls back to the icon).
  Future<void> clearSpacePhoto(String kind, String id) =>
      c.rpc('set_space_photo', params: {'p_kind': kind, 'p_id': id, 'p_url': null});
}

// =====================================================================
// Auth
// =====================================================================
const emailAlreadyRegistered = 'This email is already registered. Please sign in instead.';

class AuthRepository {
  AuthRepository(this._c);
  final SupabaseClient _c;

  /// [identifier] may be a university ID or an email address.
  Future<void> signIn({required String identifier, required String password}) async {
    var email = identifier.trim();
    if (!email.contains('@')) {
      final res = await _c.rpc('email_for_university_id', params: {'uid': email});
      if (res == null) throw const AuthException('Invalid university ID or password.');
      email = res as String;
    }
    await _c.auth.signInWithPassword(email: email, password: password);
  }

  /// Before sign-up: 'email' when the email already has a verified account,
  /// 'university_id' when the ID is used by someone else, null when both are free.
  Future<String?> signupConflict({required String email, required String universityId}) async {
    final res = await _c.rpc('signup_conflict', params: {'p_email': email.trim(), 'p_uid': universityId.trim()});
    return res as String?;
  }

  /// Returns true when the user must enter the emailed 6-digit code.
  Future<bool> signUp({
    required String fullName,
    required String universityId,
    required String email,
    required String password,
    required String requestedRole,
  }) async {
    final res = await _c.auth.signUp(
      email: email.trim(),
      password: password,
      data: {
        'full_name': fullName.trim(),
        'university_id': universityId.trim(),
        'requested_role': requestedRole,
      },
    );
    // Supabase answers a sign-up for an existing verified email with a stand-in user
    // that has no identities (and sends no code), so treat that as "already registered".
    if (res.user != null && (res.user!.identities?.isEmpty ?? false)) {
      throw const AuthException(emailAlreadyRegistered);
    }
    return res.session == null;
  }

  Future<void> verifyCode({required String email, required String code}) async {
    await _c.auth.verifyOTP(type: OtpType.signup, email: email.trim(), token: code.trim());
  }

  Future<void> resendCode(String email) async {
    await _c.auth.resend(type: OtpType.signup, email: email.trim());
  }

  Future<void> sendPasswordReset(String email) => _c.auth.resetPasswordForEmail(email.trim());

  Future<void> signOut() => _c.auth.signOut();
}

// =====================================================================
// Profiles, network, blocking, reports
// =====================================================================
class ProfileRepository extends _Repo {
  ProfileRepository(super.c, super.cache);

  Future<Profile?> current() async {
    if (uid.isEmpty) return null;
    final rows = await cached('me', () async => await c.from('profiles').select().eq('id', uid).limit(1));
    return rows.isEmpty ? null : Profile.fromMap(rows.first);
  }

  Future<Profile> byId(String id) async {
    final row = await c.from('profiles').select().eq('id', id).single();
    return Profile.fromMap(row);
  }

  Future<ProfileStats> stats(String id) async {
    final results = await Future.wait<List<Map<String, dynamic>>>([
      c.from('follows').select('follower_id').eq('followee_id', id),
      c.from('follows').select('followee_id').eq('follower_id', id),
      c.from('posts').select('id').eq('author_id', id),
    ]);
    final followers = results[0];
    return ProfileStats(
      followers: followers.length,
      following: results[1].length,
      posts: results[2].length,
      iFollow: followers.any((r) => r['follower_id'] == uid),
    );
  }

  Future<void> update({required String fullName, required String bio, required List<String> interests}) async {
    await c.from('profiles').update({
      'full_name': fullName.trim(),
      'bio': bio.trim(),
      'interests': interests,
    }).eq('id', uid);
  }

  /// 'teacher' or 'staff' while an admin has not yet approved the role, otherwise null.
  Future<String?> myPendingRole() async {
    if (uid.isEmpty) return null;
    final rows = await c
        .from('role_requests')
        .select('requested_role')
        .eq('user_id', uid)
        .eq('status', 'pending')
        .limit(1);
    return rows.isEmpty ? null : rows.first['requested_role'] as String?;
  }

  /// First-time setup after registration. Department and batch can only be set here, once.
  Future<void> completeProfile({
    required String fullName,
    required String department,
    required String batch,
    required String bio,
    required List<String> interests,
  }) =>
      c.rpc('complete_profile', params: {
        'p_full_name': fullName.trim(),
        'p_department': department,
        'p_batch': batch.trim(),
        'p_bio': bio.trim(),
        'p_interests': interests,
      });

  /// Uploads to avatars/<uid>/avatar_<time>.<ext> and saves the public URL.
  Future<String> uploadAvatar(Uint8List bytes, String extension) async {
    final ext = extension.toLowerCase() == 'png' ? 'png' : 'jpg';
    final path = '$uid/avatar_${DateTime.now().millisecondsSinceEpoch}.$ext';
    await c.storage.from('avatars').uploadBinary(
          path,
          bytes,
          fileOptions: FileOptions(upsert: true, contentType: ext == 'png' ? 'image/png' : 'image/jpeg'),
        );
    final url = c.storage.from('avatars').getPublicUrl(path);
    await c.from('profiles').update({'avatar_url': url}).eq('id', uid);
    return url;
  }

  /// Everyone except me, optionally filtered.
  Future<List<Profile>> people({String? role, String? department, String? query, int limit = 60}) async {
    final rows = await cached('people_${role ?? ''}_${department ?? ''}_${query ?? ''}', () async {
      var q = c.from('profiles').select().neq('id', uid);
      if (role != null) q = q.eq('role', role);
      if (department != null) q = q.eq('department', department);
      if (query != null && query.trim().isNotEmpty) {
        final s = query.trim().replaceAll(',', ' ');
        q = q.or('full_name.ilike.%$s%,department.ilike.%$s%,designation.ilike.%$s%');
      }
      return await q.order('full_name').limit(limit);
    });
    return rows.map(Profile.fromMap).toList();
  }

  Future<Set<String>> followingIds() async {
    final rows = await c.from('follows').select('followee_id').eq('follower_id', uid);
    return rows.map((r) => r['followee_id'] as String).toSet();
  }

  Future<List<Profile>> followers(String id) async {
    final rows = await c.from('follows').select('p:profiles!follows_follower_id_fkey(*)').eq('followee_id', id);
    return rows.map((r) => Profile.fromMap((r['p'] as Map).cast<String, dynamic>())).toList();
  }

  Future<List<Profile>> following(String id) async {
    final rows = await c.from('follows').select('p:profiles!follows_followee_id_fkey(*)').eq('follower_id', id);
    return rows.map((r) => Profile.fromMap((r['p'] as Map).cast<String, dynamic>())).toList();
  }

  Future<void> follow(String id) => c.from('follows').upsert({'follower_id': uid, 'followee_id': id});

  Future<void> unfollow(String id) => c.from('follows').delete().match({'follower_id': uid, 'followee_id': id});

  Future<void> block(String id) async {
    await c.from('blocks').upsert({'blocker_id': uid, 'blocked_id': id});
    await c.from('follows').delete().match({'follower_id': uid, 'followee_id': id});
  }

  Future<void> unblock(String id) => c.from('blocks').delete().match({'blocker_id': uid, 'blocked_id': id});

  Future<List<Profile>> blocked() async {
    final rows = await c.from('blocks').select('p:profiles!blocks_blocked_id_fkey(*)').eq('blocker_id', uid);
    return rows.map((r) => Profile.fromMap((r['p'] as Map).cast<String, dynamic>())).toList();
  }

  Future<void> report({required String targetType, required String targetId, required String reason, String? details}) =>
      c.from('reports').insert({
        'reporter_id': uid,
        'target_type': targetType,
        'target_id': targetId,
        'reason': reason,
        'details': details,
      });
}

// =====================================================================
// Posts (help feed + community and club posts) and replies
// =====================================================================
class PostsRepository extends _Repo {
  PostsRepository(super.c, super.cache);

  Future<List<HelpPost>> feed({String? topic, int limit = 40, String spaceType = 'campus', String? spaceId}) async {
    final rows = await cached('feed_${spaceType}_${spaceId ?? ''}_${topic ?? ''}_$limit', () async {
      var q = c.from('posts_feed').select().eq('space_type', spaceType);
      if (spaceId != null) q = q.eq('space_id', spaceId);
      if (topic != null) q = q.eq('topic', topic);
      return await q.order('created_at', ascending: false).limit(limit);
    });
    return rows.map(HelpPost.fromMap).toList();
  }

  Future<List<HelpPost>> byAuthor(String userId) async {
    final rows = await c.from('posts_feed').select().eq('author_id', userId).order('created_at', ascending: false).limit(20);
    return rows.map(HelpPost.fromMap).toList();
  }

  Future<HelpPost> byId(String id) async {
    final row = await c.from('posts_feed').select().eq('id', id).single();
    return HelpPost.fromMap(row);
  }

  Future<List<Reply>> replies(String postId) async {
    final rows = await c
        .from('post_replies')
        .select('*, author:profiles(full_name, role, department)')
        .eq('post_id', postId)
        .order('created_at');
    return rows.map(Reply.fromMap).toList();
  }

  Future<void> reply(String postId, String body, {Attachment? attachment}) =>
      c.from('post_replies').insert({
        'post_id': postId,
        'author_id': uid,
        'body': body.trim(),
        ..._attachmentColumns(attachment),
      });

  /// Uploads a photo or file to the private post-media bucket under <my id>/.
  Future<Attachment> uploadMedia(Uint8List bytes, String fileName, {required String type, String? contentType}) async {
    final safe = fileName.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
    final path = '$uid/${DateTime.now().millisecondsSinceEpoch}_$safe';
    await c.storage.from('post-media').uploadBinary(path, bytes, fileOptions: FileOptions(contentType: contentType));
    return Attachment(path: path, name: fileName, type: type);
  }

  /// Short-lived link to view or download an attachment.
  Future<String> mediaUrl(String path) => c.storage.from('post-media').createSignedUrl(path, 60 * 60);

  Future<void> deleteReply(String id) => c.from('post_replies').delete().eq('id', id);

  Future<void> create({
    required String title,
    required String body,
    required String topic,
    String spaceType = 'campus',
    String? spaceId,
    Attachment? attachment,
  }) =>
      c.from('posts').insert({
        'author_id': uid,
        'title': title.trim(),
        'body': body.trim(),
        'topic': topic,
        'space_type': spaceType,
        'space_id': spaceId,
        ..._attachmentColumns(attachment),
      });

  Future<void> setStatus(String postId, String status) => c.from('posts').update({'status': status}).eq('id', postId);

  Future<void> delete(String postId) => c.from('posts').delete().eq('id', postId);

  Future<void> setHelpful(String postId, bool value) async {
    if (value) {
      await c.from('post_reactions').upsert({'post_id': postId, 'user_id': uid});
    } else {
      await c.from('post_reactions').delete().match({'post_id': postId, 'user_id': uid});
    }
  }
}

// =====================================================================
// Campus updates
// =====================================================================
class CampusRepository extends _Repo {
  CampusRepository(super.c, super.cache);

  static const _updateColumns = '*, author:profiles(full_name, role)';

  Future<List<CampusUpdate>> updates({int limit = 3}) async {
    final rows = await cached('updates_$limit',
        () async => await c.from('campus_updates').select(_updateColumns).order('created_at', ascending: false).limit(limit));
    return rows.map(CampusUpdate.fromMap).toList();
  }

  Future<CampusUpdate> updateById(String id) async {
    final row = await c.from('campus_updates').select(_updateColumns).eq('id', id).single();
    return CampusUpdate.fromMap(row);
  }

  Future<void> publish({required String title, required String body, required String category, Attachment? attachment}) =>
      c.from('campus_updates').insert({
        'title': title.trim(),
        'body': body.trim(),
        'category': category,
        'created_by': uid,
        ..._attachmentColumns(attachment),
      });

  /// Author (teacher) or admin only; the database checks this.
  Future<void> deleteUpdate(String id) => c.from('campus_updates').delete().eq('id', id);
}

// =====================================================================
// Classrooms
// =====================================================================
class ClassroomRepository extends _Repo {
  ClassroomRepository(super.c, super.cache);

  Future<List<Classroom>> list({required bool mine, int limit = 50}) async {
    final rows = await cached('classrooms_$mine',
        () async => await c.from('classrooms_overview').select().eq('is_member', mine).order('course_code').limit(limit));
    return rows.map(Classroom.fromMap).toList();
  }

  Future<Classroom> byId(String id) async {
    final row = await c.from('classrooms_overview').select().eq('id', id).single();
    return Classroom.fromMap(row);
  }

  Future<String?> description(String id) async {
    final row = await c.from('classrooms').select('description').eq('id', id).maybeSingle();
    return row?['description'] as String?;
  }

  /// Only the teacher can read it (RLS); others get null.
  Future<String?> joinCode(String id) async {
    final row = await c.from('classroom_join_codes').select('code').eq('classroom_id', id).maybeSingle();
    return row?['code'] as String?;
  }

  Future<List<ClassroomPost>> posts(String id) async {
    final rows = await cached('cposts_$id', () async => await c
        .from('classroom_posts')
        .select('*, author:profiles(full_name)')
        .eq('classroom_id', id)
        .order('pinned', ascending: false)
        .order('created_at', ascending: false));
    return rows.map(ClassroomPost.fromMap).toList();
  }

  Future<void> addPost(String classroomId,
          {required String kind, required String title, required String body, bool pinned = false, Attachment? attachment}) =>
      c.from('classroom_posts').insert({
        'classroom_id': classroomId,
        'author_id': uid,
        'kind': kind,
        'title': title.trim(),
        'body': body.trim(),
        'pinned': pinned,
        ..._attachmentColumns(attachment),
      });

  Future<void> setPinned(String postId, bool pinned) => c.from('classroom_posts').update({'pinned': pinned}).eq('id', postId);

  Future<void> deletePost(String postId) => c.from('classroom_posts').delete().eq('id', postId);

  Future<List<SpaceMember>> members(String id) async {
    final rows = await c.from('classroom_members').select('role, status, profile:profiles(*)').eq('classroom_id', id);
    return rows.map(SpaceMember.fromMap).toList()
      ..sort((a, b) => a.role == b.role ? a.profile.fullName.compareTo(b.profile.fullName) : (a.role == 'teacher' ? -1 : 1));
  }

  Future<String> join(String code) async => (await c.rpc('join_classroom', params: {'p_code': code.trim()})) as String;

  Future<void> leave(String id) => c.from('classroom_members').delete().match({'classroom_id': id, 'user_id': uid});

  Future<String> create({
    required String courseCode,
    required String title,
    String? section,
    String? department,
    String? description,
  }) async {
    final row = await c
        .from('classrooms')
        .insert({
          'course_code': courseCode.trim(),
          'title': title.trim(),
          'section': section,
          'department': department,
          'description': description,
          'teacher_id': uid,
        })
        .select('id')
        .single();
    return row['id'] as String;
  }
}

// =====================================================================
// Communities
// =====================================================================
class CommunityRepository extends _Repo {
  CommunityRepository(super.c, super.cache);

  Future<Map<String, (String, String)>> _myMemberships() async {
    final rows = await c.from('community_members').select('community_id, status, role').eq('user_id', uid);
    return {for (final r in rows) r['community_id'] as String: (r['status'] as String, r['role'] as String)};
  }

  Future<List<Community>> list() async {
    final rows = await cached('communities',
        () async => await c.from('communities').select('*, active_member_count').order('name'));
    Map<String, (String, String)> mine = {};
    try {
      mine = await _myMemberships();
    } catch (_) {}
    return rows.map((r) {
      final m = Community.fromMap(r);
      final s = mine[m.id];
      return m.withMembership(s?.$1, s?.$2);
    }).toList();
  }

  Future<Community> byId(String id) async {
    final row = await c.from('communities').select('*, active_member_count').eq('id', id).single();
    final mine = await _myMemberships();
    final s = mine[id];
    return Community.fromMap(row).withMembership(s?.$1, s?.$2);
  }

  Future<void> join(Community com) => c.from('community_members').insert({
        'community_id': com.id,
        'user_id': uid,
        'role': 'member',
        'status': com.isPublic ? 'active' : 'pending',
      });

  Future<void> leave(String id) => c.from('community_members').delete().match({'community_id': id, 'user_id': uid});

  Future<List<SpaceMember>> members(String id) async {
    final rows = await c.from('community_members').select('role, status, profile:profiles(*)').eq('community_id', id);
    const order = {'owner': 0, 'moderator': 1, 'member': 2};
    return rows.map(SpaceMember.fromMap).toList()..sort((a, b) => (order[a.role] ?? 3).compareTo(order[b.role] ?? 3));
  }

  Future<void> approve(String communityId, String userId) =>
      c.from('community_members').update({'status': 'active'}).match({'community_id': communityId, 'user_id': userId});

  Future<void> remove(String communityId, String userId) =>
      c.from('community_members').delete().match({'community_id': communityId, 'user_id': userId});

  Future<String> create({required String name, required String description, required bool isPublic}) async {
    final row = await c
        .from('communities')
        .insert({
          'name': name.trim(),
          'description': description.trim(),
          'visibility': isPublic ? 'public' : 'private',
          'owner_id': uid,
        })
        .select('id')
        .single();
    return row['id'] as String;
  }
}

// =====================================================================
// Clubs and events
// =====================================================================
class ClubRepository extends _Repo {
  ClubRepository(super.c, super.cache);

  Future<Map<String, (String, String)>> _myMemberships() async {
    final rows = await c.from('club_members').select('club_id, status, role').eq('user_id', uid);
    return {for (final r in rows) r['club_id'] as String: (r['status'] as String, r['role'] as String)};
  }

  Future<List<Club>> list({bool onlyMine = false}) async {
    final rows = await cached('clubs', () async => await c.from('clubs_overview').select().order('name'));
    Map<String, (String, String)> mine = {};
    try {
      mine = await _myMemberships();
    } catch (_) {}
    final clubs = rows.map((r) {
      final club = Club.fromMap(r);
      final s = mine[club.id];
      return club.withMembership(s?.$1, s?.$2);
    }).toList();
    final visible = clubs.where((c) => !c.isRejected).toList();
    return onlyMine ? visible.where((c) => c.isMember).toList() : visible;
  }

  /// Sends a new club to the admins. It stays hidden from others until approved.
  Future<String> requestClub({required String name, required String category, String description = ''}) async {
    final id = await c.rpc('request_club', params: {
      'p_name': name.trim(),
      'p_category': category,
      'p_description': description.trim(),
    });
    return id as String;
  }

  /// Admin: clubs waiting for approval, oldest first.
  Future<List<Club>> pendingRequests() async {
    final rows = await c.from('clubs_overview').select().eq('status', 'pending').order('created_at');
    return rows.map(Club.fromMap).toList();
  }

  /// Admin: approve (creator becomes president) or decline a club request.
  Future<void> review(String clubId, bool approve) =>
      c.rpc('review_club', params: {'p_club': clubId, 'p_approve': approve});

  Future<Club> byId(String id) async {
    final row = await c.from('clubs_overview').select().eq('id', id).single();
    final s = (await _myMemberships())[id];
    return Club.fromMap(row).withMembership(s?.$1, s?.$2);
  }

  Future<void> requestJoin(String clubId) =>
      c.from('club_members').insert({'club_id': clubId, 'user_id': uid, 'role': 'member', 'status': 'pending'});

  Future<void> leave(String clubId) => c.from('club_members').delete().match({'club_id': clubId, 'user_id': uid});

  Future<List<SpaceMember>> members(String clubId) async {
    final rows = await c.from('club_members').select('role, status, profile:profiles(*)').eq('club_id', clubId);
    const order = {'president': 0, 'officer': 1, 'member': 2};
    return rows.map(SpaceMember.fromMap).toList()..sort((a, b) => (order[a.role] ?? 3).compareTo(order[b.role] ?? 3));
  }

  Future<void> approve(String clubId, String userId) =>
      c.from('club_members').update({'status': 'active'}).match({'club_id': clubId, 'user_id': userId});

  /// Officers: turn down a join request (the person is notified).
  Future<void> decline(String clubId, String userId) =>
      c.from('club_members').delete().match({'club_id': clubId, 'user_id': userId, 'status': 'pending'});

  /// Officers: invite someone to the club (they get a notification).
  Future<void> invite(String clubId, String userId) =>
      c.rpc('invite_to_club', params: {'p_club': clubId, 'p_user': userId});

  /// My invitation to this club that I have not answered yet, if any.
  Future<ClubInvite?> myInvite(String clubId) async {
    final rows = await c.rpc('my_club_invite', params: {'p_club': clubId}) as List;
    return rows.isEmpty ? null : ClubInvite.fromMap((rows.first as Map).cast<String, dynamic>());
  }

  Future<void> respondInvite(String inviteId, bool accept) =>
      c.rpc('respond_club_invite', params: {'p_invite': inviteId, 'p_accept': accept});

  Future<Set<String>> _myRsvps() async {
    final rows = await c.from('event_rsvps').select('event_id').eq('user_id', uid);
    return rows.map((r) => r['event_id'] as String).toSet();
  }

  Future<List<ClubEvent>> events({String? clubId, List<String>? clubIds, int limit = 20}) async {
    final rows = await cached('events_${clubId ?? clubIds?.join('.') ?? 'all'}', () async {
      var q = c.from('club_events').select('*, event_rsvps(count)').gte('starts_at', DateTime.now().toUtc().toIso8601String());
      if (clubId != null) q = q.eq('club_id', clubId);
      if (clubIds != null) q = q.inFilter('club_id', clubIds);
      return await q.order('starts_at').limit(limit);
    });
    Set<String> going = {};
    try {
      going = await _myRsvps();
    } catch (_) {}
    return rows.map((r) => ClubEvent.fromMap(r, going: going.contains(r['id']))).toList();
  }

  Future<void> rsvp(String eventId, bool going) async {
    if (going) {
      await c.from('event_rsvps').upsert({'event_id': eventId, 'user_id': uid});
    } else {
      await c.from('event_rsvps').delete().match({'event_id': eventId, 'user_id': uid});
    }
  }

  Future<void> createEvent(String clubId, {required String title, required String description, required String location, required DateTime startsAt}) =>
      c.from('club_events').insert({
        'club_id': clubId,
        'title': title.trim(),
        'description': description.trim(),
        'location': location.trim(),
        'starts_at': startsAt.toUtc().toIso8601String(),
        'ends_at': startsAt.add(const Duration(minutes: 90)).toUtc().toIso8601String(),
        'created_by': uid,
      });
}

// =====================================================================
// Messaging (live chat)
// =====================================================================
class ChatRepository extends _Repo {
  ChatRepository(super.c, super.cache);

  Future<List<ConversationSummary>> conversations() async {
    final rows = await cached('conversations', () async {
      final res = await c.rpc('my_conversations');
      return (res as List).cast<Map<String, dynamic>>();
    });
    return rows.map(ConversationSummary.fromMap).toList();
  }

  /// Opens (or creates) the 1-to-1 chat with [otherId].
  Future<String> startDirect(String otherId) async =>
      (await c.rpc('start_direct_conversation', params: {'p_other': otherId})) as String;

  /// Live list of messages, oldest first.
  Stream<List<ChatMessage>> messages(String conversationId) => c
      .from('messages')
      .stream(primaryKey: ['id'])
      .eq('conversation_id', conversationId)
      .order('created_at', ascending: true)
      .map((rows) => rows.map(ChatMessage.fromMap).toList());

  /// Live read state of the other people in the chat (for read receipts).
  Stream<DateTime?> otherReadAt(String conversationId) => c
      .from('conversation_members')
      .stream(primaryKey: ['conversation_id', 'user_id'])
      .eq('conversation_id', conversationId)
      .map((rows) {
        DateTime? latest;
        for (final r in rows) {
          if (r['user_id'] == uid || r['last_read_at'] == null) continue;
          final t = DateTime.parse(r['last_read_at'] as String);
          if (latest == null || t.isAfter(latest)) latest = t;
        }
        return latest;
      });

  Future<void> send(String conversationId, {String body = '', String? attachmentPath, String? attachmentName, String? attachmentType}) =>
      c.from('messages').insert({
        'conversation_id': conversationId,
        'sender_id': uid,
        'body': body.trim(),
        'attachment_path': attachmentPath,
        'attachment_name': attachmentName,
        'attachment_type': attachmentType,
      });

  /// Stores the file in the private chat-media bucket under <conversation>/.
  Future<String> uploadAttachment(String conversationId, Uint8List bytes, String fileName, {String? contentType}) async {
    final safe = fileName.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
    final path = '$conversationId/${DateTime.now().millisecondsSinceEpoch}_$safe';
    await c.storage.from('chat-media').uploadBinary(path, bytes, fileOptions: FileOptions(contentType: contentType));
    return path;
  }

  Future<String> signedUrl(String path) => c.storage.from('chat-media').createSignedUrl(path, 60 * 60);

  Future<void> markRead(String conversationId) => c
      .from('conversation_members')
      .update({'last_read_at': DateTime.now().toUtc().toIso8601String()})
      .match({'conversation_id': conversationId, 'user_id': uid});

  Future<void> setStatus(String conversationId, String status) =>
      c.from('conversation_members').update({'status': status}).match({'conversation_id': conversationId, 'user_id': uid});

  Future<void> setMuted(String conversationId, bool muted) =>
      c.from('conversation_members').update({'muted': muted}).match({'conversation_id': conversationId, 'user_id': uid});

  Future<String> myStatus(String conversationId) async {
    final row = await c
        .from('conversation_members')
        .select('status')
        .match({'conversation_id': conversationId, 'user_id': uid})
        .maybeSingle();
    return (row?['status'] as String?) ?? 'accepted';
  }

  /// The other member's id (1-to-1 chats).
  Future<String?> otherMember(String conversationId) async {
    final rows = await c.from('conversation_members').select('user_id').eq('conversation_id', conversationId).neq('user_id', uid).limit(1);
    return rows.isEmpty ? null : rows.first['user_id'] as String;
  }
}

// =====================================================================
// Notifications
// =====================================================================
class NotificationRepository extends _Repo {
  NotificationRepository(super.c, super.cache);

  Future<List<AppNotification>> list({int limit = 80}) async {
    final rows = await cached('notifications_$limit', () async => await c
        .from('notifications')
        // The sender's name and photo (notifications has two links to profiles, so name the one we want).
        .select('*, actor:profiles!notifications_actor_id_fkey(full_name, avatar_url)')
        .eq('user_id', uid)
        .order('created_at', ascending: false)
        .limit(limit));
    return rows.map(AppNotification.fromMap).toList();
  }

  Future<void> markRead(String id) =>
      c.from('notifications').update({'read_at': DateTime.now().toUtc().toIso8601String()}).eq('id', id);

  Future<void> markUnread(String id) => c.from('notifications').update({'read_at': null}).eq('id', id);

  Future<void> markAllRead() => c
      .from('notifications')
      .update({'read_at': DateTime.now().toUtc().toIso8601String()})
      .eq('user_id', uid)
      .isFilter('read_at', null);
}

// =====================================================================
// Admin
// =====================================================================
class AdminRepository extends _Repo {
  AdminRepository(super.c, super.cache);

  Future<AdminStats> stats() async {
    final r = await Future.wait<List<Map<String, dynamic>>>([
      c.from('profiles').select('id').eq('is_verified', true),
      c.from('role_requests').select('id').eq('status', 'pending'),
      c.from('reports').select('id').inFilter('status', ['open', 'in_review']),
      c.from('classrooms').select('id'),
      c.from('communities').select('id'),
      c.from('clubs').select('id'),
    ]);
    return AdminStats(
      members: r[0].length,
      pending: r[1].length,
      openReports: r[2].length,
      spaces: r[3].length + r[4].length + r[5].length,
    );
  }

  Future<List<RoleRequest>> roleRequests() async {
    final rows = await c
        .from('role_requests')
        .select('*, user:profiles!role_requests_user_id_fkey(full_name, university_id, department, email)')
        .eq('status', 'pending')
        .order('created_at');
    return rows.map(RoleRequest.fromMap).toList();
  }

  Future<void> review(String requestId, bool approve) =>
      c.rpc('review_role_request', params: {'p_request': requestId, 'p_approve': approve});

  Future<List<Report>> reports() async {
    final rows = await c
        .from('reports')
        .select('*, offender_id, offender_name, reporter:profiles!reports_reporter_id_fkey(full_name)')
        .inFilter('status', ['open', 'in_review'])
        .order('created_at', ascending: false);
    return rows.map(Report.fromMap).toList();
  }

  Future<void> setReportStatus(String id, String status) =>
      c.from('reports').update({'status': status, 'resolved_by': uid}).eq('id', id);

  /// Resolve: send the reported account a warning (it arrives as a notification).
  Future<void> warnReported(String reportId, String message) =>
      c.rpc('admin_warn_reported', params: {'p_report': reportId, 'p_message': message.trim()});

  /// Resolve: permanently delete the reported account and everything it posted.
  Future<void> deleteReported(String reportId) => c.rpc('admin_delete_reported', params: {'p_report': reportId});

  /// Review: send the person who made the report a message.
  Future<void> messageReporter(String reportId, String message) =>
      c.rpc('admin_message_reporter', params: {'p_report': reportId, 'p_message': message.trim()});

  Future<List<AuditEntry>> audit() async {
    final rows = await c.from('audit_log').select('*, actor:profiles(full_name)').order('created_at', ascending: false).limit(10);
    return rows.map(AuditEntry.fromMap).toList();
  }
}

// =====================================================================
// Search across the campus
// =====================================================================
class SearchRepository extends _Repo {
  SearchRepository(super.c, super.cache);

  Future<SearchResults> search(String query) async {
    final s = query.trim().replaceAll(',', ' ');
    if (s.length < 2) return const SearchResults();
    final like = '%$s%';
    final r = await Future.wait<List<Map<String, dynamic>>>([
      c.from('profiles').select().neq('id', uid).or('full_name.ilike.$like,department.ilike.$like,designation.ilike.$like').limit(8),
      c.from('posts_feed').select().eq('space_type', 'campus').or('title.ilike.$like,body.ilike.$like').limit(8),
      c.from('classrooms_overview').select().or('course_code.ilike.$like,title.ilike.$like').limit(6),
      c.from('communities').select('*, active_member_count').ilike('name', like).limit(6),
      c.from('clubs_overview').select().or('name.ilike.$like,category.ilike.$like').limit(6),
    ]);
    return SearchResults(
      people: r[0].map(Profile.fromMap).toList(),
      posts: r[1].map(HelpPost.fromMap).toList(),
      classrooms: r[2].map(Classroom.fromMap).toList(),
      communities: r[3].map(Community.fromMap).toList(),
      clubs: r[4].map(Club.fromMap).toList(),
    );
  }
}

// =====================================================================
// Demo content (3 chats, memberships, notifications) for new accounts
// =====================================================================
class DemoRepository {
  DemoRepository(this._c);
  final SupabaseClient _c;

  /// Safe to call on every start: the server only seeds once per user.
  Future<void> ensure() async {
    try {
      await _c.rpc('ensure_demo_content');
    } catch (_) {
      // schema_v2_upgrade.sql not installed yet: the app still works without demo data.
    }
  }
}


/// Insert columns for an optional attachment.
Map<String, dynamic> _attachmentColumns(Attachment? a) => a == null
    ? const {}
    : {'attachment_path': a.path, 'attachment_name': a.name, 'attachment_type': a.type};
