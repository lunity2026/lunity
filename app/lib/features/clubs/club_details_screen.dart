import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/widgets.dart';
import '../../core/widgets/space_photo.dart';
import '../../data/models.dart';
import '../../data/providers.dart';
import '../help/help_feed_screen.dart';
import '../help/post_card.dart';
import '../network/member_list.dart';
import 'club_list_screen.dart';

class ClubDetailsScreen extends ConsumerWidget {
  const ClubDetailsScreen({super.key, required this.clubId});
  final String clubId;

  Future<void> _newEvent(BuildContext context, WidgetRef ref) async {
    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _EventSheet(clubId: clubId),
    );
    if (ok == true) {
      ref.invalidate(clubEventsProvider(clubId));
      ref.invalidate(clubsProvider);
    }
  }

  Future<void> _newPost(BuildContext context, WidgetRef ref) async {
    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => ComposePostSheet(spaceType: 'club', spaceId: clubId, heading: 'Club post'),
    );
    if (ok == true) ref.invalidate(spacePostsProvider(('club', clubId)));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final club = ref.watch(clubProvider(clubId));
    final c = club.valueOrNull;
    final me = ref.watch(currentProfileProvider).valueOrNull;

    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: BrandAppBar(title: Text(c?.name ?? 'Club')),
        floatingActionButton: c == null || !c.isMember
            ? null
            : FloatingActionButton.extended(
                onPressed: () => c.isOfficer ? _newEvent(context, ref) : _newPost(context, ref),
                icon: Icon(c.isOfficer ? LucideIcons.calendarPlus : LucideIcons.pencil),
                label: Text(c.isOfficer ? 'New event' : 'Share a post'),
              ),
        body: AsyncSection<Club>(
          value: club,
          skeletons: 4,
          onRetry: () => ref.invalidate(clubProvider(clubId)),
          builder: (c) => NestedScrollView(
            headerSliverBuilder: (_, __) => [
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(AppTheme.pagePadding, 16, AppTheme.pagePadding, 12),
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: headerCardDecoration(context),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        EditableSpacePhoto(
                          url: c.photoUrl,
                          icon: clubIcon(c.category),
                          canEdit: c.isOfficer ||
                              (me?.isAdmin ?? false) ||
                              (c.awaitingApproval && me != null && c.createdById == me.id),
                          onUpload: (p) async {
                            await ref.read(clubRepositoryProvider).uploadSpacePhoto('club', c.id, p.bytes, p.extension);
                            ref.invalidate(clubProvider(c.id));
                            ref.invalidate(clubsProvider);
                          },
                          onRemove: () async {
                            await ref.read(clubRepositoryProvider).clearSpacePhoto('club', c.id);
                            ref.invalidate(clubProvider(c.id));
                            ref.invalidate(clubsProvider);
                          },
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text('Official Leading University club', style: context.tt.labelSmall),
                            Text(c.name, style: context.tt.titleLarge),
                          ]),
                        ),
                      ]),
                      const SizedBox(height: 10),
                      LinkText(c.description, style: context.tt.bodyMedium),
                      const SizedBox(height: 10),
                      Wrap(spacing: 8, children: [
                        StatusChip(plural(c.memberCount, 'member')),
                        StatusChip(c.category),
                        if (c.isMember) const StatusChip('Membership · Active'),
                      ]),
                      const SizedBox(height: 12),
                      ClubJoinButton(club: c, expand: true),
                    ]),
                  ),
                ),
              ),
              const SliverToBoxAdapter(
                child: TabBar(tabs: [Tab(text: 'Events'), Tab(text: 'Posts'), Tab(text: 'Members')]),
              ),
            ],
            body: TabBarView(children: [
              _EventsTab(clubId: c.id, isMember: c.isMember),
              _ClubPosts(clubId: c.id, isMember: c.isMember),
              MemberList(
                value: ref.watch(clubMembersProvider(c.id)),
                onApprove: c.isOfficer
                    ? (m) async {
                        try {
                          await ref.read(clubRepositoryProvider).approve(c.id, m.profile.id);
                          ref.invalidate(clubMembersProvider(c.id));
                        } catch (e) {
                          if (context.mounted) showError(context, e);
                        }
                      }
                    : null,
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

class _EventsTab extends ConsumerWidget {
  const _EventsTab({required this.clubId, required this.isMember});
  final String clubId;

  /// Everyone can see events; only members can join them.
  final bool isMember;

  @override
  Widget build(BuildContext context, WidgetRef ref) => RefreshIndicator(
        onRefresh: () => ref.refresh(clubEventsProvider(clubId).future),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(AppTheme.pagePadding, 16, AppTheme.pagePadding, 96),
          children: [
            AsyncSection<List<ClubEvent>>(
              value: ref.watch(clubEventsProvider(clubId)),
              onRetry: () => ref.invalidate(clubEventsProvider(clubId)),
              builder: (events) => events.isEmpty
                  ? const MessageBlock('No upcoming events.', icon: LucideIcons.calendarX)
                  : CardList(children: [for (final e in events) EventCard(event: e, canJoin: isMember)]),
            ),
          ],
        ),
      );
}

/// Event card with live RSVP (optimistic: the count updates instantly).
class EventCard extends ConsumerStatefulWidget {
  const EventCard({super.key, required this.event, this.canJoin = true});
  final ClubEvent event;

  /// False for non-members: the event is shown but cannot be joined.
  final bool canJoin;

  @override
  ConsumerState<EventCard> createState() => _EventCardState();
}

class _EventCardState extends ConsumerState<EventCard> {
  late ClubEvent _e = widget.event;

  Future<void> _toggle() async {
    final before = _e;
    final going = !_e.going;
    setState(() => _e = _e.copyWith(going: going, attendees: _e.attendees + (going ? 1 : -1)));
    try {
      await ref.read(clubRepositoryProvider).rsvp(_e.id, going);
      ref.invalidate(myUpcomingEventsProvider);
      if (mounted && going) showSuccess(context, "You're going to ${_e.title}");
    } catch (e) {
      if (mounted) {
        setState(() => _e = before);
        showError(context, e);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final e = _e;
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(
            width: 52,
            padding: const EdgeInsets.symmetric(vertical: 6),
            decoration: BoxDecoration(color: context.cs.primaryContainer, borderRadius: BorderRadius.circular(12)),
            child: Column(children: [
              Text(MaterialLocalizations.of(context).formatShortMonthDay(e.startsAt.toLocal()).split(' ').first.toUpperCase(),
                  style: context.tt.labelSmall?.copyWith(color: context.cs.primary)),
              Text('${e.startsAt.toLocal().day}', style: context.tt.titleLarge?.copyWith(color: context.cs.primary)),
            ]),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(e.title, style: context.tt.titleMedium),
              Text(eventRange(e.startsAt, e.endsAt), style: context.tt.bodySmall),
              if (e.location.isNotEmpty)
                Row(children: [
                  Icon(LucideIcons.mapPin, size: 13, color: context.muted),
                  const SizedBox(width: 4),
                  Expanded(child: Text('${e.location} · ${e.attendees} attending', style: context.tt.bodySmall)),
                ]),
            ]),
          ),
        ]),
        if (e.description.isNotEmpty) ...[
          const SizedBox(height: 10),
          LinkText(e.description, style: context.tt.bodyMedium),
        ],
        const SizedBox(height: 12),
        if (widget.canJoin)
          SizedBox(
            width: double.infinity,
            child: e.going
                ? OutlinedButton.icon(onPressed: _toggle, icon: const Icon(LucideIcons.check, size: 16), label: const Text("You're going ✓"))
                : FilledButton.icon(onPressed: _toggle, icon: const Icon(LucideIcons.calendarCheck, size: 16), label: const Text('Join event')),
          )
        else
          Row(children: [
            Icon(LucideIcons.lock, size: 14, color: context.muted),
            const SizedBox(width: 6),
            Expanded(child: Text('Club members can join this event.', style: context.tt.bodySmall)),
          ]),
      ]),
    );
  }
}

