import 'package:flutter/material.dart';

import '../../../shared/widgets/empty_state.dart';

/// Drill-down analytics: completion rate by track, enrolment by year,
/// gender split by track, completion vs. dropout charts.
class DetailedAnalyticsScreen extends StatelessWidget {
  const DetailedAnalyticsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Detailed Analytics')),
      body: const EmptyState(
        icon: Icons.bar_chart_outlined,
        title: 'Detailed Analytics',
        message: 'This screen has not been built yet.',
      ),
    );
  }
}
