import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/widgets.dart';
import '../../core/widgets/space_photo.dart';
import '../../data/models.dart';
import '../../data/providers.dart';
import '../clubs/club_list_screen.dart';

/// Join / request / joined button shared by the list and details screens.
class CommunityJoinButton extends ConsumerStatefulWidget {
  const CommunityJoinButton({super.key, required this.community, this.expand = false});
  final Community community;
  final bool expand;

  @override
  ConsumerState<CommunityJoinButton> createState() => _CommunityJoinButtonState();
}

class _CommunityJoinButtonState extends ConsumerState<CommunityJoinButton> {
  bool _busy = false;

  Future<void> _run(Future<void> Function() action, String done) async {
    setState(() => _busy = true);
    try {
      await action();
      ref.invalidate(communitiesProvider);
      ref.invalidate(communityProvider(widget.community.id));
      if (mounted) showSuccess(context, done);
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.community;
    final repo = ref.read(communityRepositoryProvider);
    Widget button;
    if (c.isMember) {
      button = OutlinedButton.icon(
        onPressed: _busy || c.myRole == 'owner'
            ? null
            : () async {
                final ok = await confirmDialog(context,
                    title: 'Leave ${c.name}?', message: 'You can join again later.', confirmLabel: 'Leave');
                if (ok) _run(() => repo.leave(c.id), 'You left ${c.name}');
              },
        icon: const Icon(LucideIcons.check, size: 16),
        label: Text(c.myRole == 'owner' ? 'Owner' : 'Joined'),
      );
    } else if (c.isPending) {
      button = OutlinedButton(
        onPressed: _busy ? null : () => _run(() => repo.leave(c.id), 'Request cancelled'),
        child: const Text('Requested · Cancel'),
      );
    } else {
      button = FilledButton(
        onPressed: _busy ? null : () => _run(() => repo.join(c), c.isPublic ? 'Welcome to ${c.name}!' : 'Request sent'),
        child: Text(c.isPublic ? 'Join group' : 'Request to join'),
      );
    }
    return widget.expand ? SizedBox(width: double.infinity, child: button) : button;
  }
}

class CommunityScreen extends ConsumerStatefulWidget {
  const CommunityScreen({super.key});

  @override
  ConsumerState<CommunityScreen> createState() => _CommunityScreenState();
}

class _CommunityScreenState extends ConsumerState<CommunityScreen> {
  int _tab = 0; // Discover, My groups, Public, Private, Requests
  String _query = '';

  /// false = Communities (default), true = Clubs.
  bool _clubs = false;

  /// Text in the header search bar; it searches whichever side is shown.
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }


  List<Community> _filter(List<Community> all) {
    var list = all;
    switch (_tab) {
      case 1:
        list = list.where((c) => c.isMember).toList();
      case 2:
        list = list.where((c) => c.isPublic).toList();
      case 3:
        list = list.where((c) => !c.isPublic).toList();
      case 4:
        list = list.where((c) => c.isPending).toList();
    }
    if (_query.isNotEmpty) {
      final q = _query.toLowerCase();
      list = list.where((c) => c.name.toLowerCase().contains(q) || c.description.toLowerCase().contains(q)).toList();
    }
    return list;
  }

  Future<void> _create() async {
    final id = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (_) => const _CreateCommunitySheet(),
    );
    if (id != null && mounted) {
      ref.invalidate(communitiesProvider);
      context.push('/group/$id');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      floatingActionButton: _clubs
          ? const CreateClubButton()
          : FloatingActionButton.extended(
              onPressed: _create,
              icon: const Icon(LucideIcons.plus),
              label: const Text('Create a community'),
            ),
      body: SafeArea(
        bottom: false,
        child: Column(children: [
          // Header: full search bar, always visible. Searches communities or clubs.
          Padding(
            padding: const EdgeInsets.fromLTRB(AppTheme.pagePadding, 10, AppTheme.pagePadding, 0),
            child: SearchField(
              controller: _search,
              hint: _clubs ? 'Search clubs or interests' : 'Search campus communities',
              onChanged: (v) => setState(() => _query = v.trim()),
            ),
          ),
          // Communities | Clubs toggle
          Padding(
            padding: const EdgeInsets.fromLTRB(AppTheme.pagePadding, 12, AppTheme.pagePadding, 0),
            child: SizedBox(
              width: double.infinity,
              child: SegmentedButton<bool>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(value: false, label: Text('Communities'), icon: Icon(LucideIcons.users, size: 18)),
                  ButtonSegment(value: true, label: Text('Clubs'), icon: Icon(LucideIcons.camera, size: 18)),
                ],
                selected: {_clubs},
                onSelectionChanged: (v) => setState(() => _clubs = v.first),
              ),
            ),
          ),
          Expanded(
            child: _clubs
                ? ClubsListView(topPadding: 14, query: _query)
                : RefreshIndicator(
        onRefresh: () => ref.refresh(communitiesProvider.future),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(AppTheme.pagePadding, 14, AppTheme.pagePadding, 96),
          children: [
            ChipBar(
              labels: const ['Discover', 'My groups', 'Public', 'Private', 'Requests'],
              selected: _tab,
              onSelected: (i) => setState(() => _tab = i),
            ),
            const SizedBox(height: 16),
            AsyncSection<List<Community>>(
              value: ref.watch(communitiesProvider),
              skeletons: 3,
              onRetry: () => ref.invalidate(communitiesProvider),
              builder: (all) {
                final list = _filter(all);
                if (list.isEmpty) {
                  return MessageBlock(_tab == 4 ? 'No pending requests.' : 'No communities here yet. Start one!',
                      icon: LucideIcons.users);
                }
                return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  if (_tab == 0) ...[Text('Suggested for you', style: context.tt.titleMedium), const SizedBox(height: 8)],
                  CardList(children: [for (final c in list) _CommunityCard(community: c)]),
                ]);
              },
            ),
          ],
        ),
      ),
          ),
        ]),
      ),
    );
  }
}

