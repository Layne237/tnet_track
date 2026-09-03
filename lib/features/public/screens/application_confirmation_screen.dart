import 'package:flutter/material.dart';

import '../../../shared/widgets/empty_state.dart';

/// Confirmation shown after an application is submitted, displaying the
/// tracking reference code (e.g. "TNT-FL7-0042") and next steps.
class ApplicationConfirmationScreen extends StatelessWidget {
  const ApplicationConfirmationScreen({super.key, required this.referenceCode});

  final String referenceCode;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Application Submitted')),
      body: EmptyState(
        icon: Icons.check_circle_outline,
        title: 'Application Submitted',
        message: 'This screen has not been built yet.\nReference: $referenceCode',
      ),
    );
  }
}
