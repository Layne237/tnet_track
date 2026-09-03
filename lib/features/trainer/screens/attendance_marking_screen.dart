import 'package:flutter/material.dart';

import '../../../shared/widgets/empty_state.dart';

/// Attendance-marking flow for a cohort's session: trainer marks each
/// student present/absent/late/excused.
class AttendanceMarkingScreen extends StatelessWidget {
  const AttendanceMarkingScreen({super.key, required this.cohortId});

  final String cohortId;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Mark Attendance')),
      body: EmptyState(
        icon: Icons.fact_check_outlined,
        title: 'Mark Attendance',
        message: 'This screen has not been built yet.\ncohortId: $cohortId',
      ),
    );
  }
}
