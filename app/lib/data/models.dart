// Plain data classes built from Supabase rows (Map<String, dynamic>).

DateTime _dt(dynamic v) => DateTime.parse(v as String);
DateTime? _dtOrNull(dynamic v) => v == null ? null : DateTime.parse(v as String);
int _int(dynamic v) => v == null ? 0 : (v as num).toInt();

/// Reads a PostgREST embedded count like `community_members(count)` -> [{count: 4}].
int embeddedCount(dynamic v) {
  if (v is List && v.isNotEmpty && v.first is Map) return _int((v.first as Map)['count']);
  return 0;
}

String _cap(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

class Profile {
  const Profile({
    required this.id,
    required this.fullName,
    required this.universityId,
    required this.email,
    required this.role,
    this.department,
    this.batch,
    this.bio,
    this.avatarUrl,
    this.designation,
    this.interests = const [],
    this.isVerified = false,
    this.profileCompleted = true,
  });

  final String id, fullName, universityId, email, role;
  final String? department, batch, bio, avatarUrl, designation;
  final List<String> interests;
  final bool isVerified;

  /// False right after registration, until "Complete your profile" is saved.
  final bool profileCompleted;
  bool get isStudent => role == 'student';

  String get firstName => fullName.trim().split(' ').first;
  bool get isAdmin => role == 'admin';
  bool get isTeacher => role == 'teacher' || role == 'admin';
  bool get isStaff => role == 'staff' || role == 'admin';

  /// "Student · Computer Science · Batch 2024"
  String get meta => [
        _cap(role),
        if ((department ?? '').isNotEmpty) department!,
        if ((batch ?? '').isNotEmpty) 'Batch $batch',
      ].join(' · ');

  factory Profile.fromMap(Map<String, dynamic> m) => Profile(
        id: m['id'] as String,
        fullName: (m['full_name'] as String?) ?? 'Member',
        universityId: (m['university_id'] as String?) ?? '',
        email: (m['email'] as String?) ?? '',
        role: (m['role'] as String?) ?? 'student',
        department: m['department'] as String?,
        batch: m['batch'] as String?,
        bio: m['bio'] as String?,
        avatarUrl: m['avatar_url'] as String?,
        designation: m['designation'] as String?,
        interests: ((m['interests'] as List?) ?? const []).cast<String>(),
        isVerified: (m['is_verified'] as bool?) ?? false,
        profileCompleted: (m['profile_completed'] as bool?) ?? true,
      );
}

class ProfileStats {
  const ProfileStats({required this.followers, required this.following, required this.posts, required this.iFollow});
  final int followers, following, posts;
  final bool iFollow;
}

class HelpPost {
  const HelpPost({
    required this.id,
    required this.authorId,
    required this.authorName,
    required this.authorMeta,
    required this.topic,
    required this.status,
    required this.title,
    required this.body,
    required this.createdAt,
    required this.helpfulCount,
    required this.replyCount,
    required this.reactedByMe,
    this.spaceType = 'campus',
    this.spaceId,
    this.attachment,
  });

  final String id, authorId, authorName, authorMeta, topic, status, title, body, spaceType;
  final String? spaceId;
  final Attachment? attachment;
  final DateTime createdAt;
  final int helpfulCount, replyCount;
  final bool reactedByMe;

  String get topicLabel => topic == 'academic' ? 'Academic help' : 'Campus life';
  bool get isResolved => status == 'resolved';

  /// Club or community post (not a campus help question).
  bool get isSpacePost => spaceType != 'campus';

  /// Page title for this post's own page.
  String get pageTitle => switch (spaceType) {
        'club' => 'Club post',
        'community' => 'Community post',
        _ => 'Help discussion',
      };

  factory HelpPost.fromMap(Map<String, dynamic> m) {
    final role = (m['author_role'] as String?) ?? '';
    final dept = (m['author_department'] as String?) ?? '';
    final batch = (m['author_batch'] as String?) ?? '';
    final meta = [
      if (role == 'teacher' || role == 'staff') _cap(role),
      if (dept.isNotEmpty) dept,
      if (batch.isNotEmpty) 'Batch $batch',
    ].join(' · ');
    return HelpPost(
      id: m['id'] as String,
      authorId: m['author_id'] as String,
      authorName: (m['author_name'] as String?) ?? 'Member',
      authorMeta: meta,
      topic: m['topic'] as String,
      status: m['status'] as String,
      title: m['title'] as String,
      body: m['body'] as String,
      createdAt: _dt(m['created_at']),
      helpfulCount: _int(m['helpful_count']),
      replyCount: _int(m['reply_count']),
      reactedByMe: (m['reacted_by_me'] as bool?) ?? false,
      spaceType: (m['space_type'] as String?) ?? 'campus',
      spaceId: m['space_id'] as String?,
      attachment: Attachment.fromMap(m),
    );
  }
}

class Reply {
  const Reply({
    required this.id,
    required this.authorId,
    required this.authorName,
    required this.authorRole,
    required this.authorMeta,
    required this.body,
    required this.createdAt,
    this.attachment,
  });
  final String id, authorId, authorName, authorRole, authorMeta, body;
  final DateTime createdAt;
  final Attachment? attachment;

  factory Reply.fromMap(Map<String, dynamic> m) {
    final a = (m['author'] as Map?)?.cast<String, dynamic>() ?? const {};
    final role = (a['role'] as String?) ?? 'student';
    return Reply(
      id: m['id'] as String,
      authorId: m['author_id'] as String,
      authorName: (a['full_name'] as String?) ?? 'Member',
      authorRole: role,
      authorMeta: [_cap(role), if ((a['department'] as String?)?.isNotEmpty ?? false) a['department'] as String]
          .join(' · '),
      body: m['body'] as String,
      createdAt: _dt(m['created_at']),
      attachment: Attachment.fromMap(m),
    );
  }
}

class Classroom {
  const Classroom({
    required this.id,
    required this.courseCode,
    required this.title,
    required this.teacherId,
    required this.teacherName,
    required this.memberCount,
    this.isMember = false,
    this.section,
    this.department,
  });

  final String id, courseCode, title, teacherId, teacherName;
  final String? section, department;
  final int memberCount;
  final bool isMember;

  factory Classroom.fromMap(Map<String, dynamic> m) => Classroom(
        id: m['id'] as String,
        courseCode: m['course_code'] as String,
        title: m['title'] as String,
        teacherId: (m['teacher_id'] as String?) ?? '',
        teacherName: (m['teacher_name'] as String?) ?? '',
        memberCount: _int(m['member_count']),
        isMember: (m['is_member'] as bool?) ?? false,
        section: m['section'] as String?,
        department: m['department'] as String?,
      );
}

class ClassroomPost {
  const ClassroomPost({
    required this.id,
    required this.kind,
    required this.title,
    required this.body,
    required this.pinned,
    required this.createdAt,
    required this.authorId,
    required this.authorName,
    this.attachment,
  });
  final String id, kind, title, body, authorId, authorName;
  final bool pinned;
  final DateTime createdAt;
  final Attachment? attachment;

  bool get isAnnouncement => kind == 'announcement';

  factory ClassroomPost.fromMap(Map<String, dynamic> m) => ClassroomPost(
        id: m['id'] as String,
        kind: m['kind'] as String,
        title: m['title'] as String,
        body: m['body'] as String,
        pinned: (m['pinned'] as bool?) ?? false,
        createdAt: _dt(m['created_at']),
        authorId: m['author_id'] as String,
        authorName: ((m['author'] as Map?)?['full_name'] as String?) ?? 'Member',
        attachment: Attachment.fromMap(m),
      );
}

class Community {
  const Community({
    required this.id,
    required this.name,
    required this.description,
    required this.visibility,
    required this.ownerId,
    required this.memberCount,
    this.myStatus,
    this.myRole,
    this.photoUrl,
  });
  final String id, name, description, visibility, ownerId;
  final String? photoUrl;
  final int memberCount;
  final String? myStatus, myRole; // null = not a member

  bool get isPublic => visibility == 'public';
  bool get isMember => myStatus == 'active';
  bool get isPending => myStatus == 'pending';
  bool get canModerate => isMember && (myRole == 'owner' || myRole == 'moderator');

  Community withMembership(String? status, String? role) => Community(
        id: id,
        name: name,
        description: description,
        visibility: visibility,
        ownerId: ownerId,
        memberCount: memberCount,
        myStatus: status,
        myRole: role,
        photoUrl: photoUrl,
      );

  factory Community.fromMap(Map<String, dynamic> m) => Community(
        id: m['id'] as String,
        name: m['name'] as String,
        description: (m['description'] as String?) ?? '',
        visibility: (m['visibility'] as String?) ?? 'public',
        ownerId: m['owner_id'] as String,
        photoUrl: m['photo_url'] as String?,
        // active_member_count is computed in the database so private groups
        // still show their real size to people who are not members.
        memberCount: m.containsKey('active_member_count')
            ? _int(m['active_member_count'])
            : embeddedCount(m['community_members']),
      );
}

class Club {
  const Club({
    required this.id,
    required this.name,
    required this.category,
    required this.memberCount,
    this.description = '',
    this.isMember = false,
    this.myStatus,
    this.myRole,
    this.nextEventTitle,
    this.nextEventAt,
    this.status = 'approved',
    this.createdById,
    this.createdByName,
    this.createdAt,
    this.photoUrl,
  });

  final String? photoUrl;

  final String id, name, category, description;
  final int memberCount;
  final bool isMember;
  final String? myStatus, myRole;
  final String? nextEventTitle;
  final DateTime? nextEventAt;

  /// 'approved', 'pending' (waiting for an admin) or 'rejected'.
  final String status;
  final String? createdById, createdByName;
  final DateTime? createdAt;

  bool get awaitingApproval => status == 'pending';
  bool get isRejected => status == 'rejected';

  bool get isPending => myStatus == 'pending';
  bool get isOfficer => isMember && (myRole == 'officer' || myRole == 'president');

  Club withMembership(String? status, String? role) => Club(
        id: id,
        name: name,
        category: category,
        memberCount: memberCount,
        description: description,
        isMember: status == 'active',
        myStatus: status,
        myRole: role,
        nextEventTitle: nextEventTitle,
        nextEventAt: nextEventAt,
        status: this.status, // club approval status (the parameter is the membership status)
        createdById: createdById,
        createdByName: createdByName,
        createdAt: createdAt,
        photoUrl: photoUrl,
      );

  factory Club.fromMap(Map<String, dynamic> m) => Club(
        id: m['id'] as String,
        name: m['name'] as String,
        category: m['category'] as String,
        description: (m['description'] as String?) ?? '',
        memberCount: _int(m['member_count']),
        isMember: (m['is_member'] as bool?) ?? false,
        nextEventTitle: m['next_event_title'] as String?,
        nextEventAt: _dtOrNull(m['next_event_at']),
        status: (m['status'] as String?) ?? 'approved',
        createdById: m['created_by'] as String?,
        createdByName: m['created_by_name'] as String?,
        createdAt: _dtOrNull(m['created_at']),
        photoUrl: m['photo_url'] as String?,
      );
}

class ClubEvent {
  const ClubEvent({
    required this.id,
    required this.clubId,
    required this.title,
    required this.description,
    required this.location,
    required this.startsAt,
    this.endsAt,
    this.attendees = 0,
    this.going = false,
  });
  final String id, clubId, title, description, location;
  final DateTime startsAt;
  final DateTime? endsAt;
  final int attendees;
  final bool going;

  ClubEvent copyWith({bool? going, int? attendees}) => ClubEvent(
        id: id,
        clubId: clubId,
        title: title,
        description: description,
        location: location,
        startsAt: startsAt,
        endsAt: endsAt,
        attendees: attendees ?? this.attendees,
        going: going ?? this.going,
      );

  factory ClubEvent.fromMap(Map<String, dynamic> m, {bool going = false}) => ClubEvent(
        id: m['id'] as String,
        clubId: m['club_id'] as String,
        title: m['title'] as String,
        description: (m['description'] as String?) ?? '',
        location: (m['location'] as String?) ?? '',
        startsAt: _dt(m['starts_at']),
        endsAt: _dtOrNull(m['ends_at']),
        attendees: embeddedCount(m['event_rsvps']),
        going: going,
      );
}

class SpaceMember {
  const SpaceMember({required this.profile, required this.role, required this.status});
  final Profile profile;
  final String role, status;

  factory SpaceMember.fromMap(Map<String, dynamic> m) => SpaceMember(
        profile: Profile.fromMap((m['profile'] as Map).cast<String, dynamic>()),
        role: (m['role'] as String?) ?? 'member',
        status: (m['status'] as String?) ?? 'active',
      );
}

class CampusUpdate {
  const CampusUpdate({
    required this.id,
    required this.title,
    required this.body,
    required this.category,
    required this.createdAt,
    this.createdById,
    this.authorName,
    this.authorRole,
    this.attachment,
  });
  final String id, title, body, category;
  final DateTime createdAt;
  final String? createdById, authorName, authorRole;
  final Attachment? attachment;

  factory CampusUpdate.fromMap(Map<String, dynamic> m) {
    final author = m['author'] as Map<String, dynamic>?;
    return CampusUpdate(
      id: m['id'] as String,
      title: m['title'] as String,
      body: (m['body'] as String?) ?? '',
      category: (m['category'] as String?) ?? 'Campus',
      createdAt: _dt(m['created_at']),
      createdById: m['created_by'] as String?,
      authorName: author?['full_name'] as String?,
      authorRole: author?['role'] as String?,
      attachment: Attachment.fromMap(m),
    );
  }
}

class AppNotification {
  const AppNotification({
    required this.id,
    required this.type,
    required this.title,
    required this.subtitle,
    required this.createdAt,
    this.data = const {},
    this.readAt,
    this.actorId,
    this.actorName,
    this.actorAvatar,
  });
  final String id, type, title, subtitle;
  final DateTime createdAt;
  final DateTime? readAt;
  final Map<String, dynamic> data;

  /// Who caused it (null for system and admin notices).
  final String? actorId, actorName, actorAvatar;

  bool get isRead => readAt != null;

  AppNotification copyWith({DateTime? readAt, bool clearRead = false}) => AppNotification(
        id: id,
        type: type,
        title: title,
        subtitle: subtitle,
        createdAt: createdAt,
        data: data,
        readAt: clearRead ? null : (readAt ?? this.readAt),
        actorId: actorId,
        actorName: actorName,
        actorAvatar: actorAvatar,
      );

  factory AppNotification.fromMap(Map<String, dynamic> m) {
    final actor = m['actor'] as Map<String, dynamic>?;
    return AppNotification(
      id: m['id'] as String,
      type: (m['type'] as String?) ?? 'info',
      title: m['title'] as String,
      subtitle: (m['body'] as String?) ?? '',
      createdAt: _dt(m['created_at']),
      readAt: _dtOrNull(m['read_at']),
      data: ((m['data'] as Map?) ?? const {}).cast<String, dynamic>(),
      actorId: m['actor_id'] as String?,
      actorName: actor?['full_name'] as String?,
      actorAvatar: actor?['avatar_url'] as String?,
    );
  }
}

/// A club invitation waiting for my answer.
class ClubInvite {
  const ClubInvite({required this.id, required this.invitedByName, required this.createdAt});
  final String id;
  final String? invitedByName;
  final DateTime createdAt;

  factory ClubInvite.fromMap(Map<String, dynamic> m) => ClubInvite(
        id: m['id'] as String,
        invitedByName: m['invited_by_name'] as String?,
        createdAt: _dt(m['created_at']),
      );
}

class ConversationSummary {
  const ConversationSummary({
    required this.id,
    required this.myStatus,
    required this.otherId,
    required this.title,
    required this.lastAt,
    this.otherAvatar,
    this.otherMeta = '',
    this.lastBody = '',
    this.lastSender,
    this.unread = 0,
  });
  final String id, myStatus, title, otherMeta, lastBody;
  final String? otherId, otherAvatar, lastSender;
  final DateTime lastAt;
  final int unread;

  bool get isRequest => myStatus == 'pending';

  factory ConversationSummary.fromMap(Map<String, dynamic> m) => ConversationSummary(
        id: m['conversation_id'] as String,
        myStatus: (m['my_status'] as String?) ?? 'accepted',
        otherId: m['other_id'] as String?,
        title: (m['other_name'] as String?) ?? 'Conversation',
        otherAvatar: m['other_avatar'] as String?,
        otherMeta: (m['other_meta'] as String?) ?? '',
        lastBody: (m['last_body'] as String?) ?? '',
        lastAt: _dt(m['last_at']),
        lastSender: m['last_sender'] as String?,
        unread: _int(m['unread_count']),
      );
}

class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.conversationId,
    required this.senderId,
    required this.body,
    required this.createdAt,
    this.attachmentPath,
    this.attachmentName,
    this.attachmentType,
  });
  final String id, conversationId, senderId, body;
  final DateTime createdAt;
  final String? attachmentPath, attachmentName, attachmentType;

  bool get isImage => attachmentType == 'image';
  bool get isFile => attachmentType == 'file';

  factory ChatMessage.fromMap(Map<String, dynamic> m) => ChatMessage(
        id: m['id'] as String,
        conversationId: m['conversation_id'] as String,
        senderId: m['sender_id'] as String,
        body: (m['body'] as String?) ?? '',
        createdAt: _dt(m['created_at']),
        attachmentPath: m['attachment_path'] as String?,
        attachmentName: m['attachment_name'] as String?,
        attachmentType: m['attachment_type'] as String?,
      );
}

