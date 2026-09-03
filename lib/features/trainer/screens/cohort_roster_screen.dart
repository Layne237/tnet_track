import 'package:flutter/material.dart';

import '../../../shared/widgets/empty_state.dart';

/// Roster of students enrolled in a given cohort, for a trainer to review
/// before marking attendance or grading.
class CohortRosterScreen extends StatelessWidget {
  const CohortRosterScreen({super.key, required this.cohortId});

  final String cohortId;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Cohort Roster')),
      body: EmptyState(
        icon: Icons.groups_outlined,
        title: 'Cohort Roster',
        message: 'This screen has not been built yet.\ncohortId: $cohortId',
      ),
    );
  }
}
