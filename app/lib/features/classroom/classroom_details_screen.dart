import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/attachments.dart';
import '../../core/widgets/widgets.dart';
import '../../data/models.dart';
import '../../data/providers.dart';
import '../network/member_list.dart';

class ClassroomDetailsScreen extends ConsumerStatefulWidget {
  const ClassroomDetailsScreen({super.key, required this.classroomId});
  final String classroomId;

  @override
  ConsumerState<ClassroomDetailsScreen> createState() => _ClassroomDetailsScreenState();
}

class _ClassroomDetailsScreenState extends ConsumerState<ClassroomDetailsScreen>
    with SingleTickerProviderStateMixin {
  RealtimeChannel? _live;

  // 0 = Announcements, 1 = Discussions, 2 = Members. The post button depends on the tab.
  late final TabController _tabs = TabController(length: 3, vsync: this)
    ..addListener(() {
      if (mounted) setState(() {});
    });

  @override
  void initState() {
    super.initState();
    _live = Supabase.instance.client.channel('classroom:${widget.classroomId}')
      ..onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: 'classroom_posts',
        filter: PostgresChangeFilter(type: PostgresChangeFilterType.eq, column: 'classroom_id', value: widget.classroomId),
        callback: (_) {
          if (mounted) ref.invalidate(classroomPostsProvider(widget.classroomId));
        },
      )
      ..subscribe();
  }

  @override
  void dispose() {
    if (_live != null) Supabase.instance.client.removeChannel(_live!);
    _tabs.dispose();
    super.dispose();
  }

  Future<void> _compose({required bool teacher, required String kind}) async {
    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _ClassPostSheet(classroomId: widget.classroomId, teacher: teacher, initialKind: kind),
    );
    if (ok == true) ref.invalidate(classroomPostsProvider(widget.classroomId));
  }

  Future<void> _leave(Classroom c) async {
    final ok = await confirmDialog(context,
        title: 'Leave ${c.courseCode}?', message: 'You can join again later with the classroom code.', confirmLabel: 'Leave');
    if (!ok) return;
    try {
      await ref.read(classroomRepositoryProvider).leave(c.id);
      ref.invalidate(myClassroomsProvider);
      if (mounted) context.pop();
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final uid = ref.watch(currentUserIdProvider);
    final room = ref.watch(classroomProvider(widget.classroomId));
    final isMember = room.valueOrNull?.isMember ?? false;
    final teacherHere = room.valueOrNull?.teacherId == uid;
    final tab = _tabs.index;
    // Announcements tab: only the teacher posts (New announcement).
    // Discussions tab: everyone in the class can start a discussion.
    // Members tab: no post button.
    final showFab = isMember && (tab == 1 || (tab == 0 && teacherHere));

    return Scaffold(
        appBar: BrandAppBar(
          title: Text(room.valueOrNull?.courseCode ?? 'Classroom'),
          actions: [
            if ((room.valueOrNull?.isMember ?? false) && room.value!.teacherId != uid)
              PopupMenuButton<String>(
                onSelected: (_) => _leave(room.value!),
                itemBuilder: (_) => const [PopupMenuItem(value: 'leave', child: Text('Leave classroom'))],
              ),
          ],
        ),
        floatingActionButton: showFab
            ? FloatingActionButton.extended(
                backgroundColor: context.isDark ? null : AppColors.text,
                foregroundColor: context.isDark ? null : Colors.white,
                onPressed: () => _compose(teacher: teacherHere, kind: tab == 0 ? 'announcement' : 'discussion'),
                icon: const Icon(LucideIcons.plus),
                label: Text(tab == 0 ? 'New announcement' : 'Start discussion'),
              )
            : null,
        body: AsyncSection<Classroom>(
          value: room,
          skeletons: 4,
          onRetry: () => ref.invalidate(classroomProvider(widget.classroomId)),
          builder: (c) {
            final isTeacher = c.teacherId == uid;
            return NestedScrollView(
              headerSliverBuilder: (_, __) => [
                SliverToBoxAdapter(child: _Header(room: c, isTeacher: isTeacher)),
                SliverToBoxAdapter(
                  child: PillTabBar(
                    controller: _tabs,
                    margin: const EdgeInsets.fromLTRB(AppTheme.pagePadding, 0, AppTheme.pagePadding, 8),
                    tabs: const [Tab(text: 'Announcements'), Tab(text: 'Discussions'), Tab(text: 'Members')],
                  ),
                ),
              ],
              body: TabBarView(controller: _tabs, children: [
                _PostsTab(classroomId: c.id, kind: 'announcement', isTeacher: isTeacher),
                _PostsTab(classroomId: c.id, kind: 'discussion', isTeacher: isTeacher),
                MemberList(value: ref.watch(classroomMembersProvider(c.id))),
              ]),
            );
          },
        ),
    );
  }
}

