import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/widgets.dart';
import '../../core/widgets/space_photo.dart';
import '../../data/models.dart';
import '../../data/providers.dart';

IconData clubIcon(String category) {
  final c = category.toLowerCase();
  if (c.contains('tech')) return LucideIcons.code2;
  if (c.contains('music')) return LucideIcons.music;
  if (c.contains('sport')) return LucideIcons.trophy;
  if (c.contains('art')) return LucideIcons.camera;
  return LucideIcons.sparkles;
}

/// Request / requested / member button for a club.
class ClubJoinButton extends ConsumerStatefulWidget {
  const ClubJoinButton({super.key, required this.club, this.expand = false});
  final Club club;
  final bool expand;

  @override
  ConsumerState<ClubJoinButton> createState() => _ClubJoinButtonState();
}

class _ClubJoinButtonState extends ConsumerState<ClubJoinButton> {
  bool _busy = false;

  Future<void> _run(Future<void> Function() action, String done) async {
    setState(() => _busy = true);
    try {
      await action();
      ref.invalidate(clubsProvider);
      ref.invalidate(clubProvider(widget.club.id));
      if (mounted) showSuccess(context, done);
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.club;
    final repo = ref.read(clubRepositoryProvider);
    final Widget b;
    if (c.awaitingApproval) {
      b = const OutlinedButton(onPressed: null, child: Text('Waiting for admin approval'));
    } else if (c.isMember) {
      b = OutlinedButton.icon(
        onPressed: _busy || c.myRole == 'president'
            ? null
            : () async {
                final ok = await confirmDialog(context, title: 'Leave ${c.name}?', message: 'You can request to join again later.', confirmLabel: 'Leave');
                if (ok) _run(() => repo.leave(c.id), 'You left ${c.name}');
              },
        icon: const Icon(LucideIcons.check, size: 16),
        label: Text(c.isOfficer ? roleLabel(c.myRole!) : 'Member'),
      );
    } else if (c.isPending) {
      b = OutlinedButton(onPressed: _busy ? null : () => _run(() => repo.leave(c.id), 'Request cancelled'), child: const Text('Requested · Cancel'));
    } else {
      b = FilledButton(
        onPressed: _busy ? null : () => _run(() => repo.requestJoin(c.id), 'Membership requested. Club officers will review it.'),
        child: const Text('Request membership'),
      );
    }
    return widget.expand ? SizedBox(width: double.infinity, child: b) : b;
  }
}

class ClubListScreen extends StatelessWidget {
  const ClubListScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: BrandAppBar(subtitle: 'Do more of what you love.', title: const Text('Campus clubs')),
        floatingActionButton: const CreateClubButton(),
        body: const ClubsListView(),
      );
}

/// Searchable list of all campus clubs. Used on the Clubs page and in the
/// Clubs side of the Community tab.
class ClubsListView extends ConsumerStatefulWidget {
  const ClubsListView({super.key, this.topPadding = 16, this.query});
  final double topPadding;

  /// When set, the list is filtered by this text and its own search bar is hidden
  /// (the Community tab provides the search).
  final String? query;

  @override
  ConsumerState<ClubsListView> createState() => _ClubsListViewState();
}

class _ClubsListViewState extends ConsumerState<ClubsListView> {
  int _tab = 0;
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final clubs = ref.watch(clubsProvider);
    final categories = {for (final c in clubs.valueOrNull ?? const <Club>[]) c.category}.toList()..sort();
    final labels = ['All clubs', 'My clubs', ...categories];

    List<Club> filter(List<Club> all) {
      var list = all;
      if (_tab == 1) list = list.where((c) => c.isMember).toList();
      if (_tab >= 2 && _tab - 2 < categories.length) list = list.where((c) => c.category == categories[_tab - 2]).toList();
      final text = widget.query ?? _query;
      if (text.isNotEmpty) {
        final q = text.toLowerCase();
        list = list.where((c) => c.name.toLowerCase().contains(q) || c.category.toLowerCase().contains(q)).toList();
      }
      return list;
    }

    return RefreshIndicator(
        onRefresh: () => ref.refresh(clubsProvider.future),
        child: ListView(
          padding: EdgeInsets.fromLTRB(AppTheme.pagePadding, widget.topPadding, AppTheme.pagePadding, 32),
          children: [
            if (widget.query == null) ...[
              SearchField(hint: 'Find a club or interest', onChanged: (v) => setState(() => _query = v.trim())),
              const SizedBox(height: 12),
            ],
            ChipBar(labels: labels, selected: _tab.clamp(0, labels.length - 1), onSelected: (i) => setState(() => _tab = i)),
            const SizedBox(height: 16),
            AsyncSection<List<Club>>(
              value: clubs,
              skeletons: 3,
              onRetry: () => ref.invalidate(clubsProvider),
              builder: (all) {
                final list = filter(all);
                if (list.isEmpty) return const MessageBlock('No clubs match.', icon: LucideIcons.camera);
                return CardList(children: [for (final c in list) _ClubCard(club: c)]);
              },
            ),
            Text(
              'Clubs are official university organisations with separate membership, announcements and events. '
              'Communities are informal interest groups.',
              style: context.tt.bodySmall,
              textAlign: TextAlign.center,
            ),
          ],
        ),
    );
  }
}

