import 'package:flutter/material.dart';

import '../../../shared/widgets/empty_state.dart';

/// Account settings, shared across all authenticated roles: language
/// (English/Français), password change, log out.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: const EmptyState(
        icon: Icons.settings_outlined,
        title: 'Settings',
        message: 'This screen has not been built yet.',
      ),
    );
  }
}
