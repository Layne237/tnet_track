import 'package:flutter/material.dart';

import '../../../shared/widgets/empty_state.dart';

/// Student dashboard: current cohort/track summary, quick actions, and
/// recent activity. Landing screen after login for the Student role.
class StudentHomeScreen extends StatelessWidget {
  const StudentHomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Home')),
      body: const EmptyState(
        icon: Icons.dashboard_outlined,
        title: 'Student Home',
        message: 'This screen has not been built yet.',
      ),
    );
  }
}
