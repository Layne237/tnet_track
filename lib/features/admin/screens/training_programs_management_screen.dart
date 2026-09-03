import 'package:flutter/material.dart';

import '../../../shared/widgets/empty_state.dart';

/// Admin management screen for training tracks/programs: create, edit
/// curriculum, publish/unpublish.
class TrainingProgramsManagementScreen extends StatelessWidget {
  const TrainingProgramsManagementScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Training Programs')),
      body: const EmptyState(
        icon: Icons.collections_bookmark_outlined,
        title: 'Training Programs Management',
        message: 'This screen has not been built yet.',
      ),
    );
  }
}
