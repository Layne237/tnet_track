import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/app_logo.dart';
import '../../../shared/widgets/empty_state.dart';

/// Trainer dashboard: assigned cohorts and quick access to roster,
/// attendance, and grading. Landing screen after login for the Trainer role.
class TrainerHomeScreen extends StatelessWidget {
  const TrainerHomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Home'),
        leading: const Padding(
          padding: EdgeInsets.all(12),
          child: AppLogo(size: 24, color: AppColors.primary),
        ),
      ),
      body: const EmptyState(
        icon: Icons.dashboard_outlined,
        title: 'Trainer Home',
        message: 'This screen has not been built yet.',
      ),
    );
  }
}
