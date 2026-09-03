import 'package:flutter/material.dart';

import '../../../shared/widgets/empty_state.dart';

/// Lets staff tap a student and assign them to a cohort, per the "Tap a
/// student to assign them to a cohort" flow in the design prototype.
class AssignCohortScreen extends StatelessWidget {
  const AssignCohortScreen({super.key, required this.studentId});

  final String studentId;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Assign Cohort')),
      body: EmptyState(
        icon: Icons.assignment_ind_outlined,
        title: 'Assign Cohort',
        message: 'This screen has not been built yet.\nstudentId: $studentId',
      ),
    );
  }
}
