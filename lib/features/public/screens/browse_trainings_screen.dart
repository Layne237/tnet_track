import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/routing/app_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/models/training_model.dart';
import '../../../providers/student_provider.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/app_logo.dart';
import '../../../shared/widgets/empty_state.dart';

/// Public landing screen listing published training tracks. No login
/// required — this is the default route for unauthenticated visitors and
/// prospective students.
class BrowseTrainingsScreen extends ConsumerStatefulWidget {
  const BrowseTrainingsScreen({super.key});

  @override
  ConsumerState<BrowseTrainingsScreen> createState() => _BrowseTrainingsScreenState();
}

class _BrowseTrainingsScreenState extends ConsumerState<BrowseTrainingsScreen> {
  String _searchQuery = '';
  String? _selectedCategory;

  List<TrainingModel> _applyFilters(List<TrainingModel> trainings) {
    return trainings.where((training) {
      final matchesSearch =
          _searchQuery.isEmpty || training.title.toLowerCase().contains(_searchQuery.toLowerCase());
      final matchesCategory = _selectedCategory == null || training.category == _selectedCategory;
      return matchesSearch && matchesCategory;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final trainingsAsync = ref.watch(allTrainingsProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.md, AppSpacing.lg, 0),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const AppLogo(size: 18, color: AppColors.primary),
                            const SizedBox(width: AppSpacing.xs),
                            Text(
                              'THE NET · DOUALA',
                              style: AppTextStyles.label.copyWith(color: AppColors.primary),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Text('Find your training', style: AppTextStyles.headlineMedium),
                      ],
                    ),
                  ),
                  OutlinedButton(
                    onPressed: () => context.push('/login'),
                    child: const Text('Sign in'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.lg),

            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
              child: TextField(
                onChanged: (value) => setState(() => _searchQuery = value),
                style: AppTextStyles.bodyMedium,
                decoration: InputDecoration(
                  hintText: 'Search programs, trainers…',
                  hintStyle: AppTextStyles.bodyMedium.copyWith(color: AppColors.textSecondary),
                  prefixIcon: const Icon(Icons.search, color: AppColors.textSecondary),
                  filled: true,
                  fillColor: AppColors.surface,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppRadius.input),
                    borderSide: const BorderSide(color: AppColors.border),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppRadius.input),
                    borderSide: const BorderSide(color: AppColors.border),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppRadius.input),
                    borderSide: const BorderSide(color: AppColors.primary, width: 1.5),
                  ),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.md),

            Expanded(
              child: trainingsAsync.when(
                data: (trainings) {
                  final categories = trainings.map((t) => t.category).whereType<String>().toSet().toList()..sort();
                  final filtered = _applyFilters(trainings);

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (categories.isNotEmpty)
                        SizedBox(
                          height: 36,
                          child: ListView(
                            scrollDirection: Axis.horizontal,
                            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
                            children: [
                              _CategoryChip(
                                label: 'All',
                                isSelected: _selectedCategory == null,
                                onTap: () => setState(() => _selectedCategory = null),
                              ),
                              for (final category in categories) ...[
                                const SizedBox(width: AppSpacing.sm),
                                _CategoryChip(
                                  label: category,
                                  isSelected: _selectedCategory == category,
                                  onTap: () => setState(() => _selectedCategory = category),
                                ),
                              ],
                            ],
                          ),
                        ),
                      if (categories.isNotEmpty) const SizedBox(height: AppSpacing.md),
                      if (trainings.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
                          child: Text(
                            '${filtered.length} program${filtered.length == 1 ? '' : 's'} open',
                            style: AppTextStyles.bodySmall,
                          ),
                        ),
                      const SizedBox(height: AppSpacing.sm),
                      Expanded(
                        child: trainings.isEmpty
                            ? const EmptyState(
                                icon: Icons.school_outlined,
                                title: 'No trainings open right now',
                                message: 'Check back soon — new programs are added regularly.',
                              )
                            : filtered.isEmpty
                                ? const EmptyState(
                                    icon: Icons.search_off,
                                    title: 'No matches',
                                    message: 'Try a different search or category.',
                                  )
                                : ListView.separated(
                                    padding: const EdgeInsets.fromLTRB(
                                      AppSpacing.lg,
                                      0,
                                      AppSpacing.lg,
                                      AppSpacing.lg,
                                    ),
                                    itemCount: filtered.length,
                                    separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.md),
                                    itemBuilder: (context, index) => _TrainingCard(training: filtered[index]),
                                  ),
                      ),
                    ],
                  );
                },
                loading: () => const Center(child: CircularProgressIndicator(color: AppColors.primary)),
                error: (error, stackTrace) => const EmptyState(
                  icon: Icons.error_outline,
                  title: 'Something went wrong',
                  message: 'Could not load trainings. Please try again later.',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CategoryChip extends StatelessWidget {
  const _CategoryChip({required this.label, required this.isSelected, required this.onTap});

  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.primary : AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadius.chip),
          border: Border.all(color: isSelected ? AppColors.primary : AppColors.border),
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          style: AppTextStyles.label.copyWith(
            color: isSelected ? AppColors.textOnPrimary : AppColors.textPrimary,
          ),
        ),
      ),
    );
  }
}

class _TrainingCard extends StatelessWidget {
  const _TrainingCard({required this.training});

  final TrainingModel training;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      onTap: () => context.push(AppRoutes.programDetailPath(training.id)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (training.category != null)
                  Text(
                    training.category!.toUpperCase(),
                    style: AppTextStyles.label.copyWith(color: AppColors.primary),
                  ),
                const SizedBox(height: AppSpacing.xs),
                Text(training.title, style: AppTextStyles.titleLarge),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  training.description,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.bodyMedium.copyWith(color: AppColors.textSecondary),
                ),
                const SizedBox(height: AppSpacing.sm),
                Row(
                  children: [
                    const Icon(Icons.schedule, size: 14, color: AppColors.textSecondary),
                    const SizedBox(width: AppSpacing.xs),
                    Text('${training.durationWeeks} weeks', style: AppTextStyles.bodySmall),
                    if (training.curriculum.isNotEmpty) ...[
                      const SizedBox(width: AppSpacing.md),
                      const Icon(Icons.menu_book_outlined, size: 14, color: AppColors.textSecondary),
                      const SizedBox(width: AppSpacing.xs),
                      Text('${training.curriculum.length} modules', style: AppTextStyles.bodySmall),
                    ],
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          const Icon(Icons.chevron_right, color: AppColors.textSecondary),
        ],
      ),
    );
  }
}
