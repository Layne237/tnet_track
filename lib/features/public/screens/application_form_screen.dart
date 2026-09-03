import 'package:flutter/material.dart';

import '../../../shared/widgets/empty_state.dart';

/// Application form a prospective student fills out for a chosen track.
/// Submitting creates an [ApplicationModel] and routes to the confirmation
/// screen with a tracking reference code.
class ApplicationFormScreen extends StatelessWidget {
  const ApplicationFormScreen({super.key, required this.trainingId});

  final String trainingId;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Apply Now')),
      body: EmptyState(
        icon: Icons.edit_note_outlined,
        title: 'Application Form',
        message: 'This screen has not been built yet.\ntrainingId: $trainingId',
      ),
    );
  }
}
