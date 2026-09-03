import 'package:flutter/material.dart';

import '../../../shared/widgets/empty_state.dart';

/// Searchable registry of all students across tracks and cohorts.
class StudentRegistryScreen extends StatelessWidget {
  const StudentRegistryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Student Registry')),
      body: const EmptyState(
        icon: Icons.people_alt_outlined,
        title: 'Student Registry',
        message: 'This screen has not been built yet.',
      ),
    );
  }
}
