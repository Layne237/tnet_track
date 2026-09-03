import 'package:flutter/material.dart';

import '../../../shared/widgets/empty_state.dart';

/// Composer for staff to post an announcement to one or more
/// cohorts/tracks.
class AnnouncementComposerScreen extends StatelessWidget {
  const AnnouncementComposerScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('New Announcement')),
      body: const EmptyState(
        icon: Icons.campaign_outlined,
        title: 'Announcement Composer',
        message: 'This screen has not been built yet.',
      ),
    );
  }
}
