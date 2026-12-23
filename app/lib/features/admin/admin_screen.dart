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

/// Campus overview for admins. Every action is recorded in the audit log.
class AdminScreen extends ConsumerWidget {
  const AdminScreen({super.key});

  void _refresh(WidgetRef ref) {
    ref.invalidate(adminStatsProvider);
    ref.invalidate(roleRequestsProvider);
    ref.invalidate(reportsProvider);
    ref.invalidate(auditProvider);
  }

  Future<void> _announce(BuildContext context, WidgetRef ref) async {
    final ok = await showModalBottomSheet<bool>(context: context, isScrollControlled: true, builder: (_) => const _AnnounceSheet());
    if (ok == true) {
      ref.invalidate(campusUpdatesProvider);
      if (context.mounted) showSuccess(context, 'Announcement published to the whole campus');
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(currentProfileProvider).valueOrNull;
    if (me != null && !me.isAdmin && !me.isStaff) {
      return Scaffold(
        appBar: BrandAppBar(title: const Text('Admin')),
        body: const MessageBlock('Admin accounts are invitation-only.', icon: LucideIcons.lock),
      );
    }
    final wide = MediaQuery.sizeOf(context).width >= 1000;
    final isAdmin = me?.isAdmin ?? false;

    final left = <Widget>[
      _Stats(value: ref.watch(adminStatsProvider)),
      if (isAdmin) ...[
        const SectionHeader('Verification queue'),
        _RoleQueue(value: ref.watch(roleRequestsProvider)),
        const SectionHeader('Club requests'),
        _ClubQueue(value: ref.watch(clubRequestsProvider)),
        const SectionHeader('Campus safety reports'),
        _Reports(value: ref.watch(reportsProvider)),
      ],
    ];
    final right = <Widget>[
      const SectionHeader('Campus management'),
      ResourceTile(
        icon: LucideIcons.megaphone,
        title: 'Campus announcements',
        subtitle: 'Publish institution-wide updates',
        onTap: () => _announce(context, ref),
      ),
      const SizedBox(height: 10),
      const ResourceTile(icon: LucideIcons.users, title: 'Members & permissions', subtitle: 'Students, teachers, staff and admins'),
      const SizedBox(height: 10),
      const ResourceTile(icon: LucideIcons.layoutGrid, title: 'Spaces & clubs', subtitle: 'Classrooms, communities and official clubs'),
      if (isAdmin) ...[
        const SectionHeader('Recent audit activity'),
        AsyncSection<List<AuditEntry>>(
          value: ref.watch(auditProvider),
          builder: (items) => items.isEmpty
              ? const MessageBlock('No admin activity yet.')
              : Card(
                  child: Column(children: [
                    for (final a in items)
                      ListTile(
                        leading: const Icon(LucideIcons.history, size: 18),
                        title: Text(a.label, style: context.tt.bodyMedium),
                        subtitle: Text(timeAgo(a.createdAt)),
                      ),
                  ]),
                ),
        ),
      ],
    ];

    return Scaffold(
      appBar: BrandAppBar(
        title: const Text('Campus overview'),
        actions: [IconButton(onPressed: () => _refresh(ref), icon: const Icon(LucideIcons.refreshCw))],
      ),
      body: RefreshIndicator(
        onRefresh: () async => _refresh(ref),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(AppTheme.pagePadding, 16, AppTheme.pagePadding, 32),
          children: [
            Row(children: [
              InitialsAvatar(name: me?.fullName ?? 'Admin', imageUrl: me?.avatarUrl),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${isAdmin ? 'Admin' : 'Staff'} · ${me?.fullName ?? ''}', style: context.tt.titleMedium),
                  Text('Leading University · Admin workspace', style: context.tt.bodySmall),
                ]),
              ),
            ]),
            const SizedBox(height: 8),
            Row(children: [
              Icon(LucideIcons.fileClock, size: 14, color: context.muted),
              const SizedBox(width: 6),
              Text('Your actions are recorded in the audit log.', style: context.tt.bodySmall),
            ]),
            const SizedBox(height: 16),
            if (wide)
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(flex: 3, child: Column(children: left)),
                const SizedBox(width: 24),
                Expanded(flex: 2, child: Column(children: right)),
              ])
            else ...[
              ...left,
              ...right,
            ],
          ],
        ),
      ),
    );
  }
}

class _Stats extends StatelessWidget {
  const _Stats({required this.value});
  final AsyncValue<AdminStats> value;

