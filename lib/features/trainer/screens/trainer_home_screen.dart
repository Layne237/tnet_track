import 'package:flutter/material.dart';

import '../../../shared/widgets/empty_state.dart';

/// Trainer dashboard: assigned cohorts and quick access to roster,
/// attendance, and grading. Landing screen after login for the Trainer role.
class TrainerHomeScreen extends StatelessWidget {
  const TrainerHomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Home')),
      body: const EmptyState(
        icon: Icons.dashboard_outlined,
        title: 'Trainer Home',
        message: 'This screen has not been built yet.',
      ),
    );
  }
}
