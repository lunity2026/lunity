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
  const ClubDetailsScreen({super.key, required this.clubId, this.initialTab = 0});
  final String clubId;
  final int initialTab; // 2 = Members (opened from a join-request notification)

  Future<void> _invite(BuildContext context, Club c) => showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        builder: (_) => _InviteSheet(club: c),
      );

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
      initialIndex: initialTab,
      child: Scaffold(
        appBar: BrandAppBar(
          title: Text(c?.name ?? 'Club'),
          actions: [
            if (c != null && !c.awaitingApproval && (c.isOfficer || (me?.isAdmin ?? false)))
              IconButton(
                tooltip: 'Invite people',
                icon: const Icon(LucideIcons.userPlus),
                onPressed: () => _invite(context, c),
              ),
          ],
        ),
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
                      if (!c.isMember) _InviteBanner(club: c),
                      ClubJoinButton(club: c, expand: true),
                    ]),
                  ),
                ),
              ),
              const SliverToBoxAdapter(
                child: PillTabBar(
                  margin: EdgeInsets.fromLTRB(AppTheme.pagePadding, 0, AppTheme.pagePadding, 8),
                  tabs: [Tab(text: 'Events'), Tab(text: 'Posts'), Tab(text: 'Members')],
                ),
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
                          ref.invalidate(clubProvider(c.id));
                        } catch (e) {
                          if (context.mounted) showError(context, e);
                        }
                      }
                    : null,
                onDecline: c.isOfficer
                    ? (m) async {
                        try {
                          await ref.read(clubRepositoryProvider).decline(c.id, m.profile.id);
                          ref.invalidate(clubMembersProvider(c.id));
                          if (context.mounted) showSuccess(context, 'Request declined');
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


/// "You're invited" card with Accept / Decline, shown to the invited person.
class _InviteBanner extends ConsumerStatefulWidget {
  const _InviteBanner({required this.club});
  final Club club;

  @override
  ConsumerState<_InviteBanner> createState() => _InviteBannerState();
}

class _InviteBannerState extends ConsumerState<_InviteBanner> {
  bool _busy = false;

  Future<void> _answer(ClubInvite inv, bool accept) async {
    setState(() => _busy = true);
    try {
      await ref.read(clubRepositoryProvider).respondInvite(inv.id, accept);
      ref.invalidate(clubInviteProvider(widget.club.id));
      ref.invalidate(clubProvider(widget.club.id));
      ref.invalidate(clubMembersProvider(widget.club.id));
      ref.invalidate(clubsProvider);
      ref.invalidate(notificationsProvider);
      if (mounted) showSuccess(context, accept ? 'Welcome to ${widget.club.name}!' : 'Invitation declined');
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final inv = ref.watch(clubInviteProvider(widget.club.id)).valueOrNull;
    if (inv == null) return const SizedBox.shrink();
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: context.cs.primaryContainer.withValues(alpha: context.isDark ? 1 : 0.6),
        borderRadius: BorderRadius.circular(AppTheme.radiusMd),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(LucideIcons.mailOpen, size: 18, color: context.cs.primary),
          const SizedBox(width: 8),
          Expanded(
            child: Text('${inv.invitedByName ?? 'A club officer'} invited you to join',
                style: context.tt.titleSmall),
          ),
        ]),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(
            child: OutlinedButton(
              onPressed: _busy ? null : () => _answer(inv, false),
              style: OutlinedButton.styleFrom(minimumSize: const Size(0, 42)),
              child: const Text('Decline'),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: FilledButton(
              onPressed: _busy ? null : () => _answer(inv, true),
              style: FilledButton.styleFrom(minimumSize: const Size(0, 42)),
              child: const Text('Accept'),
            ),
          ),
        ]),
      ]),
    );
  }
}

/// Officers: search people and send club invitations.
class _InviteSheet extends ConsumerStatefulWidget {
  const _InviteSheet({required this.club});
  final Club club;

  @override
  ConsumerState<_InviteSheet> createState() => _InviteSheetState();
}

class _InviteSheetState extends ConsumerState<_InviteSheet> {
  String _query = '';
  List<Profile> _results = const [];
  bool _loading = false;
  final Set<String> _sent = {};
  final Set<String> _sending = {};

  Future<void> _search(String q) async {
    setState(() => _query = q.trim());
    if (_query.length < 2) {
      setState(() => _results = const []);
      return;
    }
    setState(() => _loading = true);
    try {
      final r = await ref.read(profileRepositoryProvider).people(query: _query, limit: 20);
      if (mounted && q.trim() == _query) setState(() => _results = r);
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _invite(Profile p) async {
    setState(() => _sending.add(p.id));
    try {
      await ref.read(clubRepositoryProvider).invite(widget.club.id, p.id);
      if (mounted) setState(() => _sent.add(p.id));
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _sending.remove(p.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final members = {
      for (final m in ref.watch(clubMembersProvider(widget.club.id)).valueOrNull ?? const <SpaceMember>[])
        if (m.status == 'active') m.profile.id
    };
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, MediaQuery.viewInsetsOf(context).bottom + 20),
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.7,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Invite to ${widget.club.name}', style: context.tt.titleLarge),
          const SizedBox(height: 4),
          Text('They get a notification and can accept or decline.', style: context.tt.bodySmall),
          const SizedBox(height: 14),
          SearchField(hint: 'Search by name or department', autofocus: true, onChanged: _search),
          const SizedBox(height: 10),
          if (_loading) const LinearProgressIndicator(minHeight: 2),
          Expanded(
            child: _query.length < 2
                ? Center(child: Text('Type at least 2 letters to search.', style: context.tt.bodySmall))
                : (_results.isEmpty && !_loading)
                    ? Center(child: Text('No one found.', style: context.tt.bodySmall))
                    : ListView(children: [
                        for (final p in _results)
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: InitialsAvatar(name: p.fullName, imageUrl: p.avatarUrl),
                            title: Text(p.fullName, style: context.tt.titleSmall),
                            subtitle: Text(p.designation ?? p.meta, maxLines: 1, overflow: TextOverflow.ellipsis),
                            trailing: members.contains(p.id)
                                ? const StatusChip('Member')
                                : _sent.contains(p.id)
                                    ? const StatusChip('Invited')
                                    : FilledButton(
                                        onPressed: _sending.contains(p.id) ? null : () => _invite(p),
                                        style: FilledButton.styleFrom(
                                            minimumSize: const Size(0, 36),
                                            padding: const EdgeInsets.symmetric(horizontal: 14)),
                                        child: const Text('Invite'),
                                      ),
                          ),
                      ]),
          ),
        ]),
      ),
    );
  }
}