  @override
  Widget build(BuildContext context) {
    final s = value.valueOrNull;
    Widget tile(IconData icon, String label, int? n, String hint, {bool alert = false}) => Expanded(
          child: AppCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(icon, size: 18, color: alert ? context.cs.error : context.cs.primary),
              const SizedBox(height: 8),
              TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: (n ?? 0).toDouble()),
                duration: const Duration(milliseconds: 700),
                builder: (_, v, __) => Text(n == null ? '–' : '${v.round()}', style: context.tt.headlineSmall),
              ),
              Text(label, style: context.tt.labelMedium),
              Text(hint, style: context.tt.labelSmall),
            ]),
          ),
        );
    return Column(children: [
      Row(children: [
        tile(LucideIcons.users, 'Verified members', s?.members, 'Campus wide'),
        const SizedBox(width: 10),
        tile(LucideIcons.userCheck, 'Pending approvals', s?.pending, 'Teachers & staff', alert: (s?.pending ?? 0) > 0),
      ]),
      const SizedBox(height: 10),
      Row(children: [
        tile(LucideIcons.flag, 'Open reports', s?.openReports, 'Action needed', alert: (s?.openReports ?? 0) > 0),
        const SizedBox(width: 10),
        tile(LucideIcons.layoutGrid, 'Active spaces', s?.spaces, 'Classes, groups, clubs'),
      ]),
    ]);
  }
}

class _RoleQueue extends ConsumerWidget {
  const _RoleQueue({required this.value});
  final AsyncValue<List<RoleRequest>> value;

  Future<void> _review(BuildContext context, WidgetRef ref, RoleRequest r, bool approve) async {
    if (!approve) {
      final ok = await confirmDialog(context,
          title: 'Decline ${r.name}?', message: 'They stay a student and get a notification.', confirmLabel: 'Decline', destructive: true);
      if (!ok) return;
    }
    try {
      await ref.read(adminRepositoryProvider).review(r.id, approve);
      ref.invalidate(roleRequestsProvider);
      ref.invalidate(adminStatsProvider);
      ref.invalidate(auditProvider);
      if (context.mounted) showSuccess(context, approve ? '${r.name} is now a ${r.requestedRole}' : 'Request declined');
    } catch (e) {
      if (context.mounted) showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) => AsyncSection<List<RoleRequest>>(
        value: value,
        builder: (list) => list.isEmpty
            ? const MessageBlock('No role requests waiting.', icon: LucideIcons.userCheck)
            : CardList(gap: 10, children: [
                for (final r in list)
                  AppCard(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        InitialsAvatar(name: r.name),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(r.name, style: context.tt.titleMedium),
                            Text(
                              '${roleLabel(r.requestedRole)} · ${r.department ?? '–'} · ID ${r.universityId ?? '–'}',
                              style: context.tt.bodySmall,
                            ),
                          ]),
                        ),
                        StatusChip(timeAgo(r.createdAt)),
                      ]),
                      const SizedBox(height: 6),
                      Text('${r.email ?? ''} · Email verified', style: context.tt.bodySmall),
                      const SizedBox(height: 10),
                      Row(children: [
                        Expanded(child: FilledButton(onPressed: () => _review(context, ref, r, true), child: const Text('Approve'))),
                        const SizedBox(width: 10),
                        Expanded(child: OutlinedButton(onPressed: () => _review(context, ref, r, false), child: const Text('Decline'))),
                      ]),
                    ]),
                  ),
              ]),
      );
}

class _Reports extends ConsumerWidget {
  const _Reports({required this.value});
  final AsyncValue<List<Report>> value;

  void _refresh(WidgetRef ref) {
    ref.invalidate(reportsProvider);
    ref.invalidate(adminStatsProvider);
    ref.invalidate(auditProvider);
  }

  Future<void> _dismiss(BuildContext context, WidgetRef ref, Report r) async {
    try {
      await ref.read(adminRepositoryProvider).setReportStatus(r.id, 'dismissed');
      _refresh(ref);
      if (context.mounted) showSuccess(context, 'Report dismissed');
    } catch (e) {
      if (context.mounted) showError(context, e);
    }
  }

  /// Resolve → Send warning: the reported account gets the message as a notification.
  Future<void> _warn(BuildContext context, WidgetRef ref, Report r) async {
    final who = r.offenderName ?? 'the reported account';
    final msg = await _askMessage(
      context,
      title: 'Warn $who',
      hint: 'Explain what was wrong and what happens if it continues.',
      initial: 'Your ${r.targetType} was reported for "${r.reason}". '
          'Please follow the LUnity community rules. Repeated reports can lead to your account being removed.',
      action: 'Send warning',
    );
    if (msg == null) return;
    try {
      await ref.read(adminRepositoryProvider).warnReported(r.id, msg);
      _refresh(ref);
      if (context.mounted) showSuccess(context, 'Warning sent to $who');
    } catch (e) {
      if (context.mounted) showError(context, e);
    }
  }

