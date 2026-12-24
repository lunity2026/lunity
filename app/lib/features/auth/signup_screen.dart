import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../core/env.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/password_rules.dart';
import '../../core/utils/student_id.dart';
import '../../core/widgets/widgets.dart';
import '../../data/providers.dart';
import 'role_screen.dart' show needsSixDigitId, staffIdPattern;

/// Sign-up step 2 of 3: your details (the role was chosen on step 1).
/// "Create account" signs up and goes to the 6-digit code (step 3).
class SignupScreen extends ConsumerStatefulWidget {
  const SignupScreen({super.key});

  @override
  ConsumerState<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends ConsumerState<SignupScreen> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _uid;
  late final TextEditingController _email;
  late final TextEditingController _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _agreed = false;
  bool _hide = true;
  bool _loading = false;
  StudentIdStatus _studentId = StudentIdStatus.empty;

  @override
  void initState() {
    super.initState();
    final d = ref.read(signupDraftProvider);
    _name = TextEditingController(text: d.fullName);
    _uid = TextEditingController(text: d.universityId);
    _studentId = checkStudentId(d.universityId);
    _email = TextEditingController(text: d.email);
  }

  @override
  void dispose() {
    for (final c in [_name, _uid, _email, _password, _confirm]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _create() async {
    if (!_form.currentState!.validate()) return;
    if (!_agreed) {
      showError(context, 'Please accept the Terms of Use and Community Guidelines.');
      return;
    }
    final draft = ref.read(signupDraftProvider).copyWith(
          fullName: _name.text.trim(),
          universityId: _uid.text.trim(),
          email: _email.text.trim().toLowerCase(),
          password: _password.text,
        );
    ref.read(signupDraftProvider.notifier).set(draft);
    setState(() => _loading = true);
    try {
      final needsCode = await ref.read(authRepositoryProvider).signUp(
            fullName: draft.fullName,
            universityId: draft.universityId,
            email: draft.email,
            password: draft.password,
            requestedRole: draft.role,
          );
      // No code needed: the router sends the signed-in user to /home.
      if (mounted && needsCode) context.push('/verify');
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _back() => context.canPop() ? context.pop() : context.go('/signup');

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final role = ref.watch(signupDraftProvider).role;
    final staffId = needsSixDigitId(role);
    return AuthScaffold(
      onBack: _back,
      step: 2,
      eyebrow: 'Your details',
      title: 'Your campus journey\nstarts here.',
      subtitle: 'Tell us who you are. It takes less than a minute.',
      children: [
        Form(
            key: _form,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(children: [
                  Expanded(child: Text('Your details', style: t.titleLarge)),
                  StatusChip('Signing up as ${roleLabel(role).toLowerCase()}'),
                  TextButton(onPressed: _back, child: const Text('Change')),
                ]),
                const SizedBox(height: 16),
                AppTextField(
                  label: 'Full name',
                  controller: _name,
                  textInputAction: TextInputAction.next,
                  autofillHints: const [AutofillHints.name],
                  validator: (v) => (v == null || v.trim().length < 2) ? 'Enter your full name' : null,
                ),
                const SizedBox(height: 16),
                if (staffId)
                  AppTextField(
                    key: const ValueKey('uid-staff'),
                    label: 'University ID (6 digits)',
                    controller: _uid,
                    hint: '104512',
                    keyboardType: TextInputType.number,
                    textInputAction: TextInputAction.next,
                    maxLength: 6,
                    helper: '${roleLabel(role)} IDs are exactly 6 digits.',
                    validator: (v) {
                      final s = (v ?? '').trim();
                      return staffIdPattern.hasMatch(s) ? null : 'Enter your 6-digit ${roleLabel(role).toLowerCase()} ID';
                    },
                  )
                else
                  // Students: 16 digits, inside an approved range (see core/utils/student_id.dart).
                  AppTextField(
                    key: const ValueKey('uid-student'),
                    label: 'Student ID',
                    controller: _uid,
                    hint: 'Enter your 16-digit Student ID',
                    keyboardType: TextInputType.number,
                    textInputAction: TextInputAction.next,
                    maxLength: 16,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(16)],
                    onChanged: (v) => setState(() => _studentId = checkStudentId(v)),
                    helper: switch (_studentId) {
                      StudentIdStatus.valid => studentIdValidMessage,
                      StudentIdStatus.outOfRange => studentIdRangeMessage,
                      StudentIdStatus.empty => 'The 16-digit ID on your student card.',
                      _ => '${_uid.text.trim().length}/16 digits',
                    },
                    helperStyle: switch (_studentId) {
                      StudentIdStatus.valid => t.bodySmall?.copyWith(color: AppColors.success, fontWeight: FontWeight.w600),
                      StudentIdStatus.outOfRange => t.bodySmall?.copyWith(color: Theme.of(context).colorScheme.error),
                      _ => null,
                    },
                    validator: validateStudentId,
                  ),
                const SizedBox(height: 16),
                AppTextField(
                  label: 'University email',
                  controller: _email,
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.next,
                  autofillHints: const [AutofillHints.email],
                  helper: Env.universityEmailDomain.isEmpty
                      ? 'We send a 6-digit code to this address.'
                      : 'Use your @${Env.universityEmailDomain} email address.',
                  validator: (v) {
                    final s = (v ?? '').trim().toLowerCase();
                    final d = Env.universityEmailDomain;
                    if (d.isEmpty) {
                      return RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(s) ? null : 'Enter a valid email address';
                    }
                    if (!s.endsWith('@$d') || s.length <= d.length + 1) {
                      return 'Use your @$d address';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),
                AppTextField(
                  label: 'Password',
                  controller: _password,
                  obscure: _hide,
                  textInputAction: TextInputAction.next,
                  autofillHints: const [AutofillHints.newPassword],
                  onChanged: (_) => setState(() {}),
                  suffix: IconButton(
                    icon: Icon(_hide ? LucideIcons.eye : LucideIcons.eyeOff, size: 20),
                    onPressed: () => setState(() => _hide = !_hide),
                  ),
                  validator: validatePassword,
                ),
                const SizedBox(height: 8),
                // Live checklist: each rule turns green when it is met.
                Wrap(spacing: 12, runSpacing: 4, children: [
                  for (final r in passwordRules)
                    Row(mainAxisSize: MainAxisSize.min, children: [
                      Icon(
                        r.test(_password.text) ? LucideIcons.checkCircle2 : LucideIcons.circle,
                        size: 14,
                        color: r.test(_password.text) ? AppColors.success : Theme.of(context).hintColor,
                      ),
                      const SizedBox(width: 4),
                      Text(r.label,
                          style: t.bodySmall?.copyWith(
                              color: r.test(_password.text) ? AppColors.success : null,
                              fontWeight: r.test(_password.text) ? FontWeight.w600 : null)),
                    ]),
                ]),
                const SizedBox(height: 16),
                AppTextField(
                  label: 'Confirm password',
                  controller: _confirm,
                  obscure: _hide,
                  textInputAction: TextInputAction.done,
                  validator: (v) => v != _password.text ? 'Passwords do not match' : null,
                ),
                const SizedBox(height: 12),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  value: _agreed,
                  onChanged: (v) => setState(() => _agreed = v ?? false),
                  title: Text('I agree to the Terms of Use and Community Guidelines.', style: t.bodySmall),
                ),
                const SizedBox(height: 12),
                PrimaryButton(label: 'Create account', icon: LucideIcons.arrowRight, loading: _loading, onPressed: _create),
                const SizedBox(height: 12),
                Center(
                  child: TextButton(onPressed: () => context.go('/login'), child: const Text('Already a member? Sign in')),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
