import 'package:flutter/material.dart';

import '../../../shared/widgets/empty_state.dart';

/// Pass/fail grading and evaluation notes per module for a cohort's
/// students.
class GradingEvaluationScreen extends StatelessWidget {
  const GradingEvaluationScreen({super.key, required this.cohortId});

  final String cohortId;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Grading & Evaluation')),
      body: EmptyState(
        icon: Icons.grading_outlined,
        title: 'Grading & Evaluation',
        message: 'This screen has not been built yet.\ncohortId: $cohortId',
      ),
    );
  }
}
