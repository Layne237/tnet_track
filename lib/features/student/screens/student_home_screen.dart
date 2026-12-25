import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/utils/firestore_error.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/models/cohort_model.dart';
import '../../../providers/student_provider.dart';
import '../../../providers/trainer_provider.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/app_logo.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../../shared/widgets/progress_bar.dart';
import '../../shared_screens/widgets/notification_bell.dart';

/// Student dashboard: current cohort/track summary, quick actions, and
/// recent activity. Landing screen after login for the Student role.
class StudentHomeScreen extends ConsumerWidget {
  const StudentHomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final student = ref.watch(currentStudentProvider).valueOrNull;
    final firstName = student?.name.split(' ').first ?? 'there';

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: RefreshIndicator(
          color: AppColors.primary,
          onRefresh: () async {
            ref.invalidate(currentStudentProvider);
            ref.invalidate(currentCohortProvider);
            ref.invalidate(myAnnouncementsProvider);
          },
          child: ListView(
            padding: const EdgeInsets.all(AppSpacing.lg),
            children: [
              Row(
                children: [
                  const AppLogo(size: 18, color: AppColors.primary),
                  const SizedBox(width: AppSpacing.xs),
                  Text('THE NET · DOUALA', style: AppTextStyles.label.copyWith(color: AppColors.primary)),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  // Expanded so the greeting wraps instead of pushing the
                  // bell and avatar off-screen at ~360px.
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Hi, $firstName 👋', style: AppTextStyles.headlineLarge),
                        const SizedBox(height: AppSpacing.xs),
                        Text('Welcome back to TNET TRACK', style: AppTextStyles.bodyMedium.copyWith(color: AppColors.textSecondary)),
                      ],
                    ),
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const NotificationBell(),
                      // Avatar → Settings (Screen 32), as on every dashboard;
                      // the profile is one tap away via the "Profile" tile.
                      GestureDetector(
                        key: const ValueKey('dashboard-avatar'),
                        onTap: () => context.push('/settings'),
                        child: CircleAvatar(
                          radius: 22,
                          backgroundColor: AppColors.primarySoft,
                          child: const Icon(Icons.person, color: AppColors.primary),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.lg),

              _buildTrackCard(context, ref),
              const SizedBox(height: AppSpacing.md),

              _buildLatestAnnouncement(context, ref),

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
                    icon: Icons.menu_book_outlined,
                    label: 'Materials',
                    onTap: () => context.push('/student/materials'),
                  ),
                  _QuickAccessTile(
                    icon: Icons.workspace_premium_outlined,
                    label: 'Certificate',
                    onTap: () => context.push('/student/certificate'),
                  ),
                  _QuickAccessTile(
                    icon: Icons.campaign_outlined,
                    label: 'Announcements',
                    onTap: () => context.push('/student/announcements'),
                  ),
                  _QuickAccessTile(
                    icon: Icons.person_outline,
                    label: 'Profile',
                    onTap: () => context.push('/student/profile'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTrackCard(BuildContext context, WidgetRef ref) {
    final cohortAsync = ref.watch(currentCohortProvider);

    return cohortAsync.when(
      data: (cohort) {
        if (cohort == null) {
          return AppCard(
            child: EmptyState(
              icon: Icons.school_outlined,
              title: 'No active training yet',
              message: "Once you're enrolled in a cohort, your progress will show here.",
              actionLabel: 'Browse trainings',
              onAction: () => context.go('/'),
            ),
          );
        }
        return _TrackCard(cohort: cohort);
      },
      loading: () => const Padding(
        padding: EdgeInsets.symmetric(vertical: AppSpacing.lg),
        child: Center(child: CircularProgressIndicator(color: AppColors.primary)),
      ),
      error: (error, stackTrace) {
        logFirestoreError(
          AppConstants.cohortsCollection,
          'currentCohortProvider (Student Home)',
          error,
          stackTrace,
        );
        return AppCard(
          child: Text(
            'Could not load your training. Please try again later.',
            style: AppTextStyles.bodyMedium.copyWith(color: AppColors.textSecondary),
          ),
        );
      },
    );
  }

  Widget _buildLatestAnnouncement(BuildContext context, WidgetRef ref) {
    final announcements = ref.watch(myAnnouncementsProvider).valueOrNull;
    if (announcements == null || announcements.isEmpty) return const SizedBox.shrink();

    final latest = announcements.first;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Latest announcement', style: AppTextStyles.titleMedium),
          const SizedBox(height: AppSpacing.sm),
          AppCard(
            onTap: () => context.push('/student/announcements'),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: AppColors.primarySoft,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.campaign_outlined, color: AppColors.primary),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(latest.title, style: AppTextStyles.bodyMedium.copyWith(fontWeight: FontWeight.w600)),
                      const SizedBox(height: 2),
                      Text(
                        latest.message,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.bodySmall,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TrackCard extends ConsumerWidget {
  const _TrackCard({required this.cohort});

  final CohortModel cohort;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final training = ref.watch(trainingByIdProvider(cohort.trainingId)).valueOrNull;
    final trainer = cohort.trainerIds.isEmpty ? null : ref.watch(trainerByIdProvider(cohort.trainerIds.first)).valueOrNull;
    final progress = ref.watch(myTrackProgressProvider);

    return AppCard(
      onTap: () => context.push('/student/progress'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(training?.title ?? cohort.name, style: AppTextStyles.titleLarge),
          const SizedBox(height: 4),
          Text(
            trainer == null ? 'Cohort ${cohort.name}' : 'Cohort ${cohort.name} • with ${trainer.name}',
            style: AppTextStyles.bodySmall,
          ),
          const SizedBox(height: AppSpacing.md),
          if (progress != null) ...[
            AppProgressBar(value: progress.ratio),
            const SizedBox(height: AppSpacing.xs),
            Text(
              '${progress.completedModules} of ${progress.totalModules} modules • ${(progress.ratio * 100).round()}% complete',
              style: AppTextStyles.bodySmall.copyWith(fontWeight: FontWeight.w600),
            ),
          ],
          if (cohort.schedule != null) ...[
            const SizedBox(height: AppSpacing.sm),
            Row(
              children: [
                const Icon(Icons.event, size: 16, color: AppColors.primary),
                const SizedBox(width: 6),
                Expanded(child: Text(cohort.schedule!, style: AppTextStyles.bodySmall)),
              ],
            ),
          ],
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
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.bodySmall.copyWith(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}
