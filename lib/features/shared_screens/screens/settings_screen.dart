import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../providers/auth_provider.dart';
import '../../../shared/widgets/empty_state.dart';

/// Account settings, shared across all authenticated roles: language
/// (English/Français), password change, log out.
///
/// TEMPORARY: the real Settings screen (Screen 32) isn't built yet — this
/// stub's only functional piece is the sign-out button below, added so
/// manual testing can switch between demo accounts without clearing app
/// state. Remove this note once Screen 32 replaces the stub.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  Future<void> _signOut(BuildContext context, WidgetRef ref) async {
    await ref.read(authServiceProvider).signOut();
    if (context.mounted) context.go('/login');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: EmptyState(
        icon: Icons.settings_outlined,
        title: 'Settings',
        message: 'This screen has not been built yet.\n\n'
            'Sign-out is provided below in the meantime.',
        actionLabel: 'Sign Out',
        onAction: () => _signOut(context, ref),
      ),
    );
  }
}
