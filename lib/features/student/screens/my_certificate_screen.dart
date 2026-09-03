import 'package:flutter/material.dart';

import '../../../shared/widgets/empty_state.dart';

/// The student's certificate of completion, once unlocked, with a
/// downloadable PDF and verification QR code. Shows a locked-state message
/// until requirements are met.
class MyCertificateScreen extends StatelessWidget {
  const MyCertificateScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('My Certificate')),
      body: const EmptyState(
        icon: Icons.workspace_premium_outlined,
        title: 'My Certificate',
        message: 'This screen has not been built yet.',
      ),
    );
  }
}