class RoleRequest {
  const RoleRequest({
    required this.id,
    required this.userId,
    required this.name,
    required this.requestedRole,
    required this.createdAt,
    this.department,
    this.universityId,
    this.email,
  });
  final String id, userId, name, requestedRole;
  final String? department, universityId, email;
  final DateTime createdAt;

  factory RoleRequest.fromMap(Map<String, dynamic> m) {
    final u = (m['user'] as Map?)?.cast<String, dynamic>() ?? const {};
    return RoleRequest(
      id: m['id'] as String,
      userId: m['user_id'] as String,
      name: (u['full_name'] as String?) ?? 'Member',
      requestedRole: m['requested_role'] as String,
      createdAt: _dt(m['created_at']),
      department: u['department'] as String?,
      universityId: u['university_id'] as String?,
      email: u['email'] as String?,
    );
  }
}

class Report {
  const Report({
    required this.id,
    required this.reason,
    required this.targetType,
    required this.status,
    required this.createdAt,
    required this.reporterName,
    this.details,
    this.offenderId,
    this.offenderName,
  });
  final String id, reason, targetType, status, reporterName;
  final String? details;

  /// The account the report is about (author of the post, reply or message, or the profile).
  final String? offenderId, offenderName;
  final DateTime createdAt;

  factory Report.fromMap(Map<String, dynamic> m) => Report(
        id: m['id'] as String,
        reason: m['reason'] as String,
        targetType: m['target_type'] as String,
        status: m['status'] as String,
        createdAt: _dt(m['created_at']),
        reporterName: ((m['reporter'] as Map?)?['full_name'] as String?) ?? 'Member',
        details: m['details'] as String?,
        offenderId: m['offender_id'] as String?,
        offenderName: m['offender_name'] as String?,
      );
}

