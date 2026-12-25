import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/widgets.dart';
import '../../data/models.dart';
import '../../data/providers.dart';

class ClassroomListScreen extends ConsumerStatefulWidget {
  const ClassroomListScreen({super.key});

  @override
  ConsumerState<ClassroomListScreen> createState() => _ClassroomListScreenState();
}

class _ClassroomListScreenState extends ConsumerState<ClassroomListScreen> {
  String _query = '';

  List<Classroom> _filter(List<Classroom> list) {
    if (_query.isEmpty) return list;
    final q = _query.toLowerCase();
    return list
        .where((c) => c.courseCode.toLowerCase().contains(q) || c.title.toLowerCase().contains(q) || c.teacherName.toLowerCase().contains(q))
        .toList();
  }

  Future<void> _join() async {
    final joinedId = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (_) => const _JoinSheet(),
    );
    if (joinedId != null && mounted) {
      ref.invalidate(myClassroomsProvider);
      context.push('/classroom/$joinedId');
    }
  }

  Future<void> _create() async {
    final id = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (_) => const CreateClassroomSheet(),
    );
    if (id != null && mounted) {
      ref.invalidate(myClassroomsProvider);
      context.push('/classroom/$id');
    }
  }

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(currentProfileProvider).valueOrNull;
    final provider = myClassroomsProvider;
    final value = ref.watch(provider);
    // Only teachers (and admins) can create classrooms; the database enforces this too.
    final canCreate = profile?.isTeacher ?? false;
    // Signed up as a teacher but not approved by an admin yet.
    final pendingRole = canCreate ? null : ref.watch(myPendingRoleProvider).valueOrNull;
    final teacherPending = pendingRole == 'teacher';

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
        onRefresh: () => ref.refresh(provider.future),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(AppTheme.pagePadding, 16, AppTheme.pagePadding, 32),
          children: [
            const PageHeader(title: 'Classrooms'),
            const SizedBox(height: 16),
            SearchField(hint: 'Search classrooms', onChanged: (v) => setState(() => _query = v.trim())),
            const SizedBox(height: 14),
            // Teachers create classrooms; students join them with a code.
            if (canCreate)
              FilledButton.icon(
                onPressed: _create,
                icon: const Icon(LucideIcons.plus, size: 18),
                label: const Text('Create classroom'),
              )
            else if (teacherPending) ...[
              FilledButton.icon(
                onPressed: null,
                icon: const Icon(LucideIcons.plus, size: 18),
                label: const Text('Create classroom'),
              ),
              const SizedBox(height: 8),
              Row(children: [
                Icon(LucideIcons.clock, size: 15, color: context.muted),
                const SizedBox(width: 6),
                Expanded(
                  child: Text('Your teacher access is waiting for admin approval. '
                      'You can create classrooms once it is approved.',
                      style: context.tt.bodySmall),
                ),
              ]),
            ] else
              FilledButton.icon(
                onPressed: _join,
                icon: const Icon(LucideIcons.plus, size: 18),
                label: const Text('Join with classroom code'),
              ),
            const SizedBox(height: 16),
            AsyncSection<List<Classroom>>(
              value: value,
              skeletons: 3,
              onRetry: () => ref.invalidate(provider),
              builder: (all) {
                final list = _filter(all);
                if (list.isEmpty && teacherPending) {
                  return const MessageBlock(
                    'No classrooms yet. After an admin approves your teacher access, '
                    'create a classroom and share its join code with your students.',
                    icon: LucideIcons.bookOpen,
                  );
                }
                if (list.isEmpty) {
                  return MessageBlock(
                    canCreate
                        ? 'You have no classrooms yet. Create one for your course and share its join code with students.'
                        : 'You have not joined a classroom yet.',
                    icon: LucideIcons.bookOpen,
                    action: canCreate
                        ? FilledButton(onPressed: _create, child: const Text('Create classroom'))
                        : FilledButton(onPressed: _join, child: const Text('Join with a code')),
                  );
                }
                return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(canCreate ? 'Teaching · ${list.length}' : 'My classrooms · ${list.length}',
                      style: context.tt.labelLarge),
                  const SizedBox(height: 10),
                  CardList(children: [
                    for (var i = 0; i < list.length; i++) ClassroomCard(classroom: list[i], accent: i == 0),
                  ]),
                ]);
              },
            ),
          ],
        ),
      ),
      ),
    );
  }
}

class _JoinSheet extends ConsumerStatefulWidget {
  const _JoinSheet();

  @override
  ConsumerState<_JoinSheet> createState() => _JoinSheetState();
}

