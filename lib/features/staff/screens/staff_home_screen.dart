import 'package:flutter/material.dart';

import '../../../shared/widgets/empty_state.dart';

/// Staff/coordinator dashboard: applications inbox summary, quick actions.
/// Landing screen after login for the Staff role.
class StaffHomeScreen extends StatelessWidget {
  const StaffHomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Home')),
      body: const EmptyState(
        icon: Icons.dashboard_outlined,
        title: 'Staff Home',
        message: 'This screen has not been built yet.',
      ),
    );
  }
}
