import 'package:flutter/material.dart';

import '../../../shared/widgets/empty_state.dart';

/// The student's own profile: personal details, training history across
/// tracks, and account settings entry point.
class StudentProfileScreen extends StatelessWidget {
  const StudentProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
      body: const EmptyState(
        icon: Icons.person_outline,
        title: 'My Profile',
        message: 'This screen has not been built yet.',
      ),
    );
  }
}
