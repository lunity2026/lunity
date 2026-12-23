import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../core/env.dart';
import '../../core/widgets/widgets.dart';
import '../../data/providers.dart';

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

  void _next() {
    if (!_form.currentState!.validate()) return;
    if (!_agreed) {
      showError(context, 'Please accept the Terms of Use and Community Guidelines.');
      return;
    }
    final draft = ref.read(signupDraftProvider);
    ref.read(signupDraftProvider.notifier).set(draft.copyWith(
          fullName: _name.text.trim(),
          universityId: _uid.text.trim(),
          email: _email.text.trim().toLowerCase(),
          password: _password.text,
        ));
    context.push('/role');
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return AuthScaffold(
      onBack: () => context.go('/onboarding'),
      step: 1,
      eyebrow: 'Create your account',
      title: 'Your campus journey\nstarts here.',
      subtitle: 'Tell us who you are. It takes less than a minute.',
      children: [
        Form(
            key: _form,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Your details', style: t.titleLarge),
                const SizedBox(height: 20),
                AppTextField(
                  label: 'Full name',
                  controller: _name,
                  textInputAction: TextInputAction.next,
                  autofillHints: const [AutofillHints.name],
                  validator: (v) => (v == null || v.trim().length < 2) ? 'Enter your full name' : null,
                ),
                const SizedBox(height: 16),
                AppTextField(
                  label: 'University ID',
                  controller: _uid,
                  keyboardType: TextInputType.number,
                  textInputAction: TextInputAction.next,
                  helper: 'Students: the ID on your student card. Teachers & staff: your 6-digit ID.',
                  validator: (v) => (v == null || v.trim().length < 4) ? 'Enter your university ID' : null,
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
                  helper: '8+ characters and at least one number.',
                  onChanged: (_) => setState(() {}),
                  suffix: IconButton(
                    icon: Icon(_hide ? LucideIcons.eye : LucideIcons.eyeOff, size: 20),
                    onPressed: () => setState(() => _hide = !_hide),
                  ),
                  validator: (v) {
                    final s = v ?? '';
                    if (s.length < 8 || !RegExp(r'\d').hasMatch(s)) return '8+ characters and a number';
                    return null;
                  },
                ),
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
                PrimaryButton(label: 'Continue to role selection', icon: LucideIcons.arrowRight, onPressed: _next),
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
