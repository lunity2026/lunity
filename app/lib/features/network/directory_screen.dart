import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/widgets.dart';
import '../../data/models.dart';
import '../../data/providers.dart';

/// Departments shown under Teachers and Staff. Each short name also matches the
/// longer names people may have saved on their profile.
const kDepartments = <(String, List<String>)>[
  ('CSE', ['cse', 'computer science', 'computer science & engineering', 'computer science and engineering']),
  ('EEE', ['eee', 'electrical', 'electrical & electronic engineering', 'electrical and electronic engineering']),
  ('Civil', ['civil', 'civil engineering']),
  ('Law', ['law', 'llb']),
  ('Architecture', ['architecture']),
  ('English', ['english']),
  ('TOHM', ['tohm', 'tourism', 'tourism & hospitality management', 'tourism and hospitality management']),
  ('Business', ['business', 'bba', 'business administration']),
  ('Public Health', ['public health']),
  ('Islamic Studies', ['islamic studies']),
  ('Bangla', ['bangla', 'bengali']),
];

/// Index in [kDepartments] for a saved department name, or null.
int? departmentIndex(String? name) {
  final n = (name ?? '').trim().toLowerCase();
  if (n.isEmpty) return null;
  for (var i = 0; i < kDepartments.length; i++) {
    if (kDepartments[i].$2.contains(n)) return i;
  }
  for (var i = 0; i < kDepartments.length; i++) {
    if (kDepartments[i].$2.any((a) => a.length > 3 && n.contains(a))) return i;
  }
  return null;
}

/// Verified people, reliable contacts: teachers and staff, A–Z.
class DirectoryScreen extends ConsumerStatefulWidget {
  const DirectoryScreen({super.key});

  @override
  ConsumerState<DirectoryScreen> createState() => _DirectoryScreenState();
}

class _DirectoryScreenState extends ConsumerState<DirectoryScreen> {
  /// 0 = Teachers, 1 = Staff.
  int _role = 0;

  /// Department picked in the sub-list; null = the user's own department (or CSE).
  int? _dept;
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final value = ref.watch(peopleProvider(null));
    final myDept = ref.watch(currentProfileProvider).valueOrNull?.department;
    final deptIdx = _dept ?? departmentIndex(myDept) ?? 0;

    List<Profile> filter(List<Profile> list) {
      var l = list.where((p) => p.role != 'student').toList();
      l = l.where((p) => p.role == (_role == 0 ? 'teacher' : 'staff')).toList();
      l = l.where((p) => departmentIndex(p.department) == deptIdx).toList();
      if (_query.isNotEmpty) {
        final q = _query.toLowerCase();
        l = l.where((p) => p.fullName.toLowerCase().contains(q) || (p.department ?? '').toLowerCase().contains(q)).toList();
      }
      return l..sort((a, b) => a.fullName.compareTo(b.fullName));
    }

    return Scaffold(
      appBar: BrandAppBar(
        title: const Text('Department Info')),
      body: RefreshIndicator(
        onRefresh: () => ref.refresh(peopleProvider(null).future),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(AppTheme.pagePadding, 16, AppTheme.pagePadding, 32),
          children: [
            SearchField(hint: 'Search by name or department', onChanged: (v) => setState(() => _query = v.trim())),
            const SizedBox(height: 12),
            ChipBar(
              labels: const ['Teachers', 'Staff'],
              selected: _role,
              onSelected: (i) => setState(() => _role = i),
            ),
            const SizedBox(height: 10),
            ChipBar(
              labels: [for (final d in kDepartments) d.$1],
              selected: deptIdx,
              onSelected: (i) => setState(() => _dept = i),
            ),
            const SizedBox(height: 16),
            AsyncSection<List<Profile>>(
              value: value,
              skeletons: 5,
              onRetry: () => ref.invalidate(peopleProvider(null)),
              builder: (list) {
                final people = filter(list);
                if (people.isEmpty) {
                  return MessageBlock(
                      'No ${_role == 0 ? 'teachers' : 'staff'} in ${kDepartments[deptIdx].$1} yet.',
                      icon: LucideIcons.users);
                }
                return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Directory · ${people.length} people · A–Z', style: context.tt.labelSmall),
                  const SizedBox(height: 8),
                  CardList(gap: 8, children: [
                    for (final p in people)
                      AppCard(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                        onTap: () => context.push('/profile/${p.id}'),
                        child: ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: InitialsAvatar(name: p.fullName, imageUrl: p.avatarUrl),
                          title: Text(p.fullName, style: context.tt.titleMedium),
                          subtitle: Text('${p.designation ?? p.meta}\n${p.email}', style: context.tt.bodySmall),
                          isThreeLine: true,
                        ),
                      ),
                  ]),
                ]);
              },
            ),
          ],
        ),
      ),
    );
  }
}