class _CommunityCard extends StatelessWidget {
  const _CommunityCard({required this.community});
  final Community community;

  @override
  Widget build(BuildContext context) {
    final c = community;
    return AppCard(
      onTap: () => context.push('/group/${c.id}'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          SpacePhoto(url: c.photoUrl, icon: c.isPublic ? LucideIcons.users : LucideIcons.lock, size: 52),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(c.name, style: context.tt.titleMedium),
              Text('${c.isPublic ? 'Public' : 'Private'} · ${plural(c.memberCount, 'member')}', style: context.tt.bodySmall),
            ]),
          ),
        ]),
        const SizedBox(height: 10),
        LinkText(c.description, style: context.tt.bodyMedium, maxLines: 2, overflow: TextOverflow.ellipsis),
        const SizedBox(height: 10),
        Wrap(spacing: 8, runSpacing: 6, children: [
          const StatusChip('Student-led'),
          if (c.isMember) const StatusChip('Member'),
        ]),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(
            child: OutlinedButton(
              onPressed: () => context.push('/group/${c.id}'),
              style: OutlinedButton.styleFrom(minimumSize: const Size(0, 42)),
              child: const Text('View'),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(child: CommunityJoinButton(community: c, expand: true)),
        ]),
      ]),
    );
  }
}

class _CreateCommunitySheet extends ConsumerStatefulWidget {
  const _CreateCommunitySheet();

  @override
  ConsumerState<_CreateCommunitySheet> createState() => _CreateCommunitySheetState();
}

class _CreateCommunitySheetState extends ConsumerState<_CreateCommunitySheet> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _desc = TextEditingController();
  bool _public = true;
  bool _loading = false;
  PickedPhoto? _photo;

  @override
  void dispose() {
    _name.dispose();
    _desc.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _loading = true);
    try {
      final repo = ref.read(communityRepositoryProvider);
      final id = await repo.create(name: _name.text, description: _desc.text, isPublic: _public);
      if (_photo != null) {
        try {
          await repo.uploadSpacePhoto('community', id, _photo!.bytes, _photo!.extension);
        } catch (_) {
          if (mounted) showError(context, 'Community created, but the photo could not be uploaded. Add it from the community page.');
        }
      }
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
              Text('Create a community', style: context.tt.titleLarge),
              const SizedBox(height: 16),
              SpacePhotoField(
                value: _photo,
                icon: _public ? LucideIcons.users : LucideIcons.lock,
                onChanged: (p) => setState(() => _photo = p),
              ),
              const SizedBox(height: 14),
              AppTextField(
                label: 'Name',
                controller: _name,
                hint: 'Peer Study Circle',
                validator: (v) => (v ?? '').trim().length < 3 ? 'Enter a name' : null,
              ),
              const SizedBox(height: 12),
              AppTextField(
                label: 'What is it about?',
                controller: _desc,
                maxLines: 3,
                validator: (v) => (v ?? '').trim().isEmpty ? 'Add a short description' : null,
              ),
              const SizedBox(height: 12),
              Wrap(spacing: 8, children: [
                TagChip('Public', icon: LucideIcons.globe, selected: _public, onTap: () => setState(() => _public = true)),
                TagChip('Private', icon: LucideIcons.lock, selected: !_public, onTap: () => setState(() => _public = false)),
              ]),
              const SizedBox(height: 8),
              Text(_public ? 'Anyone on campus can join.' : 'People request to join and you approve them.',
                  style: context.tt.bodySmall),
              const SizedBox(height: 16),
              PrimaryButton(label: 'Create community', loading: _loading, onPressed: _submit),
            ]),
          ),
        ),
      );
}
