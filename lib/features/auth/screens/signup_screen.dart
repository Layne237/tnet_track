import 'package:flutter/material.dart';

import '../../../shared/widgets/empty_state.dart';

/// Account creation for new students (prospective students create an
/// account after their application is approved, or to track it).
class SignupScreen extends StatelessWidget {
  const SignupScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Create Account')),
      body: const EmptyState(
        icon: Icons.person_add_alt_outlined,
        title: 'Create Account',
        message: 'This screen has not been built yet.',
      ),
    );
  }
}
