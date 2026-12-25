import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../core/settings/app_settings.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/widgets.dart';
import '../../data/providers.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  Future<void> _signOut(BuildContext context, WidgetRef ref) async {
    final ok = await confirmDialog(context, title: 'Sign out?', message: 'You can sign back in any time.', confirmLabel: 'Sign out');
    if (!ok) return;
    await ref.read(localCacheProvider).clear();
    await ref.read(authRepositoryProvider).signOut();
  }

  /// Security: password reset (unchanged), export my data, delete account.
  void _security(BuildContext context, WidgetRef ref, String email) {
    showModalBottomSheet<void>(
      context: context,
      builder: (sheet) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Text('Security', style: sheet.tt.titleLarge),
          ),
          ListTile(
            leading: const IconTile(LucideIcons.key, size: 40),
            title: const Text('Reset password'),
            subtitle: const Text('Send a password reset link'),
            onTap: () {
              Navigator.pop(sheet);
              _resetPassword(context, ref, email);
            },
          ),
          ListTile(
            leading: const IconTile(LucideIcons.download, size: 40),
            title: const Text('Export my data'),
            subtitle: const Text('Get a copy of your profile and activity'),
            onTap: () {
              Navigator.pop(sheet);
              _export(context, ref);
            },
          ),
          ListTile(
            leading: Icon(LucideIcons.trash2, color: sheet.cs.error),
            title: Text('Delete account', style: TextStyle(color: sheet.cs.error)),
            subtitle: const Text('Permanently remove your account'),
            onTap: () {
              Navigator.pop(sheet);
              _info(context, 'Delete account',
                  'To delete your account and all your data, contact the Leading University IT office or ask an admin. '
                  'This cannot be undone.');
            },
          ),
          const SizedBox(height: 12),
        ]),
      ),
    );
  }

  Future<void> _resetPassword(BuildContext context, WidgetRef ref, String email) async {
    try {
      await ref.read(authRepositoryProvider).sendPasswordReset(email);
      if (context.mounted) showSuccess(context, 'Password reset link sent to $email');
    } catch (e) {
      if (context.mounted) showError(context, e);
    }
  }

  Future<void> _export(BuildContext context, WidgetRef ref) async {
    final p = await ref.read(currentProfileProvider.future);
    if (p == null) return;
    final data = const JsonEncoder.withIndent('  ').convert({
      'full_name': p.fullName,
      'university_id': p.universityId,
      'email': p.email,
      'role': p.role,
      'department': p.department,
      'batch': p.batch,
      'bio': p.bio,
      'interests': p.interests,
      'exported_at': DateTime.now().toIso8601String(),
    });
    await Clipboard.setData(ClipboardData(text: data));
    if (context.mounted) showSuccess(context, 'Your profile data was copied to the clipboard');
  }

  void _info(BuildContext context, String title, String body) => showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(title),
          content: SingleChildScrollView(child: Text(body)),
          actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close'))],
        ),
      );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(currentProfileProvider).valueOrNull;
    final alerts = ref.watch(boolPrefProvider(prefInAppAlerts));

    Widget section(String title, List<Widget> tiles) => Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Padding(
                padding: const EdgeInsets.only(left: 4, bottom: 8),
                child: Text(title.toUpperCase(),
                    style: context.tt.labelSmall?.copyWith(fontWeight: FontWeight.w700, letterSpacing: 1.2))),
            Card(clipBehavior: Clip.antiAlias, child: Column(children: tiles)),
          ]),
        );

    return Scaffold(
      appBar: BrandAppBar(
        large: true, title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(AppTheme.pagePadding, 16, AppTheme.pagePadding, 32),
        children: [
          if (me != null)
            AppCard(
              onTap: () => context.push('/profile/${me.id}'),
              child: Row(children: [
                InitialsAvatar(name: me.fullName, imageUrl: me.avatarUrl, size: 52, square: true),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(me.fullName, style: context.tt.titleMedium),
                    Text('${roleLabelOf(me.role)} · ${me.email}', style: context.tt.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis),
                  ]),
                ),
                TextButton(onPressed: () => context.push('/edit-profile'), child: const Text('Edit')),
              ]),
            ),
          const SizedBox(height: 16),
          if (me?.isAdmin ?? false)
            section('Administration', [
              ListTile(
                leading: const IconTile(LucideIcons.layoutDashboard, size: 40),
                title: const Text('Admin dashboard'),
                subtitle: const Text('Approvals, reports, announcements'),
                trailing: const Icon(LucideIcons.chevronRight, size: 18),
                onTap: () => context.push('/admin'),
              ),
            ]),
          section('Account & privacy', [
            ListTile(
              leading: const IconTile(LucideIcons.lock, size: 40),
              title: const Text('Security'),
              subtitle: const Text('Password reset, export data, delete account'),
              trailing: const Icon(LucideIcons.chevronRight, size: 18),
              onTap: me == null ? null : () => _security(context, ref, me.email),
            ),
            ListTile(
              leading: const IconTile(LucideIcons.inbox, size: 40),
              title: const Text('Message privacy'),
              subtitle: const Text("Requests from people you don't follow"),
              trailing: const Icon(LucideIcons.chevronRight, size: 18),
              onTap: () => context.push('/requests'),
            ),
            ListTile(
              leading: const IconTile(LucideIcons.ban, size: 40),
              title: const Text('Blocked accounts'),
              trailing: const Icon(LucideIcons.chevronRight, size: 18),
              onTap: () => context.push('/blocked'),
            ),
          ]),
          section('Preferences', [
            SwitchListTile(
              secondary: const IconTile(LucideIcons.bellRing, size: 40),
              title: const Text('In-app alerts'),
              subtitle: const Text('Live banners for messages and campus updates'),
              value: alerts,
              onChanged: (v) => ref.read(boolPrefProvider(prefInAppAlerts).notifier).set(v),
            ),
          ]),
          section('Help & information', [
            ListTile(
              leading: const IconTile(LucideIcons.bookOpen, size: 40),
              title: const Text('Community guidelines'),
              onTap: () => _info(context, 'Community guidelines',
                  'Be kind and respectful. Help others learn. Cite your sources. Never share passwords or private university records. '
                  'Report anything that breaks these rules; moderators review every report.'),
            ),
            ListTile(
              leading: const IconTile(LucideIcons.shield, size: 40),
              title: const Text('Privacy & terms'),
              onTap: () => _info(context, 'Privacy & terms',
                  'LUnity stores your profile, posts and messages in a secured database. Only verified campus members can see profiles. '
                  'Messages are visible only to the people in the conversation. You can export your data or ask an admin to delete your account at any time.'),
            ),
            ListTile(
              leading: const IconTile(LucideIcons.info, size: 40),
              title: const Text('About LUnity'),
              subtitle: const Text('Version 1.0 · Leading University'),
              onTap: () => showAboutDialog(
                context: context,
                applicationName: 'LUnity',
                applicationVersion: '1.0.0',
                applicationLegalese: 'One campus. More connection.',
              ),
            ),
          ]),
          PrimaryButton(label: 'Sign out', icon: LucideIcons.logOut, onPressed: () => _signOut(context, ref)),
        ],
      ),
    );
  }
}

String roleLabelOf(String role) => role.isEmpty ? role : role[0].toUpperCase() + role.substring(1);
