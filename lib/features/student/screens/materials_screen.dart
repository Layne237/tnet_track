import 'package:flutter/material.dart';

import '../../../shared/widgets/empty_state.dart';

/// Training materials uploaded by trainers for the student's current
/// cohort (slides, documents, links).
class MaterialsScreen extends StatelessWidget {
  const MaterialsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Materials')),
      body: const EmptyState(
        icon: Icons.folder_open_outlined,
        title: 'Materials',
        message: 'This screen has not been built yet.',
      ),
    );
  }
}
