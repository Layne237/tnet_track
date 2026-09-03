import 'package:flutter/material.dart';

import '../../../shared/widgets/empty_state.dart';

/// Upload flow for training materials (slides, documents, links) shared
/// with a cohort's students.
class MaterialsUploadScreen extends StatelessWidget {
  const MaterialsUploadScreen({super.key, required this.cohortId});

  final String cohortId;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Upload Materials')),
      body: EmptyState(
        icon: Icons.upload_file_outlined,
        title: 'Upload Materials',
        message: 'This screen has not been built yet.\ncohortId: $cohortId',
      ),
    );
  }
}
