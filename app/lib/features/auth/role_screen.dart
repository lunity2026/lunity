import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/widgets.dart';
import '../../data/providers.dart';

class _RoleOption {
  const _RoleOption(this.value, this.icon, this.description, {this.enabled = true});
  final String value;
  final IconData icon;
  final String description;
  final bool enabled;
}

const _roles = [
  _RoleOption('student', LucideIcons.graduationCap, 'Connect, ask for help and join campus spaces.'),
  _RoleOption('teacher', LucideIcons.bookOpen, 'Create classrooms and guide discussions.'),
  _RoleOption('staff', LucideIcons.briefcase, 'Share service updates and support students.'),
  _RoleOption('admin', LucideIcons.shieldCheck, 'Manage access, reports and campus safety.', enabled: false),
];

class RoleScreen extends ConsumerStatefulWidget {
  const RoleScreen({super.key});

  @override
  ConsumerState<RoleScreen> createState() => _RoleScreenState();
}

class _RoleScreenState extends ConsumerState<RoleScreen> {
  bool _loading = false;

  Future<void> _continue() async {
    final d = ref.read(signupDraftProvider);
    if (d.email.isEmpty || d.password.isEmpty) {
      context.go('/signup'); // draft lost (app restarted)
      return;
    }
    setState(() => _loading = true);
    try {
      final needsCode = await ref.read(authRepositoryProvider).signUp(
            fullName: d.fullName,
            universityId: d.universityId,
            email: d.email,
            password: d.password,
            requestedRole: d.role,
          );
      // No code needed: the router sends the signed-in user to /home.
      if (mounted && needsCode) context.push('/verify');
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final selected = ref.watch(signupDraftProvider).role;
    return AuthScaffold(
      onBack: () => context.pop(),
      step: 2,
      eyebrow: 'Access & permissions',
      title: 'A space for\neveryone.',
      subtitle: 'Choose the role that matches your university ID. Teachers can create classrooms right away.',
      children: [
        Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Your role on campus', style: t.titleLarge),
              const SizedBox(height: 18),
              // Admin stays a role in the app, it just isn't offered here.
              for (final r in _roles.where((r) => r.enabled)) ...[
                _RoleCard(
                  option: r,
                  selected: selected == r.value,
                  onTap: r.enabled ? () => ref.read(signupDraftProvider.notifier).setRole(r.value) : null,
                ),
                const SizedBox(height: 12),
              ],
              const SizedBox(height: 8),
              PrimaryButton(
                label: 'Continue as ${selected.toLowerCase()}',
                icon: LucideIcons.arrowRight,
                loading: _loading,
                onPressed: _continue,
              ),
            ],
          ),
      ],
    );
  }
}

class _RoleCard extends StatelessWidget {
  const _RoleCard({required this.option, required this.selected, required this.onTap});
  final _RoleOption option;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final disabled = !option.enabled;
    return Opacity(
      opacity: disabled ? 0.55 : 1,
      child: Semantics(
        selected: selected,
        button: true,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppTheme.radiusLg),
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: selected ? AppColors.primaryContainer : Theme.of(context).colorScheme.surface,
              borderRadius: BorderRadius.circular(AppTheme.radiusLg),
              border: Border.all(color: selected ? AppColors.primary : const Color(0xFFDCE7E3), width: selected ? 1.8 : 1),
              boxShadow: selected ? AppColors.cardShadow : null,
            ),
            child: Row(
              children: [
                IconTile(option.icon),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(roleLabel(option.value), style: t.titleMedium),
                      const SizedBox(height: 2),
                      Text(disabled ? 'Invitation only.' : option.description, style: t.bodySmall),
                    ],
                  ),
                ),
                if (selected) const Icon(LucideIcons.checkCircle2, color: AppColors.primary),
                if (disabled) const Icon(LucideIcons.lock, size: 18, color: AppColors.textMuted),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
