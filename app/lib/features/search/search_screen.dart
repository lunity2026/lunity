import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../core/settings/app_settings.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/widgets.dart';
import '../../data/models.dart';
import '../../data/providers.dart';
import '../clubs/club_list_screen.dart';
import '../help/post_card.dart';
import '../network/person_card.dart';

const _recentKey = 'recent_searches';

/// Search campus: people, conversations and spaces, with filters and recent searches.
class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key});

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  final _controller = TextEditingController();
  Timer? _debounce;
  String _query = '';
  int _filter = 0; // All, People, Posts, Spaces

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  List<String> get _recent => ref.read(sharedPrefsProvider).getStringList(_recentKey) ?? const [];

  void _onChanged(String v) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () => setState(() => _query = v.trim()));
  }

  void _remember(String q) {
    if (q.length < 2) return;
    final list = [q, ..._recent.where((r) => r != q)].take(6).toList();
    ref.read(sharedPrefsProvider).setStringList(_recentKey, list);
  }

  void _use(String q) {
    _controller.text = q;
    setState(() => _query = q);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: BrandAppBar(
        subtitle: 'People, conversations and spaces',title: const Text('Search campus')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(AppTheme.pagePadding, 16, AppTheme.pagePadding, 32),
        children: [
          SearchField(
            hint: 'Search LUnity',
            controller: _controller,
            autofocus: true,
            onChanged: _onChanged,
            onSubmitted: (v) {
              _remember(v.trim());
              setState(() => _query = v.trim());
            },
          ),
          const SizedBox(height: 12),
          ChipBar(
            labels: const ['All', 'People', 'Posts', 'Spaces'],
            selected: _filter,
            onSelected: (i) => setState(() => _filter = i),
          ),
          const SizedBox(height: 16),
          if (_query.length < 2) _suggestions() else _results(),
        ],
      ),
    );
  }

  Widget _suggestions() {
    final recent = _recent;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (recent.isNotEmpty) ...[
        Row(children: [
          Expanded(child: Text('Recent searches', style: context.tt.titleMedium)),
          TextButton(
            onPressed: () {
              ref.read(sharedPrefsProvider).remove(_recentKey);
              setState(() {});
            },
            child: const Text('Clear'),
          ),
        ]),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final r in recent) TagChip(r, icon: LucideIcons.history, onTap: () => _use(r)),
        ]),
        const SizedBox(height: 20),
      ],
      Text('Try searching for', style: context.tt.titleMedium),
      const SizedBox(height: 8),
      Wrap(spacing: 8, runSpacing: 8, children: [
        for (final s in ['Data structures', 'Graph theory', 'Photography', 'Library', 'CSE 220'])
          TagChip(s, onTap: () => _use(s)),
      ]),
    ]);
  }

  Widget _results() {
    final value = ref.watch(searchProvider(_query));
    return AsyncSection<SearchResults>(
      value: value,
      skeletons: 4,
      onRetry: () => ref.invalidate(searchProvider(_query)),
      builder: (r) {
        final showPeople = _filter == 0 || _filter == 1;
        final showPosts = _filter == 0 || _filter == 2;
        final showSpaces = _filter == 0 || _filter == 3;
        final spaces = r.classrooms.length + r.communities.length + r.clubs.length;
        final count = (showPeople ? r.people.length : 0) + (showPosts ? r.posts.length : 0) + (showSpaces ? spaces : 0);
        if (count == 0) {
          return MessageBlock('No results for "$_query". Try a different word.', icon: LucideIcons.searchX);
        }
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${plural(count, 'result')} for "$_query"', style: context.tt.labelSmall),
          if (showSpaces && r.classrooms.isNotEmpty) ...[
            const SectionHeader('Classrooms'),
            CardList(gap: 10, children: [
              for (final c in r.classrooms)
                ResourceTile(
                  icon: LucideIcons.bookOpen,
                  title: '${c.courseCode} · ${c.title}',
                  subtitle: '${c.teacherName} · ${c.memberCount} members${c.isMember ? ' · You are a member' : ''}',
                  onTap: () {
                    _remember(_query);
                    context.push('/classroom/${c.id}');
                  },
                ),
            ]),
          ],
          if (showSpaces && (r.communities.isNotEmpty || r.clubs.isNotEmpty)) ...[
            const SectionHeader('Spaces'),
            CardList(gap: 10, children: [
              for (final c in r.communities)
                ResourceTile(
                  icon: LucideIcons.users,
                  title: c.name,
                  subtitle: '${c.isPublic ? 'Public' : 'Private'} community · ${plural(c.memberCount, 'member')}',
                  onTap: () => context.push('/group/${c.id}'),
                ),
              for (final c in r.clubs)
                ResourceTile(
                  icon: clubIcon(c.category),
                  title: c.name,
                  subtitle: 'Official club · ${c.category}',
                  onTap: () => context.push('/club/${c.id}'),
                ),
            ]),
          ],
          if (showPeople && r.people.isNotEmpty) ...[
            const SectionHeader('People'),
            CardList(children: [for (final p in r.people) PersonCard(person: p)]),
          ],
          if (showPosts && r.posts.isNotEmpty) ...[
            const SectionHeader('Conversations'),
            CardList(children: [for (final p in r.posts) PostCard(key: ValueKey(p.id), post: p, compact: true)]),
          ],
        ]);
      },
    );
  }
}