  /// Resolve → Delete account: permanent; the reporter is told the account was removed.
  Future<void> _delete(BuildContext context, WidgetRef ref, Report r) async {
    final who = r.offenderName ?? 'this account';
    final ok = await confirmDialog(context,
        title: 'Delete $who?',
        message: 'This permanently deletes the account and everything it posted: posts, replies, messages, '
            'and any communities or classrooms it owns. It cannot be undone.',
        confirmLabel: 'Delete account',
        destructive: true);
    if (!ok) return;
    try {
      await ref.read(adminRepositoryProvider).deleteReported(r.id);
      _refresh(ref);
      if (context.mounted) showSuccess(context, '$who was deleted');
    } catch (e) {
      if (context.mounted) showError(context, e);
    }
  }

  /// Review: send the person who reported (the victim) a message.
  Future<void> _review(BuildContext context, WidgetRef ref, Report r) async {
    final msg = await _askMessage(
      context,
      title: 'Message ${r.reporterName}',
      hint: 'Let them know you are looking into it, or ask for more details.',
      initial: 'Thanks for your report. We are reviewing it now and will take action if needed.',
      action: 'Send message',
    );
    if (msg == null) return;
    try {
      await ref.read(adminRepositoryProvider).messageReporter(r.id, msg);
      _refresh(ref);
      if (context.mounted) showSuccess(context, 'Message sent to ${r.reporterName}');
    } catch (e) {
      if (context.mounted) showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) => AsyncSection<List<Report>>(
        value: value,
        builder: (list) => list.isEmpty
            ? const MessageBlock('No open reports. Campus is calm.', icon: LucideIcons.shieldCheck)
            : CardList(gap: 10, children: [
                for (final r in list)
                  AppCard(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        IconTile(LucideIcons.flag, size: 40),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text('${r.reason} · ${r.targetType}', style: context.tt.titleMedium),
                            Text('Reported by ${r.reporterName} · ${timeAgo(r.createdAt)}', style: context.tt.bodySmall),
                          ]),
                        ),
                        StatusChip(r.status == 'in_review' ? 'In review' : 'Open',
                            color: r.status == 'open' ? context.cs.error : null),
                      ]),
                      if (r.offenderName != null) ...[
                        const SizedBox(height: 8),
                        Row(children: [
                          Icon(LucideIcons.userX, size: 15, color: context.cs.error),
                          const SizedBox(width: 6),
                          Expanded(child: Text('Reported account: ${r.offenderName}', style: context.tt.bodySmall)),
                          if (r.offenderId != null)
                            TextButton(
                              onPressed: () => context.push('/profile/${r.offenderId}'),
                              child: const Text('View'),
                            ),
                        ]),
                      ],
                      if ((r.details ?? '').isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Text(r.details!, style: context.tt.bodyMedium),
                      ],
                      const SizedBox(height: 10),
                      Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
                        // Resolve: choose how
                        PopupMenuButton<String>(
                          tooltip: 'Resolve',
                          enabled: r.offenderId != null,
                          onSelected: (v) => v == 'delete' ? _delete(context, ref, r) : _warn(context, ref, r),
                          itemBuilder: (ctx) => [
                            const PopupMenuItem(
                              value: 'warn',
                              child: ListTile(
                                leading: Icon(LucideIcons.alertTriangle),
                                title: Text('Send warning'),
                                subtitle: Text('Message the reported account'),
                              ),
                            ),
                            PopupMenuItem(
                              value: 'delete',
                              child: ListTile(
                                leading: Icon(LucideIcons.trash2, color: ctx.cs.error),
                                title: Text('Delete account', style: TextStyle(color: ctx.cs.error)),
                                subtitle: const Text('Remove the spam account'),
                              ),
                            ),
                          ],
                          child: IgnorePointer(
                            child: FilledButton.icon(
                              onPressed: r.offenderId == null ? null : () {},
                              icon: const Icon(LucideIcons.chevronDown, size: 16),
                              label: const Text('Resolve'),
                            ),
                          ),
                        ),
                        OutlinedButton.icon(
                          onPressed: () => _review(context, ref, r),
                          icon: const Icon(LucideIcons.messageSquare, size: 16),
                          label: const Text('Review'),
                        ),
                        TextButton(onPressed: () => _dismiss(context, ref, r), child: const Text('Dismiss')),
                      ]),
                    ]),
                  ),
              ]),
      );
}

/// Bottom sheet that asks the admin for a message. Returns null if cancelled.
Future<String?> _askMessage(BuildContext context,
    {required String title, required String hint, required String action, String initial = ''}) {
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    builder: (_) => _MessageSheet(title: title, hint: hint, action: action, initial: initial),
  );
}

