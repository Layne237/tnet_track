import 'package:flutter/material.dart';

import '../../../shared/widgets/empty_state.dart';

/// Admin management screen for trainer and staff accounts: invite,
/// deactivate, reassign cohorts.
class TrainerStaffManagementScreen extends StatelessWidget {
  const TrainerStaffManagementScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Trainers & Staff')),
      body: const EmptyState(
        icon: Icons.badge_outlined,
        title: 'Trainer & Staff Management',
        message: 'This screen has not been built yet.',
      ),
    );
  }
}
