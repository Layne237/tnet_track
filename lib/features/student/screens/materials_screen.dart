import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/utils/firestore_error.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/models/cohort_model.dart';
import '../../../data/models/material_model.dart';
import '../../../data/models/training_model.dart';
import '../../../providers/student_provider.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/app_logo.dart';
import '../../../shared/widgets/empty_state.dart';

/// Course resources shared by trainers for the signed-in student's current
/// track, grouped under the curriculum module they belong to.
class MaterialsScreen extends ConsumerWidget {
  const MaterialsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final studentAsync = ref.watch(currentStudentProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        // Reached via `context.push` from Student Home, so it keeps a back
        // button as its leading widget; the logo sits in `actions` instead.
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: AppColors.textPrimary),
          onPressed: () => context.pop(),
        ),
        title: Text('Materials', style: AppTextStyles.titleLarge),
        actions: const [
          Padding(
            padding: EdgeInsets.only(right: AppSpacing.md),
            child: AppLogo(size: 24, color: AppColors.primary),
          ),
        ],
      ),
      body: SafeArea(
        child: studentAsync.when(
          data: (student) {
            if (student == null) {
              return EmptyState(
                icon: Icons.school_outlined,
                title: 'No active training yet',
                message: "Once you're enrolled in a cohort, your materials will show here.",
                actionLabel: 'Browse trainings',
                onAction: () => context.go('/'),
              );
            }
            return const _CohortSection();
          },
          loading: () => const Center(child: CircularProgressIndicator(color: AppColors.primary)),
          error: (error, stackTrace) {
            logFirestoreError(
              AppConstants.studentsCollection,
              'currentStudentProvider (Materials)',
              error,
              stackTrace,
            );
            return const EmptyState(
              icon: Icons.error_outline,
              title: 'Something went wrong',
              message: 'Could not load your materials. Please try again later.',
            );
          },
        ),
      ),
    );
  }
}

class _CohortSection extends ConsumerWidget {
  const _CohortSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cohortAsync = ref.watch(currentCohortProvider);

    return cohortAsync.when(
      data: (cohort) {
        if (cohort == null) {
          return EmptyState(
            icon: Icons.school_outlined,
            title: 'No active training yet',
            message: "Once you're enrolled in a cohort, your materials will show here.",
            actionLabel: 'Browse trainings',
            onAction: () => context.go('/'),
          );
        }
        return _TrainingSection(cohort: cohort);
      },
      loading: () => const Center(child: CircularProgressIndicator(color: AppColors.primary)),
      error: (error, stackTrace) {
        logFirestoreError(
          AppConstants.cohortsCollection,
          'currentCohortProvider (Materials)',
          error,
          stackTrace,
        );
        return const EmptyState(
          icon: Icons.error_outline,
          title: 'Something went wrong',
          message: 'Could not load your cohort. Please try again later.',
        );
      },
    );
  }
}

class _TrainingSection extends ConsumerWidget {
  const _TrainingSection({required this.cohort});

  final CohortModel cohort;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final trainingAsync = ref.watch(trainingByIdProvider(cohort.trainingId));
    final materialsAsync = ref.watch(myTrainingMaterialsProvider);

    return trainingAsync.when(
      data: (training) {
        if (training == null) {
          return const EmptyState(
            icon: Icons.error_outline,
            title: 'Training not found',
            message: 'This training may no longer be available.',
          );
        }
        return materialsAsync.when(
          data: (materials) {
            if (materials.isEmpty) {
              return const EmptyState(
                icon: Icons.folder_open_outlined,
                title: 'No materials shared yet',
                message: 'Resources your trainer shares for this training will show up here.',
              );
            }
            return _MaterialsList(training: training, materials: materials);
          },
          loading: () => const Center(child: CircularProgressIndicator(color: AppColors.primary)),
          error: (error, stackTrace) {
            logFirestoreError(
              AppConstants.materialsCollection,
              'myTrainingMaterialsProvider (Materials)',
              error,
              stackTrace,
            );
            return const EmptyState(
              icon: Icons.error_outline,
              title: 'Something went wrong',
              message: 'Could not load your materials. Please try again later.',
            );
          },
        );
      },
      loading: () => const Center(child: CircularProgressIndicator(color: AppColors.primary)),
      error: (error, stackTrace) {
        logFirestoreError(
          AppConstants.trainingsCollection,
          'trainingByIdProvider (Materials)',
          error,
          stackTrace,
        );
        return const EmptyState(
          icon: Icons.error_outline,
          title: 'Something went wrong',
          message: 'Could not load this training. Please try again later.',
        );
      },
    );
  }
}

