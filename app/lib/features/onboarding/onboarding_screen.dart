import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/widgets.dart';

class OnboardingScreen extends StatelessWidget {
  const OnboardingScreen({super.key});

  static const _features = [
    (LucideIcons.shieldCheck, 'Verified campus only', 'Every member signs up with a university ID.'),
    (LucideIcons.bookOpen, 'Learn together', 'Classrooms, clubs and study communities.'),
    (LucideIcons.messageCircle, 'Real-time chat', 'Message classmates, teachers and staff instantly.'),
  ];

  @override
  Widget build(BuildContext context) {
    final t = context.tt;
    return AuthScaffold(
      eyebrow: 'Welcome to LUnity',
      title: 'Your campus,\nconnected.',
      subtitle: 'Find your people, ask for help and stay in the loop. All in one verified university space.',
      children: [
        for (var i = 0; i < _features.length; i++) ...[
          FadeSlideIn(
            index: i,
            child: Row(children: [
              IconTile(_features[i].$1, size: 46),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(_features[i].$2, style: t.titleMedium),
                  const SizedBox(height: 2),
                  Text(_features[i].$3, style: t.bodySmall),
                ]),
              ),
            ]),
          ),
          const SizedBox(height: 18),
        ],
        const SizedBox(height: 10),
        PrimaryButton(label: 'Get started', icon: LucideIcons.arrowRight, onPressed: () => context.go('/signup')),
        const SizedBox(height: 12),
        OutlinedButton(
          onPressed: () => context.go('/login'),
          child: const Text('I already have an account'),
        ),
        const SizedBox(height: 18),
        Center(
          child: Text('For students, teachers, staff and admins.', style: t.labelSmall),
        ),
        const SizedBox(height: AppTheme.pagePadding / 2),
      ],
    );
  }
}