class _ClubPosts extends ConsumerWidget {
  const _ClubPosts({required this.clubId, required this.isMember});
  final String clubId;
  final bool isMember;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final key = ('club', clubId);
    if (!isMember) {
      return const Padding(
        padding: EdgeInsets.fromLTRB(AppTheme.pagePadding, 16, AppTheme.pagePadding, 96),
        child: MessageBlock('Club posts are for members. Request membership to see them.',
            title: 'Members only', icon: LucideIcons.lock),
      );
    }
    return RefreshIndicator(
      onRefresh: () => ref.refresh(spacePostsProvider(key).future),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(AppTheme.pagePadding, 16, AppTheme.pagePadding, 96),
        children: [
          AsyncSection<List<HelpPost>>(
            value: ref.watch(spacePostsProvider(key)),
            onRetry: () => ref.invalidate(spacePostsProvider(key)),
            builder: (posts) => posts.isEmpty
                ? const MessageBlock('Club announcements and member posts appear here. Members only.',
                    icon: LucideIcons.megaphone)
                : CardList(children: [for (final p in posts) PostCard(key: ValueKey(p.id), post: p)]),
          ),
        ],
      ),
    );
  }
}

class _EventSheet extends ConsumerStatefulWidget {
  const _EventSheet({required this.clubId});
  final String clubId;

  @override
  ConsumerState<_EventSheet> createState() => _EventSheetState();
}

class _EventSheetState extends ConsumerState<_EventSheet> {
  final _form = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _desc = TextEditingController();
  final _location = TextEditingController();
  DateTime _when = DateTime.now().add(const Duration(days: 3));
  bool _loading = false;

  @override
  void dispose() {
    for (final c in [_title, _desc, _location]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pick() async {
    final d = await showDatePicker(
      context: context,
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 365)),
      initialDate: _when,
    );
    if (d == null || !mounted) return;
    final t = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(_when));
    if (t == null) return;
    setState(() => _when = DateTime(d.year, d.month, d.day, t.hour, t.minute));
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _loading = true);
    try {
      await ref.read(clubRepositoryProvider).createEvent(widget.clubId,
          title: _title.text, description: _desc.text, location: _location.text, startsAt: _when);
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
              Text('New club event', style: context.tt.titleLarge),
              const SizedBox(height: 16),
              AppTextField(label: 'Title', controller: _title, validator: (v) => (v ?? '').trim().length < 3 ? 'Add a title' : null),
              const SizedBox(height: 12),
              AppTextField(label: 'Location', controller: _location, hint: 'Library steps'),
              const SizedBox(height: 12),
              AppTextField(label: 'Description', controller: _desc, maxLines: 3),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: _pick,
                icon: const Icon(LucideIcons.clock, size: 16),
                label: Text(eventLabel(_when)),
              ),
              const SizedBox(height: 16),
              PrimaryButton(label: 'Create event', loading: _loading, onPressed: _submit),
            ]),
          ),
        ),
      );
}
