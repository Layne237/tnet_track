import 'package:flutter/material.dart';

import '../../../shared/widgets/empty_state.dart';

/// Admin view/moderation of the public alumni wall (graduates, employment
/// status, founders/spotlight entries).
class AlumniWallAdminScreen extends StatelessWidget {
  const AlumniWallAdminScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Alumni Wall')),
      body: const EmptyState(
        icon: Icons.diversity_3_outlined,
        title: 'Alumni Wall',
        message: 'This screen has not been built yet.',
      ),
    );
  }
}
