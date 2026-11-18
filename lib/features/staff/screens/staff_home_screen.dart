import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/models/application_model.dart';
import '../../../data/models/cohort_model.dart';
import '../../../providers/staff_provider.dart';
import '../../../providers/trainer_provider.dart' show allCohortsProvider;
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/app_logo.dart';
import '../../shared_screens/widgets/notification_bell.dart';

/// Staff/coordinator dashboard: pending applications and cohort counts at a
/// glance, plus quick access to the rest of the Staff flow. Landing screen
/// after login for the Staff role.
class StaffHomeScreen extends ConsumerWidget {
  const StaffHomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profileAsync = ref.watch(currentStaffProfileProvider);
    final fullName = profileAsync.valueOrNull?['fullName'] as String?;
    final firstName = (fullName == null || fullName.isEmpty) ? 'there' : fullName.split(' ').first;

    // New applications land as `submitted` (ApplicationFormScreen never
    // sets a status explicitly, so ApplicationModel's default applies) —
    // not `pending`, which exists in the enum but nothing currently writes.
    final applicationsAsync = ref.watch(applicationsByStatusProvider(ApplicationStatus.submitted));
    final cohortsAsync = ref.watch(allCohortsProvider);
    final cohorts = cohortsAsync.valueOrNull;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        title: const Text('Home'),
        // Entry-point convention shared with Trainer/Admin Home: logo in
        // `leading`. Student Home disagrees — it has no AppBar at all,
        // using a custom in-body header instead — so this is Trainer/Admin's
        // convention specifically, not a fully resolved app-wide one.
        leading: const Padding(
          padding: EdgeInsets.all(12),
          child: AppLogo(size: 24, color: AppColors.primary),
        ),
        actions: [
          const NotificationBell(),
          IconButton(
            icon: const Icon(Icons.settings_outlined, color: AppColors.textPrimary),
            onPressed: () => context.push('/settings'),
          ),
        ],
      ),
      body: SafeArea(
        child: RefreshIndicator(
          color: AppColors.primary,
          onRefresh: () async {
            ref.invalidate(currentStaffProfileProvider);
            ref.invalidate(applicationsByStatusProvider(ApplicationStatus.submitted));
            ref.invalidate(allCohortsProvider);
          },
          child: ListView(
            padding: const EdgeInsets.all(AppSpacing.lg),
            children: [
              Text('Hi, $firstName 👋', style: AppTextStyles.headlineLarge),
              const SizedBox(height: AppSpacing.xs),
              Text(
                'Welcome back to TNET TRACK',
                style: AppTextStyles.bodyMedium.copyWith(color: AppColors.textSecondary),
              ),
              const SizedBox(height: AppSpacing.lg),
              Row(
                children: [
                  Expanded(
                    child: _StatTile(
                      icon: Icons.inbox_outlined,
                      label: 'Pending Applications',
                      count: applicationsAsync.valueOrNull?.length,
                      hasError: applicationsAsync.hasError,
                      onTap: () => context.push('/staff/applications'),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: _StatTile(
                      icon: Icons.groups_outlined,
                      label: 'Active Cohorts',
                      count: cohorts?.where((c) => c.status == CohortStatus.active).length,
                      hasError: cohortsAsync.hasError,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: _StatTile(
                      icon: Icons.event_outlined,
                      label: 'Upcoming Cohorts',
                      count: cohorts?.where((c) => c.status == CohortStatus.upcoming).length,
                      hasError: cohortsAsync.hasError,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.lg),
              Text('Quick access', style: AppTextStyles.titleMedium),
              const SizedBox(height: AppSpacing.sm),
              GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisSpacing: AppSpacing.sm,
                mainAxisSpacing: AppSpacing.sm,
                childAspectRatio: 1.5,
                children: [
                  _QuickAccessTile(
                    icon: Icons.inbox_outlined,
                    label: 'Applications',
                    onTap: () => context.push('/staff/applications'),
                  ),
                  _QuickAccessTile(
                    icon: Icons.people_outline,
                    label: 'Students',
                    onTap: () => context.push('/staff/students'),
                  ),
                  _QuickAccessTile(
                    icon: Icons.campaign_outlined,
                    label: 'Announcements',
                    onTap: () => context.push('/staff/announcements/new'),
                  ),
                  _QuickAccessTile(
                    icon: Icons.settings_outlined,
                    label: 'Settings',
                    onTap: () => context.push('/settings'),
                  ),
                  // "Assign to Cohort" isn't included here — it takes a
                  // studentId (AppRoutes.assignCohortPath), so it's only
                  // reachable from a specific student in the registry
                  // above, not as a standalone destination.
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({required this.icon, required this.label, required this.count, required this.hasError, this.onTap});

  final IconData icon;
  final String label;

  /// Null while loading; a real failure is signaled separately via
  /// [hasError] rather than collapsing into a misleading "0".
  final int? count;
  final bool hasError;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final valueText = hasError ? '—' : (count?.toString() ?? '…');

    return AppCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: AppColors.primary, size: 20),
          const SizedBox(height: AppSpacing.sm),
          Text(
            valueText,
            style: AppTextStyles.headlineSmall.copyWith(color: hasError ? AppColors.error : AppColors.textPrimary),
          ),
          const SizedBox(height: 2),
          Text(label, style: AppTextStyles.bodySmall),
        ],
      ),
    );
  }
}

class _QuickAccessTile extends StatelessWidget {
  const _QuickAccessTile({required this.icon, required this.label, required this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      onTap: onTap,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, color: AppColors.primary, size: 26),
          const SizedBox(height: AppSpacing.sm),
          Text(label, style: AppTextStyles.bodySmall.copyWith(fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}