class _ClubCard extends StatelessWidget {
  const _ClubCard({required this.club});
  final Club club;

  @override
  Widget build(BuildContext context) {
    final c = club;
    return AppCard(
      onTap: () => context.push('/club/${c.id}'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          SpacePhoto(url: c.photoUrl, icon: clubIcon(c.category), size: 52),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(c.name, style: context.tt.titleMedium),
              Text('${c.category} · ${plural(c.memberCount, 'member')}', style: context.tt.bodySmall),
            ]),
          ),
        ]),
        if (c.nextEventTitle != null) ...[
          const SizedBox(height: 10),
          Row(children: [
            Icon(LucideIcons.calendarDays, size: 16, color: context.cs.primary),
            const SizedBox(width: 6),
            Expanded(
              child: Text('Next event: ${c.nextEventTitle} · ${eventLabel(c.nextEventAt!)}',
                  style: context.tt.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis),
            ),
          ]),
        ],
        const SizedBox(height: 10),
        Wrap(spacing: 8, runSpacing: 6, children: [
          c.awaitingApproval
              ? const StatusChip('Waiting for approval', color: AppColors.accent)
              : const StatusChip('Official club'),
          if (c.isMember) const StatusChip('Member'),
        ]),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(
            child: OutlinedButton(
              onPressed: () => context.push('/club/${c.id}'),
              style: OutlinedButton.styleFrom(minimumSize: const Size(0, 42)),
              child: const Text('View club'),
            ),
          ),
          if (!c.awaitingApproval) ...[
            const SizedBox(width: 10),
            Expanded(child: ClubJoinButton(club: c, expand: true)),
          ],
        ]),
      ]),
    );
  }
}


const kClubCategories = ['Tech', 'Arts & culture', 'Music', 'Sports', 'Academic', 'Social', 'Volunteering', 'Other'];

/// "Create a club" floating button. Opens the request form.
class CreateClubButton extends ConsumerWidget {
  const CreateClubButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => FloatingActionButton.extended(
        heroTag: 'create-club',
        onPressed: () async {
          final sent = await showModalBottomSheet<bool>(
            context: context,
            isScrollControlled: true,
            builder: (_) => const CreateClubSheet(),
          );
          if (sent == true) {
            ref.invalidate(clubsProvider);
            if (context.mounted) {
              showSuccess(context, 'Club request sent. An admin will review it soon.');
            }
          }
        },
        icon: const Icon(LucideIcons.plus),
        label: const Text('Create a club'),
      );
}

/// Form to request a new club. It goes to the admins for approval.
class CreateClubSheet extends ConsumerStatefulWidget {
  const CreateClubSheet({super.key});

  @override
  ConsumerState<CreateClubSheet> createState() => _CreateClubSheetState();
}

class _CreateClubSheetState extends ConsumerState<CreateClubSheet> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _about = TextEditingController();
  String _category = kClubCategories.first;
  bool _loading = false;
  PickedPhoto? _photo;

  @override
  void dispose() {
    _name.dispose();
    _about.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _loading = true);
    try {
      final repo = ref.read(clubRepositoryProvider);
      final id = await repo.requestClub(name: _name.text, category: _category, description: _about.text);
      if (_photo != null) {
        try {
          await repo.uploadSpacePhoto('club', id, _photo!.bytes, _photo!.extension);
        } catch (_) {
          if (mounted) showError(context, 'Request sent, but the photo could not be uploaded. Add it from the club page.');
        }
      }
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, MediaQuery.viewInsetsOf(context).bottom + 20),
      child: SingleChildScrollView(
        child: Form(
          key: _form,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text('Create a club', style: context.tt.titleLarge),
            const SizedBox(height: 4),
            Text('Campus admins review every new club before it appears for everyone. '
                'Once approved, you become its president.',
                style: context.tt.bodySmall),
            const SizedBox(height: 18),
            SpacePhotoField(value: _photo, icon: clubIcon(_category), onChanged: (p) => setState(() => _photo = p)),
            const SizedBox(height: 14),
            AppTextField(
              label: 'Club name',
              controller: _name,
              maxLength: 60,
              textInputAction: TextInputAction.next,
              validator: (v) => (v ?? '').trim().length < 3 ? 'Give your club a name (3+ characters)' : null,
            ),
            const SizedBox(height: 12),
            Text('Category', style: context.tt.labelMedium),
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final c in kClubCategories)
                TagChip(c, selected: _category == c, onTap: () => setState(() => _category = c)),
            ]),
            const SizedBox(height: 16),
            AppTextField(
              label: 'What is the club about?',
              controller: _about,
              maxLines: 4,
              hint: 'Goals, activities and who should join.',
              validator: (v) => (v ?? '').trim().length < 10 ? 'Add a short description (10+ characters)' : null,
            ),
            const SizedBox(height: 20),
            PrimaryButton(label: 'Send for approval', icon: LucideIcons.send, loading: _loading, onPressed: _submit),
          ]),
        ),
      ),
    );
  }
}
