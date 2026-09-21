import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/models/attendance_model.dart';
import '../../../data/models/cohort_model.dart';
import '../../../data/models/student_model.dart';
import '../../../data/models/training_model.dart';
import '../../../providers/student_provider.dart';
import '../../../providers/trainer_provider.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../../shared/widgets/status_badge.dart';

/// Module-by-module timeline of the signed-in student's current cohort:
/// which modules are completed, the current one, and which are still
/// locked. Derives completion from attended [AttendanceModel] records
/// (there's no per-student "completed modules" field on the models).
class MyProgressScreen extends ConsumerWidget {
  const MyProgressScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final studentAsync = ref.watch(currentStudentProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: AppColors.textPrimary),
          onPressed: () => context.pop(),
        ),
        title: Text('My Progress', style: AppTextStyles.titleLarge),
      ),
      body: SafeArea(
        child: studentAsync.when(
          data: (student) {
            if (student == null) {
              return const EmptyState(
                icon: Icons.person_outline,
                title: 'Sign in to see your progress',
                message: 'Log in to view your training timeline.',
              );
            }
            return _CohortSection(student: student);
          },
          loading: () => const Center(child: CircularProgressIndicator(color: AppColors.primary)),
          error: (error, stackTrace) => const EmptyState(
            icon: Icons.error_outline,
            title: 'Something went wrong',
            message: 'Could not load your progress. Please try again later.',
          ),
        ),
      ),
    );
  }
}

class _CohortSection extends ConsumerWidget {
  const _CohortSection({required this.student});

  final StudentModel student;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cohortAsync = ref.watch(currentCohortProvider);

    return cohortAsync.when(
      data: (cohort) {
        if (cohort == null) {
          return EmptyState(
            icon: Icons.school_outlined,
            title: 'No active training yet',
            message: "Once you're enrolled in a cohort, your progress will show here.",
            actionLabel: 'Browse trainings',
            onAction: () => context.go('/'),
          );
        }
        return _TrainingSection(student: student, cohort: cohort);
      },
      loading: () => const Center(child: CircularProgressIndicator(color: AppColors.primary)),
      error: (error, stackTrace) => const EmptyState(
        icon: Icons.error_outline,
        title: 'Something went wrong',
        message: 'Could not load your cohort. Please try again later.',
      ),
    );
  }
}

class _TrainingSection extends ConsumerWidget {
  const _TrainingSection({required this.student, required this.cohort});

  final StudentModel student;
  final CohortModel cohort;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final trainingAsync = ref.watch(trainingByIdProvider(cohort.trainingId));

    return trainingAsync.when(
      data: (training) {
        if (training == null) {
          return const EmptyState(
            icon: Icons.error_outline,
            title: 'Training not found',
            message: 'This training may no longer be available.',
          );
        }
        if (training.curriculum.isEmpty) {
          return EmptyState(
            icon: Icons.menu_book_outlined,
            title: 'No modules yet',
            message: 'The curriculum for ${training.title} hasn\'t been set up yet.',
          );
        }
        return _Timeline(student: student, cohort: cohort, training: training);
      },
      loading: () => const Center(child: CircularProgressIndicator(color: AppColors.primary)),
      error: (error, stackTrace) => const EmptyState(
        icon: Icons.error_outline,
        title: 'Something went wrong',
        message: 'Could not load this training. Please try again later.',
      ),
    );
  }
}

class _Timeline extends ConsumerWidget {
  const _Timeline({required this.student, required this.cohort, required this.training});

  final StudentModel student;
  final CohortModel cohort;
  final TrainingModel training;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final attendance = ref.watch(studentAttendanceProvider(student.id)).valueOrNull ?? const [];
    final attendedModuleIds = attendance
        .where(
          (a) =>
              a.cohortId == cohort.id &&
              a.moduleId != null &&
              (a.status == AttendanceStatus.present || a.status == AttendanceStatus.late),
        )
        .map((a) => a.moduleId!)
        .toSet();

    final modules = List.of(training.curriculum)..sort((a, b) => a.order.compareTo(b.order));
    bool isCompleted(TrainingModuleItem m) => attendedModuleIds.contains(m.order.toString());
    final completedCount = modules.where(isCompleted).length;
    final currentIndex = modules.indexWhere((m) => !isCompleted(m));

    return ListView(
      padding: const EdgeInsets.all(AppSpacing.lg),
      children: [
        Text(training.title, style: AppTextStyles.headlineMedium),
        const SizedBox(height: AppSpacing.xs),
        Text(
          '$completedCount of ${modules.length} modules completed',
          style: AppTextStyles.bodyMedium.copyWith(color: AppColors.textSecondary),
        ),
        const SizedBox(height: AppSpacing.lg),
        ...List.generate(modules.length, (index) {
          final module = modules[index];
          final completed = isCompleted(module);
          final current = !completed && index == currentIndex;
          return _ModuleRow(
            module: module,
            isCompleted: completed,
            isCurrent: current,
            isLast: index == modules.length - 1,
          );
        }),
      ],
    );
  }
}

class _ModuleRow extends StatelessWidget {
  const _ModuleRow({
    required this.module,
    required this.isCompleted,
    required this.isCurrent,
    required this.isLast,
  });

  final TrainingModuleItem module;
  final bool isCompleted;
  final bool isCurrent;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final isLocked = !isCompleted && !isCurrent;
    final circleColor = isCompleted
        ? AppColors.success
        : isCurrent
            ? AppColors.primary
            : AppColors.border;
    final icon = isCompleted
        ? Icons.check
        : isCurrent
            ? Icons.play_arrow
            : Icons.lock_outline;

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Column(
            children: [
              Container(
                width: 32,
                height: 32,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: circleColor, shape: BoxShape.circle),
                child: Icon(icon, size: 18, color: isLocked ? AppColors.textSecondary : AppColors.textOnPrimary),
              ),
              if (!isLast)
                Expanded(
                  child: Container(
                    width: 2,
                    color: isCompleted ? AppColors.success : AppColors.border,
                  ),
                ),
            ],
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: isLast ? 0 : AppSpacing.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          module.title,
                          style: AppTextStyles.bodyMedium.copyWith(
                            fontWeight: FontWeight.w600,
                            color: isLocked ? AppColors.textSecondary : AppColors.textPrimary,
                          ),
                        ),
                      ),
                      if (isCurrent) ...[
                        const SizedBox(width: AppSpacing.xs),
                        const StatusBadge(status: AppStatus.pending, label: 'In progress'),
                      ],
                    ],
                  ),
                  if (module.description != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      module.description!,
                      style: AppTextStyles.bodySmall.copyWith(
                        color: isLocked ? AppColors.textSecondary.withValues(alpha: 0.7) : AppColors.textSecondary,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