class AuditEntry {
  const AuditEntry({required this.action, required this.actorName, required this.createdAt, this.meta = const {}});
  final String action, actorName;
  final DateTime createdAt;
  final Map<String, dynamic> meta;

  String get label {
    switch (action) {
      case 'role_approved':
        return '$actorName approved ${meta['role'] ?? 'a'} access';
      case 'role_rejected':
        return '$actorName declined ${meta['role'] ?? 'a'} access';
      case 'report_resolved':
        return '$actorName resolved a report';
      case 'announcement_published':
        return '$actorName published "${meta['title'] ?? 'an announcement'}"';
      default:
        return '$actorName · ${action.replaceAll('_', ' ')}';
    }
  }

  factory AuditEntry.fromMap(Map<String, dynamic> m) => AuditEntry(
        action: m['action'] as String,
        actorName: ((m['actor'] as Map?)?['full_name'] as String?) ?? 'System',
        createdAt: _dt(m['created_at']),
        meta: ((m['meta'] as Map?) ?? const {}).cast<String, dynamic>(),
      );
}

class AdminStats {
  const AdminStats({required this.members, required this.pending, required this.openReports, required this.spaces});
  final int members, pending, openReports, spaces;
}

class SearchResults {
  const SearchResults({this.people = const [], this.posts = const [], this.classrooms = const [], this.communities = const [], this.clubs = const []});
  final List<Profile> people;
  final List<HelpPost> posts;
  final List<Classroom> classrooms;
  final List<Community> communities;
  final List<Club> clubs;

  int get total => people.length + posts.length + classrooms.length + communities.length + clubs.length;
}


/// A photo or file attached to a post, comment or classroom post.
/// Stored in the private `post-media` bucket under <uploader_id>/.
class Attachment {
  const Attachment({required this.path, required this.name, required this.type});
  final String path, name, type;

  bool get isImage => type == 'image';

  /// Returns null when the row has no attachment.
  static Attachment? fromMap(Map<String, dynamic> m) {
    final path = m['attachment_path'] as String?;
    if (path == null || path.isEmpty) return null;
    return Attachment(
      path: path,
      name: (m['attachment_name'] as String?) ?? 'File',
      type: (m['attachment_type'] as String?) ?? 'file',
    );
  }
}