class _Header extends ConsumerWidget {
  const _Header({required this.room, required this.isTeacher});
  final Classroom room;
  final bool isTeacher;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final code = isTeacher ? ref.watch(classroomJoinCodeProvider(room.id)).valueOrNull : null;
    final soft = Colors.white.withValues(alpha: 0.85);
    final meta = [
      room.courseCode,
      if ((room.section ?? '').isNotEmpty) 'Section ${room.section}',
      plural(room.memberCount, 'member'),
    ].join(' · ');
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppTheme.pagePadding, 8, AppTheme.pagePadding, 14),
      child: TealCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            OnTealPill(isTeacher ? 'You teach this class' : (room.isMember ? 'Student' : 'Not joined')),
            const Spacer(),
            if (code != null)
              Material(
                color: Colors.white.withValues(alpha: 0.18),
                borderRadius: BorderRadius.circular(100),
                child: InkWell(
                  borderRadius: BorderRadius.circular(100),
                  onTap: () {
                    Clipboard.setData(ClipboardData(text: code));
                    showSuccess(context, 'Join code copied');
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Text('Code $code',
                          style: context.tt.labelLarge?.copyWith(color: Colors.white, letterSpacing: 1.5)),
                      const SizedBox(width: 6),
                      const Icon(LucideIcons.copy, size: 14, color: Colors.white),
                    ]),
                  ),
                ),
              ),
          ]),
          const SizedBox(height: 14),
          Text(room.title, style: context.tt.headlineSmall?.copyWith(color: Colors.white, fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
          Text(meta, style: context.tt.bodySmall?.copyWith(color: soft)),
          const SizedBox(height: 2),
          Text(
            [room.teacherName, if ((room.department ?? '').isNotEmpty) room.department!].join(' · '),
            style: context.tt.bodySmall?.copyWith(color: soft),
          ),
          if (code != null) ...[
            const SizedBox(height: 10),
            Text('Share the code with your students so they can join.', style: context.tt.labelSmall?.copyWith(color: soft)),
          ],
          if (!room.isMember && !isTeacher) ...[
            const SizedBox(height: 10),
            Text('You can read announcements after joining with the classroom code from your teacher.',
                style: context.tt.bodySmall?.copyWith(color: soft)),
          ],
        ]),
      ),
    );
  }
}

class _PostsTab extends ConsumerWidget {
  const _PostsTab({required this.classroomId, required this.kind, required this.isTeacher});
  final String classroomId, kind;
  final bool isTeacher;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final uid = ref.watch(currentUserIdProvider);
    final posts = ref.watch(classroomPostsProvider(classroomId));
    return RefreshIndicator(
      onRefresh: () => ref.refresh(classroomPostsProvider(classroomId).future),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(AppTheme.pagePadding, 16, AppTheme.pagePadding, 96),
        children: [
          AsyncSection<List<ClassroomPost>>(
            value: posts,
            onRetry: () => ref.invalidate(classroomPostsProvider(classroomId)),
            builder: (all) {
              final list = all.where((p) => p.kind == kind).toList();
              if (list.isEmpty) {
                return MessageBlock(
                  kind == 'announcement' ? 'No announcements yet.' : 'No discussions yet. Start one!',
                  icon: kind == 'announcement' ? LucideIcons.megaphone : LucideIcons.messagesSquare,
                );
              }
              return CardList(children: [
                for (final p in list)
                  _ClassPostCard(post: p, canManage: isTeacher || p.authorId == uid, isTeacher: isTeacher),
              ]);
            },
          ),
          if (kind == 'announcement')
            Text('Teachers manage membership and announcements. Students participate in discussions.',
                style: context.tt.bodySmall, textAlign: TextAlign.center),
        ],
      ),
    );
  }
}

