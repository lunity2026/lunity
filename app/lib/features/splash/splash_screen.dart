import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/theme/app_colors.dart';
import '../../core/widgets/widgets.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer(const Duration(milliseconds: 1800), () {
      if (!mounted) return;
      final loggedIn = Supabase.instance.client.auth.currentSession != null;
      context.go(loggedIn ? '/home' : '/onboarding');
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Scaffold(
      backgroundColor: AppColors.splash,
      body: BrandHero(
        padding: EdgeInsets.zero,
        child: SafeArea(
          child: SizedBox.expand(
            child: Column(
              children: [
                const Spacer(flex: 5),
                TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0.8, end: 1),
                  duration: const Duration(milliseconds: 700),
                  curve: Curves.easeOutBack,
                  builder: (_, v, child) => Transform.scale(scale: v, child: child),
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.25),
                      borderRadius: BorderRadius.circular(32),
                    ),
                    child: const BrandMark(size: 92),
                  ),
                ),
                const SizedBox(height: 26),
                Text('LUnity',
                    style: t.displaySmall?.copyWith(color: Colors.white, fontSize: 38, letterSpacing: -1.2)),
                const SizedBox(height: 10),
                Text('One campus. More connection.',
                    style: t.bodyLarge?.copyWith(color: Colors.white.withValues(alpha: 0.85))),
                const SizedBox(height: 28),
                SizedBox(
                  width: 64,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: const LinearProgressIndicator(
                      minHeight: 3,
                      color: AppColors.accent,
                      backgroundColor: Color(0x33FFFFFF),
                    ),
                  ),
                ),
                const Spacer(flex: 6),
                Text('LEADING UNIVERSITY',
                    style: t.labelSmall?.copyWith(
                        color: Colors.white.withValues(alpha: 0.85), letterSpacing: 2, fontWeight: FontWeight.w700)),
                const SizedBox(height: 6),
                Text('Your verified campus community · v1.0',
                    style: t.labelSmall?.copyWith(color: Colors.white.withValues(alpha: 0.6))),
                const SizedBox(height: 28),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
