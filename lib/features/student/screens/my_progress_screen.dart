import 'package:flutter/material.dart';

import '../../../shared/widgets/empty_state.dart';

/// Module timeline, attendance rate, and grading status for the student's
/// current track.
class MyProgressScreen extends StatelessWidget {
  const MyProgressScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('My Progress')),
      body: const EmptyState(
        icon: Icons.timeline_outlined,
        title: 'My Progress',
        message: 'This screen has not been built yet.',
      ),
    );
  }
}
