import 'package:flutter/material.dart';

import '../../../shared/widgets/empty_state.dart';

/// Admin/institution dashboard: enrollment, completion, and dropout KPIs
/// at a glance. Landing screen after login for the Super Admin role.
class AnalyticsHomeScreen extends StatelessWidget {
  const AnalyticsHomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Institution Overview')),
      body: const EmptyState(
        icon: Icons.insights_outlined,
        title: 'Analytics Home',
        message: 'This screen has not been built yet.',
      ),
    );
  }
}
