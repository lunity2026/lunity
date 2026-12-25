import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/widgets.dart';
import '../../data/models.dart';
import '../../data/providers.dart';
import 'person_card.dart';

final _followersOfMeProvider = FutureProvider.autoDispose<List<Profile>>((ref) {
  final uid = ref.watch(currentUserIdProvider);
  return ref.watch(profileRepositoryProvider).followers(uid);
});
final _followingOfMeProvider = FutureProvider.autoDispose<List<Profile>>((ref) {
  ref.watch(followingIdsProvider);
  final uid = ref.watch(currentUserIdProvider);
  return ref.watch(profileRepositoryProvider).following(uid);
});

class NetworkScreen extends ConsumerStatefulWidget {
  const NetworkScreen({super.key});

  @override
  ConsumerState<NetworkScreen> createState() => _NetworkScreenState();
}

class _NetworkScreenState extends ConsumerState<NetworkScreen> {
  int _tab = 0; // Discover, Following, Followers
  int _filter = 0; // For you, My department, Teachers, Staff
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(currentProfileProvider).valueOrNull;

    Widget list(AsyncValue<List<Profile>> value, {required String empty}) => AsyncSection<List<Profile>>(
          value: value,
          skeletons: 4,
          builder: (all) {
            var people = all;
            if (_query.isNotEmpty) {
              final q = _query.toLowerCase();
              people = people
                  .where((p) => p.fullName.toLowerCase().contains(q) || (p.department ?? '').toLowerCase().contains(q))
                  .toList();
            }
            if (people.isEmpty) return MessageBlock(empty, icon: LucideIcons.users);
            return CardList(children: [for (final p in people) PersonCard(person: p)]);
          },
        );

    Widget discover() {
      final role = switch (_filter) { 2 => 'teacher', 3 => 'staff', _ => null };
      final value = ref.watch(peopleProvider(role));
      final following = ref.watch(followingIdsProvider).valueOrNull ?? const <String>{};
      // "For you": people you don't follow yet, same department first.
      final dept = me?.department;
      final filtered = value.whenData((all) {
        var l = all;
        if (_filter == 0) l = l.where((p) => !following.contains(p.id)).toList();
        if (_filter == 1) l = l.where((p) => dept != null && p.department == dept).toList();
        if (dept != null) {
          l = [...l]..sort((a, b) => (b.department == dept ? 1 : 0).compareTo(a.department == dept ? 1 : 0));
        }
        return l;
      });
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('People you may know', style: context.tt.titleMedium),
        const SizedBox(height: 8),
        list(filtered, empty: 'No one new to suggest right now.'),
      ]);
    }

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(peopleProvider);
          ref.invalidate(followingIdsProvider);
          ref.invalidate(_followersOfMeProvider);
        },
        child: ListView(
          padding: const EdgeInsets.fromLTRB(AppTheme.pagePadding, 16, AppTheme.pagePadding, 32),
          children: [
            PageHeader(title: 'Network', actions: [
              RoundIconButton(
                icon: LucideIcons.building2,
                tooltip: 'Department info',
                onTap: () => context.push('/directory'),
              ),
            ]),
            const SizedBox(height: 16),
            SearchField(hint: 'Find students, teachers & staff', onChanged: (v) => setState(() => _query = v.trim())),
            const SizedBox(height: 12),
            PillSwitch(labels: const ['Discover', 'Following', 'Followers'], selected: _tab, onChanged: (i) => setState(() => _tab = i)),
            const SizedBox(height: 12),
            if (_tab == 0) ...[
              const SizedBox(height: 4),
              discover(),
            ],
            if (_tab == 1) list(ref.watch(_followingOfMeProvider), empty: 'You are not following anyone yet.'),
            if (_tab == 2) list(ref.watch(_followersOfMeProvider), empty: 'No followers yet.'),
            const SizedBox(height: 12),
            Text('Following someone adds their public posts to your feed. You can unfollow from their profile.',
                style: context.tt.bodySmall, textAlign: TextAlign.center),
          ],
        ),
      ),
      ),
    );
  }
}
