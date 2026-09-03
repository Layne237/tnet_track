import 'package:flutter/material.dart';

import '../../../shared/widgets/empty_state.dart';

/// Notifications inbox, shared across all authenticated roles (content
/// scoped to the signed-in user).
class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Notifications')),
      body: const EmptyState(
        icon: Icons.notifications_none_outlined,
        title: 'Inbox Clear',
        message: 'This screen has not been built yet.',
      ),
    );
  }
}