class _MessageSheet extends StatefulWidget {
  const _MessageSheet({required this.title, required this.hint, required this.action, required this.initial});
  final String title, hint, action, initial;

  @override
  State<_MessageSheet> createState() => _MessageSheetState();
}

class _MessageSheetState extends State<_MessageSheet> {
  late final _text = TextEditingController(text: widget.initial);
  final _form = GlobalKey<FormState>();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.fromLTRB(20, 0, 20, MediaQuery.viewInsetsOf(context).bottom + 20),
        child: Form(
          key: _form,
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(widget.title, style: context.tt.titleLarge),
            const SizedBox(height: 4),
            Text(widget.hint, style: context.tt.bodySmall),
            const SizedBox(height: 16),
            AppTextField(
              label: 'Message',
              controller: _text,
              maxLines: 5,
              validator: (v) => (v ?? '').trim().length < 5 ? 'Write a short message' : null,
            ),
            const SizedBox(height: 16),
            PrimaryButton(
              label: widget.action,
              icon: LucideIcons.send,
              onPressed: () {
                if (_form.currentState!.validate()) Navigator.pop(context, _text.text.trim());
              },
            ),
          ]),
        ),
      );
}

class _AnnounceSheet extends ConsumerStatefulWidget {
  const _AnnounceSheet();

  @override
  ConsumerState<_AnnounceSheet> createState() => _AnnounceSheetState();
}

class _AnnounceSheetState extends ConsumerState<_AnnounceSheet> {
  final _form = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _body = TextEditingController();
  String _category = 'Campus';
  bool _loading = false;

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
      await ref.read(campusRepositoryProvider).publish(title: _title.text, body: _body.text, category: _category);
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
              const StatusChip('Verified staff action'),
              const SizedBox(height: 8),
              Text('Campus announcement', style: context.tt.titleLarge),
              const SizedBox(height: 16),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final c in ['Campus', 'Library', 'Student Support', 'IT Services', 'Events'])
                  TagChip(c, selected: _category == c, onTap: () => setState(() => _category = c)),
              ]),
              const SizedBox(height: 16),
              AppTextField(label: 'Title', controller: _title, validator: (v) => (v ?? '').trim().length < 4 ? 'Add a title' : null),
              const SizedBox(height: 12),
              AppTextField(label: 'Details', controller: _body, maxLines: 3),
              const SizedBox(height: 16),
              PrimaryButton(label: 'Publish to campus', icon: LucideIcons.megaphone, loading: _loading, onPressed: _submit),
            ]),
          ),
        ),
      );
}


/// New clubs waiting for an admin. Approve makes the creator its president.
class _ClubQueue extends ConsumerWidget {
  const _ClubQueue({required this.value});
  final AsyncValue<List<Club>> value;

  Future<void> _review(BuildContext context, WidgetRef ref, Club c, bool approve) async {
    if (!approve) {
      final ok = await confirmDialog(context,
          title: 'Decline ${c.name}?',
          message: 'The club will not be created. ${c.createdByName ?? 'The creator'} gets a notification.',
          confirmLabel: 'Decline',
          destructive: true);
      if (!ok) return;
    }
    try {
      await ref.read(clubRepositoryProvider).review(c.id, approve);
      ref.invalidate(clubRequestsProvider);
      ref.invalidate(clubsProvider);
      ref.invalidate(auditProvider);
      if (context.mounted) showSuccess(context, approve ? '${c.name} is now live' : 'Club request declined');
    } catch (e) {
      if (context.mounted) showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) => AsyncSection<List<Club>>(
        value: value,
        onRetry: () => ref.invalidate(clubRequestsProvider),
        builder: (list) => list.isEmpty
            ? const MessageBlock('No new clubs waiting for approval.', icon: LucideIcons.camera)
            : CardList(gap: 10, children: [
                for (final c in list)
                  AppCard(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        SpacePhoto(url: c.photoUrl, icon: clubIcon(c.category)),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(c.name, style: context.tt.titleMedium),
                            Text('${c.category} · by ${c.createdByName ?? 'a member'}', style: context.tt.bodySmall),
                          ]),
                        ),
                        if (c.createdAt != null) StatusChip(timeAgo(c.createdAt!)),
                      ]),
                      if (c.description.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        LinkText(c.description, style: context.tt.bodyMedium),
                      ],
                      const SizedBox(height: 10),
                      Row(children: [
                        Expanded(child: FilledButton(onPressed: () => _review(context, ref, c, true), child: const Text('Approve'))),
                        const SizedBox(width: 10),
                        Expanded(child: OutlinedButton(onPressed: () => _review(context, ref, c, false), child: const Text('Decline'))),
                      ]),
                    ]),
                  ),
              ]),
      );
}
