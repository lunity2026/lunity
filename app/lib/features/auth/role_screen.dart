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

/// Teachers and staff sign up with a 6-digit university ID (the database checks this too).
final staffIdPattern = RegExp(r'^[0-9]{6}$');
bool needsSixDigitId(String role) => role == 'teacher' || role == 'staff';

const _roles = [
  _RoleOption('student', LucideIcons.graduationCap, 'Connect, ask for help and join campus spaces.'),
  _RoleOption('teacher', LucideIcons.bookOpen, 'Create classrooms and guide discussions. Uses a 6-digit university ID.'),
  _RoleOption('staff', LucideIcons.briefcase, 'Share service updates and support students. Uses a 6-digit university ID.'),
  _RoleOption('admin', LucideIcons.shieldCheck, 'Manage access, reports and campus safety.', enabled: false),
];

/// Sign-up step 1 of 3: choose your role. Step 2 is your details (/signup/details).
class RoleScreen extends ConsumerWidget {
  const RoleScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context).textTheme;
    final selected = ref.watch(signupDraftProvider).role;
    return AuthScaffold(
      onBack: () => context.go('/onboarding'),
      step: 1,
      eyebrow: 'Create your account',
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
              onPressed: () => context.push('/signup/details'),
            ),
            const SizedBox(height: 12),
            Center(
              child: TextButton(onPressed: () => context.go('/login'), child: const Text('Already a member? Sign in')),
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

