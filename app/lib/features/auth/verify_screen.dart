import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../core/widgets/widgets.dart';
import '../../data/providers.dart';

class VerifyScreen extends ConsumerStatefulWidget {
  const VerifyScreen({super.key});

  @override
  ConsumerState<VerifyScreen> createState() => _VerifyScreenState();
}

class _VerifyScreenState extends ConsumerState<VerifyScreen> {
  final _code = TextEditingController();
  Timer? _timer;
  int _seconds = 30;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _startCountdown();
  }

  void _startCountdown() {
    _timer?.cancel();
    setState(() => _seconds = 30);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (_seconds <= 1) {
        t.cancel();
      }
      if (mounted) setState(() => _seconds = (_seconds - 1).clamp(0, 999));
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _code.dispose();
    super.dispose();
  }

  Future<void> _verify() async {
    final email = ref.read(signupDraftProvider).email;
    if (_code.text.trim().length != 6) {
      showError(context, 'Enter the 6-digit code from your university inbox.');
      return;
    }
    setState(() => _loading = true);
    try {
      await ref.read(authRepositoryProvider).verifyCode(email: email, code: _code.text);
      ref.read(signupDraftProvider.notifier).clear();
      // Session is now active; the router redirects to /home.
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _resend() async {
    try {
      await ref.read(authRepositoryProvider).resendCode(ref.read(signupDraftProvider).email);
      _startCountdown();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('A new code is on its way.')));
      }
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final email = ref.watch(signupDraftProvider).email;
    return AuthScaffold(
      onBack: () => context.pop(),
      step: 3,
      eyebrow: 'Campus verification',
      title: 'Check your\nuniversity inbox.',
      subtitle: 'Enter the 6-digit code sent to $email. This helps keep your campus community trusted.',
      children: [
        Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Verification code', style: t.labelMedium),
              const SizedBox(height: 6),
              TextField(
                controller: _code,
                keyboardType: TextInputType.number,
                textAlign: TextAlign.center,
                maxLength: 6,
                autofillHints: const [AutofillHints.oneTimeCode],
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                style: t.headlineSmall?.copyWith(letterSpacing: 10),
                decoration: const InputDecoration(counterText: '', hintText: '······'),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 8),
              Text('Your code is valid for 10 minutes.', style: t.bodySmall),
              const SizedBox(height: 24),
              PrimaryButton(label: 'Verify & enter LUnity', icon: LucideIcons.shieldCheck, loading: _loading, onPressed: _verify),
              const SizedBox(height: 8),
              Center(
                child: _seconds > 0
                    ? Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        child: Text('Resend code in 00:${_seconds.toString().padLeft(2, '0')}', style: t.bodySmall),
                      )
                    : TextButton(onPressed: _resend, child: const Text('Resend code')),
              ),
              const SizedBox(height: 12),
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Wrong email address?', style: t.titleMedium),
                    const SizedBox(height: 4),
                    Text('Update your university email or contact the Leading University IT office.', style: t.bodySmall),
                    const SizedBox(height: 8),
                    OutlinedButton(onPressed: () => context.go('/signup/details'), child: const Text('Change email')),
                  ],
                ),
              ),
            ],
          ),
      ],
    );
  }
}
