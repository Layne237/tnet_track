import 'package:flutter/material.dart';

import '../../../shared/widgets/empty_state.dart';

/// Inbox of prospective-student applications for staff to review and
/// approve/reject.
class ApplicationsInboxScreen extends StatelessWidget {
  const ApplicationsInboxScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Applications Inbox')),
      body: const EmptyState(
        icon: Icons.inbox_outlined,
        title: 'Applications Inbox',
        message: 'This screen has not been built yet.',
      ),
    );
  }
}
