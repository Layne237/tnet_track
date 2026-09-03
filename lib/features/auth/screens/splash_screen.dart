import 'package:flutter/material.dart';

import '../../../shared/widgets/empty_state.dart';

/// Initial screen shown while the app determines auth state and, once
/// resolved, hands off to [RoleRedirectScreen] or the onboarding/login flow.
class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: EmptyState(
        icon: Icons.hourglass_top_outlined,
        title: 'TNET TRACK',
        message: 'Preparing your workspace...',
      ),
    );
  }
}
