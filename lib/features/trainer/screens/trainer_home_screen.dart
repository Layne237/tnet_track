import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/routing/app_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/models/cohort_model.dart';
import '../../../providers/student_provider.dart';
import '../../../providers/trainer_provider.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/app_logo.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../../shared/widgets/status_badge.dart';
import '../../shared_screens/widgets/notification_bell.dart';

/// Trainer dashboard: assigned cohorts and quick access to roster,
/// attendance, and grading. Landing screen after login for the Trainer role.
class TrainerHomeScreen extends ConsumerWidget {
  const TrainerHomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final trainerAsync = ref.watch(currentTrainerProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        title: const Text('Home'),
        // Entry-point convention shared with Staff/Admin Home: logo in
        // `leading` (unlike the push-reached Flow-C screens, which keep a
        // back button there instead and put the logo in `actions`).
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
        child: trainerAsync.when(
          data: (trainer) {
            if (trainer == null) {
              return const EmptyState(
                icon: Icons.person_outline,
                title: 'Sign in to see your cohorts',
                message: 'Log in to view your assigned cohorts.',
              );
            }
            return _CohortsSection(trainerName: trainer.name);
          },
          loading: () => const Center(child: CircularProgressIndicator(color: AppColors.primary)),
          error: (error, stackTrace) => const EmptyState(
            icon: Icons.error_outline,
            title: 'Something went wrong',
            message: 'Could not load your dashboard. Please try again later.',
          ),
        ),
      ),
    );
  }
}

class _CohortsSection extends ConsumerWidget {
  const _CohortsSection({required this.trainerName});

  final String trainerName;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cohortsAsync = ref.watch(myCohortsProvider);

    return cohortsAsync.when(
      data: (cohorts) {
        final firstName = trainerName.split(' ').first;

        if (cohorts.isEmpty) {
          return RefreshIndicator(
            color: AppColors.primary,
            onRefresh: () async => ref.invalidate(myCohortsProvider),
            child: ListView(
              padding: const EdgeInsets.all(AppSpacing.lg),
              children: [
                Text('Hi, $firstName 👋', style: AppTextStyles.headlineLarge),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  'Welcome back to TNET TRACK',
                  style: AppTextStyles.bodyMedium.copyWith(color: AppColors.textSecondary),
                ),
                const SizedBox(height: AppSpacing.xxl),
                const EmptyState(
                  icon: Icons.groups_outlined,
                  title: 'No cohorts assigned yet',
                  message: "Once staff assigns you to a cohort, it'll show up here.",
                ),
              ],
            ),
          );
        }

        final active = cohorts.where((c) => c.status == CohortStatus.active).length;
        final upcoming = cohorts.where((c) => c.status == CohortStatus.upcoming).length;
        final completed = cohorts.where((c) => c.status == CohortStatus.completed).length;
        final totalStudents = cohorts.map((c) => c.studentIds.length).fold(0, (a, b) => a + b);

        return RefreshIndicator(
          color: AppColors.primary,
          onRefresh: () async => ref.invalidate(myCohortsProvider),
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
              AppCard(
                child: Column(
                  children: [
                    Row(
                      children: [
                        _StatColumn(value: '${cohorts.length}', label: cohorts.length == 1 ? 'Cohort' : 'Cohorts'),
                        _statDivider(),
                        _StatColumn(value: '$totalStudents', label: totalStudents == 1 ? 'Student' : 'Students'),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      [
                        if (active > 0) '$active active',
                        if (upcoming > 0) '$upcoming upcoming',
                        if (completed > 0) '$completed completed',
                      ].join(' · '),
                      style: AppTextStyles.bodySmall,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              Text('My Cohorts', style: AppTextStyles.titleMedium),
              const SizedBox(height: AppSpacing.sm),
              for (final cohort in cohorts)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                  child: _CohortCard(cohort: cohort),
                ),
            ],
          ),
        );
      },
      loading: () => const Center(child: CircularProgressIndicator(color: AppColors.primary)),
      error: (error, stackTrace) => const EmptyState(
        icon: Icons.error_outline,
        title: 'Something went wrong',
        message: 'Could not load your cohorts. Please try again later.',
      ),
    );
  }

  Widget _statDivider() => Container(width: 1, height: 32, color: AppColors.border);
}

class _StatColumn extends StatelessWidget {
  const _StatColumn({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          Text(value, style: AppTextStyles.titleMedium),
          const SizedBox(height: 2),
          Text(
            label,
            textAlign: TextAlign.center,
            style: AppTextStyles.bodySmall,
          ),
        ],
      ),
    );
  }
}

class _CohortCard extends ConsumerWidget {
  const _CohortCard({required this.cohort});

  final CohortModel cohort;

  static (AppStatus, String) _statusStyle(CohortStatus status) {
    switch (status) {
      case CohortStatus.active:
        return (AppStatus.success, 'Active');
      case CohortStatus.upcoming:
        return (AppStatus.pending, 'Upcoming');
      case CohortStatus.completed:
        return (AppStatus.neutral, 'Completed');
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final training = ref.watch(trainingByIdProvider(cohort.trainingId)).valueOrNull;
    final (status, statusLabel) = _statusStyle(cohort.status);

    // `schedule` is a human-readable recurring pattern (e.g. "Mon/Wed/Fri,
    // 6-9pm"), not a concrete next-session date — there's no such field on
    // CohortModel. Show it as-is when set; otherwise fall back to the
    // cohort's actual start–end range rather than inventing a date.
    final hasSchedule = cohort.schedule != null && cohort.schedule!.isNotEmpty;
    final dateLine = hasSchedule
        ? cohort.schedule!
        : '${DateFormat.yMMMd().format(cohort.startDate)} – ${DateFormat.yMMMd().format(cohort.endDate)}';

    return AppCard(
      onTap: () => context.push(AppRoutes.cohortRosterPath(cohort.id)),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: AppColors.primarySoft, borderRadius: BorderRadius.circular(AppRadius.chip)),
            child: const Icon(Icons.groups_outlined, color: AppColors.primary),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        training?.title ?? 'Training',
                        style: AppTextStyles.bodyMedium.copyWith(fontWeight: FontWeight.w600),
                      ),
                    ),
                    StatusBadge(status: status, label: statusLabel),
                  ],
                ),
                const SizedBox(height: 2),
                Text('Cohort ${cohort.name} · ${cohort.studentIds.length} students', style: AppTextStyles.bodySmall),
                const SizedBox(height: 2),
                Row(
                  children: [
                    Icon(hasSchedule ? Icons.schedule : Icons.date_range, size: 14, color: AppColors.textSecondary),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(dateLine, style: AppTextStyles.bodySmall, overflow: TextOverflow.ellipsis),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
          const Icon(Icons.chevron_right, color: AppColors.textSecondary),
        ],
      ),
    );
  }
}
