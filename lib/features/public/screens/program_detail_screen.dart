import 'package:flutter/material.dart';

import '../../../shared/widgets/empty_state.dart';

/// Detail view for a single training track: description, curriculum,
/// prerequisites, and an "Apply now" call-to-action.
class ProgramDetailScreen extends StatelessWidget {
  const ProgramDetailScreen({super.key, required this.trainingId});

  final String trainingId;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Program Details')),
      body: EmptyState(
        icon: Icons.menu_book_outlined,
        title: 'Program Details',
        message: 'This screen has not been built yet.\ntrainingId: $trainingId',
      ),
    );
  }
}