class _ClassPostCard extends ConsumerWidget {
  const _ClassPostCard({required this.post, required this.canManage, required this.isTeacher});
  final ClassroomPost post;
  final bool canManage, isTeacher;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = post;
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (p.pinned)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(children: [
              Icon(LucideIcons.pin, size: 14, color: context.cs.primary),
              const SizedBox(width: 4),
              Text('Pinned announcement', style: context.tt.labelMedium?.copyWith(color: context.cs.primary)),
            ]),
          ),
        Row(children: [
          InitialsAvatar(name: p.authorName, size: 36),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(p.authorName, style: context.tt.titleMedium),
              Text(timeAgo(p.createdAt), style: context.tt.bodySmall),
            ]),
          ),
          if (canManage)
            PopupMenuButton<String>(
              icon: Icon(LucideIcons.moreHorizontal, size: 18, color: context.muted),
              onSelected: (v) async {
                final repo = ref.read(classroomRepositoryProvider);
                try {
                  if (v == 'pin') await repo.setPinned(p.id, !p.pinned);
                  if (v == 'delete') await repo.deletePost(p.id);
                  ref.invalidate(classroomPostsProvider);
                } catch (e) {
                  if (context.mounted) showError(context, e);
                }
              },
              itemBuilder: (_) => [
                if (isTeacher && p.isAnnouncement)
                  PopupMenuItem(value: 'pin', child: Text(p.pinned ? 'Unpin' : 'Pin to top')),
                const PopupMenuItem(value: 'delete', child: Text('Delete')),
              ],
            ),
        ]),
        const SizedBox(height: 10),
        Text(p.title, style: context.tt.titleMedium?.copyWith(fontSize: 16)),
        if (p.body.isNotEmpty) ...[
          const SizedBox(height: 4),
          LinkText(p.body, style: context.tt.bodyMedium),
        ],
        if (p.attachment != null) ...[
          const SizedBox(height: 10),
          AttachmentView(p.attachment!),
        ],
      ]),
    );
  }
}

class _ClassPostSheet extends ConsumerStatefulWidget {
  const _ClassPostSheet({required this.classroomId, required this.teacher, this.initialKind});
  final String classroomId;
  final bool teacher;
  final String? initialKind;

  @override
  ConsumerState<_ClassPostSheet> createState() => _ClassPostSheetState();
}

class _ClassPostSheetState extends ConsumerState<_ClassPostSheet> {
  final _form = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _body = TextEditingController();
  late String _kind = widget.teacher ? (widget.initialKind ?? 'announcement') : 'discussion';
  bool _pinned = false;
  bool _loading = false;
  PickedAttachment? _file;

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _loading = true);
    try {
      final attachment = _file == null ? null : await _file!.upload(ref);
      await ref.read(classroomRepositoryProvider).addPost(widget.classroomId,
          kind: _kind,
          title: _title.text,
          body: _body.text,
          pinned: _kind == 'announcement' && _pinned,
          attachment: attachment);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.fromLTRB(20, 0, 20, MediaQuery.viewInsetsOf(context).bottom + 20),
        child: SingleChildScrollView(
          child: Form(
            key: _form,
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(_kind == 'announcement' ? 'New announcement' : 'Start a discussion', style: context.tt.titleLarge),
              if (widget.teacher) ...[
                const SizedBox(height: 12),
                Wrap(spacing: 8, children: [
                  TagChip('Announcement', selected: _kind == 'announcement', onTap: () => setState(() => _kind = 'announcement')),
                  TagChip('Discussion', selected: _kind == 'discussion', onTap: () => setState(() => _kind = 'discussion')),
                ]),
              ],
              const SizedBox(height: 16),
              AppTextField(
                label: 'Title',
                controller: _title,
                validator: (v) => (v ?? '').trim().length < 3 ? 'Add a title' : null,
              ),
              const SizedBox(height: 12),
              AppTextField(
                label: 'Message',
                controller: _body,
                maxLines: 4,
                validator: (v) => (_file == null && (v ?? '').trim().isEmpty) ? 'Write something or attach a file' : null,
              ),
              const SizedBox(height: 12),
              AttachmentField(value: _file, enabled: !_loading, onChanged: (f) => setState(() => _file = f)),
              if (_kind == 'announcement')
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _pinned,
                  onChanged: (v) => setState(() => _pinned = v),
                  title: const Text('Pin to top'),
                  subtitle: const Text('Members also get a notification'),
                ),
              const SizedBox(height: 12),
              PrimaryButton(label: 'Post', icon: LucideIcons.send, loading: _loading, onPressed: _submit),
            ]),
          ),
        ),
      );
}
