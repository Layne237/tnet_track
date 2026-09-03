import 'package:flutter/material.dart';

import '../../../shared/widgets/empty_state.dart';

/// Announcements feed for the student's cohort/track, posted by staff.
class AnnouncementsScreen extends StatelessWidget {
  const AnnouncementsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Announcements')),
      body: const EmptyState(
        icon: Icons.campaign_outlined,
        title: 'Announcements',
        message: 'This screen has not been built yet.',
      ),
    );
  }
}
