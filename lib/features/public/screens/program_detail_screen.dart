import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/routing/app_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/models/training_model.dart';
import '../../../providers/student_provider.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../../shared/widgets/primary_button.dart';

/// Detail view for a single training track: description, curriculum,
/// prerequisites, and an "Apply now" call-to-action.
class ProgramDetailScreen extends ConsumerWidget {
  const ProgramDetailScreen({super.key, required this.trainingId});

  final String trainingId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final trainingAsync = ref.watch(trainingByIdProvider(trainingId));

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: trainingAsync.when(
          data: (training) {
            if (training == null) {
              return EmptyState(
                icon: Icons.error_outline,
                title: 'Training not found',
                message: 'This training may no longer be available.',
                actionLabel: 'Go back',
                onAction: () => context.pop(),
              );
            }
            return _ProgramDetailBody(training: training);
          },
          loading: () => const Center(child: CircularProgressIndicator(color: AppColors.primary)),
          error: (error, stackTrace) => EmptyState(
            icon: Icons.error_outline,
            title: 'Something went wrong',
            message: 'Could not load this training. Please try again later.',
            actionLabel: 'Go back',
            onAction: () => context.pop(),
          ),
        ),
      ),
    );
  }
}

class _ProgramDetailBody extends StatelessWidget {
  const _ProgramDetailBody({required this.training});

  final TrainingModel training;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.sm, AppSpacing.lg, 100),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              IconButton(
                icon: const Icon(Icons.arrow_back, color: AppColors.textPrimary),
                onPressed: () => context.pop(),
                padding: EdgeInsets.zero,
                alignment: Alignment.centerLeft,
              ),
              const SizedBox(height: AppSpacing.sm),

              if (training.category != null) ...[
                Text(
                  training.category!.toUpperCase(),
                  style: AppTextStyles.label.copyWith(color: AppColors.primary),
                ),
                const SizedBox(height: AppSpacing.xs),
              ],
              Text(training.title, style: AppTextStyles.headlineMedium),
              const SizedBox(height: AppSpacing.sm),
              Row(
                children: [
                  const Icon(Icons.schedule, size: 16, color: AppColors.textSecondary),
                  const SizedBox(width: AppSpacing.xs),
                  Text('${training.durationWeeks} weeks', style: AppTextStyles.bodySmall),
                  if (training.curriculum.isNotEmpty) ...[
                    const SizedBox(width: AppSpacing.md),
                    const Icon(Icons.menu_book_outlined, size: 16, color: AppColors.textSecondary),
                    const SizedBox(width: AppSpacing.xs),
                    Text('${training.curriculum.length} modules', style: AppTextStyles.bodySmall),
                  ],
                ],
              ),
              const SizedBox(height: AppSpacing.lg),

              Text('About this program', style: AppTextStyles.titleMedium),
              const SizedBox(height: AppSpacing.sm),
              Text(
                training.description,
                style: AppTextStyles.bodyMedium.copyWith(color: AppColors.textSecondary),
              ),
              const SizedBox(height: AppSpacing.lg),

              if (training.curriculum.isNotEmpty) ...[
                Text('Curriculum', style: AppTextStyles.titleMedium),
                const SizedBox(height: AppSpacing.sm),
                ...(List.of(training.curriculum)..sort((a, b) => a.order.compareTo(b.order))).map(
                  (module) => Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.md),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 24,
                          height: 24,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: AppColors.primarySoft,
                            shape: BoxShape.circle,
                          ),
                          child: Text(
                            '${module.order}',
                            style: AppTextStyles.bodySmall.copyWith(
                              color: AppColors.primary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(module.title, style: AppTextStyles.bodyMedium),
                              if (module.description != null) ...[
                                const SizedBox(height: 2),
                                Text(
                                  module.description!,
                                  style: AppTextStyles.bodySmall,
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
              ],

              if (training.prerequisites.isNotEmpty) ...[
                Text('Prerequisites', style: AppTextStyles.titleMedium),
                const SizedBox(height: AppSpacing.sm),
                ...training.prerequisites.map(
                  (req) => Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(Icons.check_circle_outline, size: 18, color: AppColors.primary),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: Text(
                            req,
                            style: AppTextStyles.bodyMedium.copyWith(color: AppColors.textSecondary),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),

        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: Container(
            padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.sm, AppSpacing.lg, AppSpacing.lg),
            decoration: BoxDecoration(
              color: AppColors.background,
              boxShadow: AppShadows.card,
            ),
            child: SafeArea(
              top: false,
              // A closed programme still resolves by id (old links, history)
              // but no longer takes applications.
              child: training.isPublished
                  ? PrimaryButton(
                      label: 'Apply Now',
                      onPressed: () => context.push(AppRoutes.applicationFormPath(training.id)),
                    )
                  : Text(
                      'Applications are closed for this programme.',
                      textAlign: TextAlign.center,
                      style: AppTextStyles.bodyMedium.copyWith(color: AppColors.textSecondary),
                    ),
            ),
          ),
        ),
      ],
    );
  }
}
