import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show AuthException;

import '../../core/env.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/password_rules.dart';
import '../../core/utils/student_id.dart';
import '../../core/widgets/widgets.dart';
import '../../data/providers.dart';
import '../../data/repositories.dart' show emailAlreadyRegistered;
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
  // Set when the server says these are already used; shown under the field.
  String? _takenEmail;
  String? _takenId;

  @override
  void initState() {
    super.initState();
    final d = ref.read(signupDraftProvider);
    _name = TextEditingController(text: d.fullName);
    _uid = TextEditingController(text: d.universityId);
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
      final auth = ref.read(authRepositoryProvider);
      // Stop here if the email or ID is already registered (shown under the field).
      final conflict = await auth.signupConflict(email: draft.email, universityId: draft.universityId);
      if (conflict != null) {
        setState(() {
          if (conflict == 'email') _takenEmail = draft.email;
          if (conflict == 'university_id') _takenId = draft.universityId;
        });
        _form.currentState!.validate();
        return;
      }
      final needsCode = await auth.signUp(
            fullName: draft.fullName,
            universityId: draft.universityId,
            email: draft.email,
            password: draft.password,
            requestedRole: draft.role,
          );
      // No code needed: the router sends the signed-in user to /home.
      if (mounted && needsCode) context.push('/verify');
    } on AuthException catch (e) {
      if (!mounted) return;
      if (e.message == emailAlreadyRegistered) {
        setState(() => _takenEmail = draft.email);
        _form.currentState!.validate();
      } else {
        showError(context, e);
      }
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
                  hint: 'Enter your full name',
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
                    hint: 'Enter your 6-digit ID, e.g. 104512',
                    keyboardType: TextInputType.number,
                    textInputAction: TextInputAction.next,
                    maxLength: 6,
                    validator: (v) {
                      final s = (v ?? '').trim();
                      if (!staffIdPattern.hasMatch(s)) return 'Enter your 6-digit ${roleLabel(role).toLowerCase()} ID';
                      if (s == _takenId) return 'This ID is already registered';
                      return null;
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
                    validator: (v) {
                      final error = validateStudentId(v);
                      if (error != null) return error;
                      if ((v ?? '').trim() == _takenId) return 'This Student ID is already registered';
                      return null;
                    },
                  ),
                const SizedBox(height: 16),
                AppTextField(
                  label: 'University email',
                  controller: _email,
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.next,
                  autofillHints: const [AutofillHints.email],
                  hint: Env.universityEmailDomain.isEmpty
                      ? 'We\'ll send a 6-digit code here'
                      : 'yourname@${Env.universityEmailDomain}',
                  validator: (v) {
                    final s = (v ?? '').trim().toLowerCase();
                    if (s.isNotEmpty && s == _takenEmail) return 'This email is already registered';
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
                  // Requirement shown inside the field (placeholder), nothing below it.
                  hint: '8+ chars, A-Z, 0-9 & a symbol',
                  onChanged: (_) => setState(() {}),
                  suffix: IconButton(
                    icon: Icon(_hide ? LucideIcons.eye : LucideIcons.eyeOff, size: 20),
                    onPressed: () => setState(() => _hide = !_hide),
                  ),
                  validator: validatePassword,
                ),
                const SizedBox(height: 16),
                AppTextField(
                  label: 'Confirm password',
                  controller: _confirm,
                  hint: 'Re-enter your password',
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
