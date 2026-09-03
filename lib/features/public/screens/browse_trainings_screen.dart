import 'package:flutter/material.dart';

import '../../../shared/widgets/empty_state.dart';

/// Public landing screen listing published training tracks. No login
/// required — this is the default route for unauthenticated visitors and
/// prospective students.
class BrowseTrainingsScreen extends StatelessWidget {
  const BrowseTrainingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Find Your Training')),
      body: const EmptyState(
        icon: Icons.school_outlined,
        title: 'Browse Trainings',
        message: 'This screen has not been built yet.',
      ),
    );
  }
}
