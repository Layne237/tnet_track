import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/app_logo.dart';
import '../../../shared/widgets/empty_state.dart';

/// Staff/coordinator dashboard: applications inbox summary, quick actions.
/// Landing screen after login for the Staff role.
class StaffHomeScreen extends StatelessWidget {
  const StaffHomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Home'),
        leading: const Padding(
          padding: EdgeInsets.all(12),
          child: AppLogo(size: 24, color: AppColors.primary),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.settings_outlined, color: AppColors.textPrimary),
            onPressed: () => context.push('/settings'),
          ),
        ],
      ),
      body: const EmptyState(
        icon: Icons.dashboard_outlined,
        title: 'Staff Home',
        message: 'This screen has not been built yet.',
      ),
    );
  }
}
