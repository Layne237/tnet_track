import 'package:flutter/material.dart';

import '../../../shared/widgets/empty_state.dart';

/// Email/phone + password sign-in for Staff, Trainer, Student, and Admin
/// roles. On success, [RoleRedirectScreen] routes to the correct home.
class LoginScreen extends StatelessWidget {
  const LoginScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Sign In')),
      body: const EmptyState(
        icon: Icons.login_outlined,
        title: 'Sign In',
        message: 'This screen has not been built yet.',
      ),
    );
  }
}
