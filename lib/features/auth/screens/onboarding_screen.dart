import 'package:flutter/material.dart';

import '../../../shared/widgets/empty_state.dart';

/// First-run onboarding carousel introducing THE NET and TNET TRACK,
/// shown once before the login/browse-trainings entry points.
class OnboardingScreen extends StatelessWidget {
  const OnboardingScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: const EmptyState(
        icon: Icons.auto_stories_outlined,
        title: 'Onboarding',
        message: 'This screen has not been built yet.',
      ),
    );
  }
}