class _JoinSheetState extends ConsumerState<_JoinSheet> {
  final _code = TextEditingController();
  bool _loading = false;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_code.text.trim().length < 4) return;
    setState(() => _loading = true);
    try {
      final id = await ref.read(classroomRepositoryProvider).join(_code.text);
      if (mounted) Navigator.pop(context, id);
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.fromLTRB(20, 0, 20, MediaQuery.viewInsetsOf(context).bottom + 20),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Join a classroom', style: context.tt.titleLarge),
          const SizedBox(height: 4),
          Text('Ask your teacher for the code, e.g. LU-CSE220.', style: context.tt.bodySmall),
          const SizedBox(height: 16),
          AppTextField(label: 'Classroom code', controller: _code, hint: 'LU-CSE220'),
          const SizedBox(height: 20),
          PrimaryButton(label: 'Join classroom', loading: _loading, onPressed: _submit),
        ]),
      );
}

/// Teacher-only bottom sheet (Feedback & overlays: Teacher / Create classroom).
class CreateClassroomSheet extends ConsumerStatefulWidget {
  const CreateClassroomSheet({super.key});

  @override
  ConsumerState<CreateClassroomSheet> createState() => _CreateClassroomSheetState();
}

class _CreateClassroomSheetState extends ConsumerState<CreateClassroomSheet> {
  final _form = GlobalKey<FormState>();
  final _code = TextEditingController();
  final _title = TextEditingController();
  final _section = TextEditingController();
  final _desc = TextEditingController();
  bool _loading = false;

  @override
  void dispose() {
    for (final c in [_code, _title, _section, _desc]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _loading = true);
    try {
      final me = ref.read(currentProfileProvider).valueOrNull;
      final id = await ref.read(classroomRepositoryProvider).create(
            courseCode: _code.text,
            title: _title.text,
            section: _section.text.trim().isEmpty ? null : _section.text.trim(),
            department: me?.department,
            description: _desc.text.trim().isEmpty ? null : _desc.text.trim(),
          );
      if (mounted) Navigator.pop(context, id);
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
              const StatusChip('Teacher access'),
              const SizedBox(height: 8),
              Text('Create a classroom', style: context.tt.titleLarge),
              const SizedBox(height: 16),
              AppTextField(
                label: 'Classroom name',
                controller: _title,
                hint: 'Data Structures',
                validator: (v) => (v ?? '').trim().length < 3 ? 'Enter a name' : null,
              ),
              const SizedBox(height: 12),
              Row(children: [
                Expanded(
                  child: AppTextField(
                    label: 'Course code',
                    controller: _code,
                    hint: 'CSE 220',
                    validator: (v) => (v ?? '').trim().length < 3 ? 'Enter a code' : null,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(child: AppTextField(label: 'Section', controller: _section, hint: 'A')),
              ]),
              const SizedBox(height: 12),
              AppTextField(label: 'Description (optional)', controller: _desc, maxLines: 3),
              const SizedBox(height: 12),
              Text('A unique join code is generated after creation. Announcements and discussions are enabled.',
                  style: context.tt.bodySmall),
              const SizedBox(height: 16),
              PrimaryButton(label: 'Create classroom', loading: _loading, onPressed: _submit),
            ]),
          ),
        ),
      );
}


/// Classroom card: course initials tile, title, code · section · teacher, member count.
class ClassroomCard extends StatelessWidget {
  const ClassroomCard({super.key, required this.classroom, this.accent = false});
  final Classroom classroom;

  /// Solid teal initials tile (first card) instead of mint.
  final bool accent;

  String get _initials {
    final words = classroom.title.split(RegExp(r'\s+')).where((w) => w.isNotEmpty && w[0].toUpperCase() != w[0].toLowerCase()).toList();
    if (words.isEmpty) return classroom.courseCode.isEmpty ? '?' : classroom.courseCode.substring(0, 1).toUpperCase();
    return words.take(2).map((w) => w[0].toUpperCase()).join();
  }

  @override
  Widget build(BuildContext context) {
    final c = classroom;
    final t = context.tt;
    final meta = [c.courseCode, if ((c.section ?? '').isNotEmpty) 'Section ${c.section}', c.teacherName]
        .where((e) => e.isNotEmpty)
        .join(' · ');
    return AppCard(
      padding: const EdgeInsets.all(18),
      onTap: () => context.push('/classroom/${c.id}'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(
            width: 48,
            height: 48,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: accent ? context.cs.primary : context.cs.primaryContainer,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Text(_initials,
                style: t.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800, color: accent ? context.cs.onPrimary : context.cs.primary)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(c.title, style: t.titleMedium?.copyWith(fontSize: 16, fontWeight: FontWeight.w700),
                  maxLines: 1, overflow: TextOverflow.ellipsis),
              const SizedBox(height: 2),
              Text(meta, style: t.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis),
            ]),
          ),
        ]),
        const SizedBox(height: 14),
        Row(children: [
          Icon(LucideIcons.users, size: 14, color: context.muted),
          const SizedBox(width: 6),
          Text('${c.memberCount} ${c.memberCount == 1 ? 'member' : 'members'}', style: t.bodySmall),
          const Spacer(),
          if ((c.department ?? '').isNotEmpty) Text(c.department!, style: t.bodySmall),
        ]),
      ]),
    );
  }
}