class _MaterialsList extends StatelessWidget {
  const _MaterialsList({required this.training, required this.materials});

  final TrainingModel training;
  final List<MaterialModel> materials;

  @override
  Widget build(BuildContext context) {
    final byModule = <int, List<MaterialModel>>{};
    for (final material in materials) {
      byModule.putIfAbsent(material.moduleOrder, () => []).add(material);
    }
    final moduleOrders = byModule.keys.toList()..sort();

    String moduleTitle(int order) {
      for (final module in training.curriculum) {
        if (module.order == order) return module.title;
      }
      // A material can outlive its module (curriculum edited later).
      return 'Module $order';
    }

    return ListView(
      padding: const EdgeInsets.all(AppSpacing.lg),
      children: [
        Text(training.title, style: AppTextStyles.headlineMedium),
        const SizedBox(height: AppSpacing.xs),
        Text(
          '${materials.length} ${materials.length == 1 ? 'resource' : 'resources'} shared by your trainer',
          style: AppTextStyles.bodyMedium.copyWith(color: AppColors.textSecondary),
        ),
        for (final order in moduleOrders) ...[
          const SizedBox(height: AppSpacing.lg),
          Text(moduleTitle(order), style: AppTextStyles.titleMedium),
          const SizedBox(height: AppSpacing.sm),
          for (final material in (byModule[order]!..sort((a, b) => b.uploadedAt.compareTo(a.uploadedAt))))
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: _MaterialRow(material: material),
            ),
        ],
      ],
    );
  }
}

class _MaterialRow extends StatelessWidget {
  const _MaterialRow({required this.material});

  final MaterialModel material;

  static IconData _iconFor(MaterialFileType type) {
    switch (type) {
      case MaterialFileType.pdf:
        return Icons.picture_as_pdf_outlined;
      case MaterialFileType.video:
        return Icons.play_circle_outline;
      case MaterialFileType.link:
        return Icons.link;
      case MaterialFileType.doc:
        return Icons.description_outlined;
      case MaterialFileType.other:
        return Icons.insert_drive_file_outlined;
    }
  }

  static String _labelFor(MaterialFileType type) {
    switch (type) {
      case MaterialFileType.pdf:
        return 'PDF';
      case MaterialFileType.video:
        return 'Video';
      case MaterialFileType.link:
        return 'Link';
      case MaterialFileType.doc:
        return 'Document';
      case MaterialFileType.other:
        return 'File';
    }
  }

  Future<void> _open(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final uri = Uri.tryParse(material.fileUrl);
    var opened = false;
    if (uri != null && uri.hasScheme) {
      try {
        opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
      } catch (_) {
        opened = false;
      }
    }
    if (!opened) {
      messenger.showSnackBar(const SnackBar(content: Text("Couldn't open this resource.")));
    }
  }

  @override
  Widget build(BuildContext context) {
    final isLink = material.fileType == MaterialFileType.link;

    return AppCard(
      onTap: () => _open(context),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: AppColors.primarySoft,
              borderRadius: BorderRadius.circular(AppRadius.chip),
            ),
            child: Icon(_iconFor(material.fileType), color: AppColors.primary),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  material.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.bodyMedium.copyWith(fontWeight: FontWeight.w600),
                ),
                Text(
                  '${_labelFor(material.fileType)} · ${DateFormat.yMMMd().format(material.uploadedAt)}',
                  style: AppTextStyles.bodySmall,
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: isLink ? 'Open link' : 'Download',
            icon: Icon(isLink ? Icons.open_in_new : Icons.download_outlined, color: AppColors.primary),
            onPressed: () => _open(context),
          ),
        ],
      ),
    );
  }
}
