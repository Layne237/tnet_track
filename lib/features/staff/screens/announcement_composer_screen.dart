import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/models/announcement_model.dart';
import '../../../data/models/cohort_model.dart';
import '../../../data/models/training_model.dart';
import '../../../providers/auth_provider.dart';
import '../../../providers/staff_provider.dart';
import '../../../providers/student_provider.dart';
import '../../../providers/trainer_provider.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../../shared/widgets/primary_button.dart';

enum _Audience { everyone, track, cohort }

/// Lets staff compose and immediately publish an announcement, choosing
/// whether it reaches every student, one track, or one cohort —
/// [AnnouncementModel.cohortId]/[trainingId] are mutually exclusive, so at
/// most one ever gets set here. No scheduled-send: the model has no such
/// field, and `postedAt` is always the moment of publishing.
class AnnouncementComposerScreen extends ConsumerStatefulWidget {
  const AnnouncementComposerScreen({super.key});

  @override
  ConsumerState<AnnouncementComposerScreen> createState() =>
      _AnnouncementComposerScreenState();
}

class _AnnouncementComposerScreenState
    extends ConsumerState<AnnouncementComposerScreen> {
  final _titleController = TextEditingController();
  final _messageController = TextEditingController();

  _Audience _audience = _Audience.everyone;
  String? _selectedTrainingId;
  String? _selectedCohortId;

  bool _isSubmitting = false;
  String? _errorMessage;

  // Cached every build via `ref.watch` below — a bare `ref.read` inside the
  // publish handler can come back loading/null if nothing else has watched
  // this provider yet (same gotcha as Grading & Evaluation's
  // `currentTrainerProvider` fix).
  String? _staffUid;
  String? _staffName;

  @override
  void dispose() {
    _titleController.dispose();
    _messageController.dispose();
    super.dispose();
  }

  bool _canPublish() {
    if (_titleController.text.trim().isEmpty || _messageController.text.trim().isEmpty) {
      return false;
    }
    switch (_audience) {
      case _Audience.everyone:
        return true;
      case _Audience.track:
        return _selectedTrainingId != null;
      case _Audience.cohort:
        return _selectedCohortId != null;
    }
  }

  Future<void> _publish() async {
    final staffUid = _staffUid;
    final staffName = _staffName;
    if (staffUid == null || staffName == null) {
      setState(
        () => _errorMessage =
            "Couldn't determine who's signed in. Please try again.",
      );
      return;
    }

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    try {
      final announcement = AnnouncementModel(
        id: '', // ignored by toFirestore() — the real id comes from submit()'s auto-generated doc.
        title: _titleController.text.trim(),
        message: _messageController.text.trim(),
        postedByStaffId: staffUid,
        postedByName: staffName,
        cohortId: _audience == _Audience.cohort ? _selectedCohortId : null,
        trainingId: _audience == _Audience.track ? _selectedTrainingId : null,
        postedAt: DateTime.now(),
      );
      await ref.read(announcementRepositoryProvider).submit(announcement);

      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Announcement published.')));
      context.pop();
    } catch (_) {
      setState(
        () => _errorMessage =
            "Couldn't publish this announcement. Please try again.",
      );
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    _staffUid = ref.watch(authStateChangesProvider).valueOrNull?.uid;
    _staffName =
        ref.watch(currentStaffProfileProvider).valueOrNull?['fullName']
            as String?;

    final trainingsAsync = ref.watch(allTrainingsForStaffProvider);
    final cohortsAsync = ref.watch(allCohortsProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: AppColors.textPrimary),
          onPressed: () => context.pop(),
        ),
        title: Text('New Announcement', style: AppTextStyles.titleLarge),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: _titleController,
                maxLength: 80,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(labelText: 'Title'),
              ),
              const SizedBox(height: AppSpacing.md),
              TextField(
                controller: _messageController,
                maxLength: 1000,
                maxLines: 5,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(
                  labelText: 'Message',
                  alignLabelWithHint: true,
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              Text('Audience', style: AppTextStyles.titleMedium),
              const SizedBox(height: AppSpacing.sm),
              Row(
                children: [
                  Expanded(
                    child: _AudienceChip(
                      label: 'Everyone',
                      selected: _audience == _Audience.everyone,
                      onTap: () =>
                          setState(() => _audience = _Audience.everyone),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: _AudienceChip(
                      label: 'A track',
                      selected: _audience == _Audience.track,
                      onTap: () => setState(() => _audience = _Audience.track),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: _AudienceChip(
                      label: 'A cohort',
                      selected: _audience == _Audience.cohort,
                      onTap: () => setState(() => _audience = _Audience.cohort),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              if (_audience == _Audience.track)
                _buildTrackPicker(trainingsAsync),
              if (_audience == _Audience.cohort)
                _buildCohortPicker(cohortsAsync, trainingsAsync),
              const SizedBox(height: AppSpacing.sm),
              Text(
                _previewLine(
                  trainingsAsync.valueOrNull,
                  cohortsAsync.valueOrNull,
                ),
                style: AppTextStyles.bodySmall.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
              if (_errorMessage != null) ...[
                const SizedBox(height: AppSpacing.sm),
                Text(
                  _errorMessage!,
                  style: AppTextStyles.bodySmall.copyWith(
                    color: AppColors.error,
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.lg),
              PrimaryButton(
                label: 'Publish',
                isLoading: _isSubmitting,
                onPressed: _canPublish() && !_isSubmitting ? _publish : null,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTrackPicker(AsyncValue<List<TrainingModel>> trainingsAsync) {
    return trainingsAsync.when(
      data: (trainings) {
        if (trainings.isEmpty) {
          return const EmptyState(
            icon: Icons.menu_book_outlined,
            title: 'No tracks available',
          );
        }
        return DropdownButtonFormField<String?>(
          initialValue: _selectedTrainingId,
          isExpanded: true,
          decoration: const InputDecoration(labelText: 'Track', isDense: true),
          items: [
            for (final training in trainings)
              DropdownMenuItem<String?>(
                value: training.id,
                child: Text(training.title),
              ),
          ],
          onChanged: (value) => setState(() => _selectedTrainingId = value),
        );
      },
      loading: () => const Padding(
        padding: EdgeInsets.symmetric(vertical: AppSpacing.md),
        child: Center(
          child: CircularProgressIndicator(color: AppColors.primary),
        ),
      ),
      error: (error, stackTrace) => Text(
        'Could not load tracks. Please try again later.',
        style: AppTextStyles.bodySmall.copyWith(color: AppColors.error),
      ),
    );
  }

  Widget _buildCohortPicker(
    AsyncValue<List<CohortModel>> cohortsAsync,
    AsyncValue<List<TrainingModel>> trainingsAsync,
  ) {
    return cohortsAsync.when(
      data: (cohorts) {
        if (cohorts.isEmpty) {
          return const EmptyState(
            icon: Icons.groups_outlined,
            title: 'No cohorts available',
          );
        }
        final trainingTitles = <String, String>{
          for (final training
              in trainingsAsync.valueOrNull ?? const <TrainingModel>[])
            training.id: training.title,
        };
        return DropdownButtonFormField<String?>(
          initialValue: _selectedCohortId,
          isExpanded: true,
          decoration: const InputDecoration(labelText: 'Cohort', isDense: true),
          items: [
            for (final cohort in cohorts)
              DropdownMenuItem<String?>(
                value: cohort.id,
                child: Text(
                  '${trainingTitles[cohort.trainingId] ?? 'Training'} — ${cohort.name} (${_cohortStatusLabel(cohort.status)})',
                  overflow: TextOverflow.ellipsis,
                ),
              ),
          ],
          onChanged: (value) => setState(() => _selectedCohortId = value),
        );
      },
      loading: () => const Padding(
        padding: EdgeInsets.symmetric(vertical: AppSpacing.md),
        child: Center(
          child: CircularProgressIndicator(color: AppColors.primary),
        ),
      ),
      error: (error, stackTrace) => Text(
        'Could not load cohorts. Please try again later.',
        style: AppTextStyles.bodySmall.copyWith(color: AppColors.error),
      ),
    );
  }

  String _previewLine(
    List<TrainingModel>? trainings,
    List<CohortModel>? cohorts,
  ) {
    switch (_audience) {
      case _Audience.everyone:
        return 'Visible to all students.';
      case _Audience.track:
        final title = trainings
            ?.where((t) => t.id == _selectedTrainingId)
            .firstOrNull
            ?.title;
        return title == null
            ? 'Choose a track above.'
            : 'Visible to all students enrolled in $title.';
      case _Audience.cohort:
        final cohort = cohorts
            ?.where((c) => c.id == _selectedCohortId)
            .firstOrNull;
        return cohort == null
            ? 'Choose a cohort above.'
            : 'Visible to all students enrolled in ${cohort.name}.';
    }
  }
}

String _cohortStatusLabel(CohortStatus status) {
  switch (status) {
    case CohortStatus.active:
      return 'Active';
    case CohortStatus.upcoming:
      return 'Upcoming';
    case CohortStatus.completed:
      return 'Completed';
  }
}

class _AudienceChip extends StatelessWidget {
  const _AudienceChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? AppColors.primarySoft : AppColors.background,
      borderRadius: BorderRadius.circular(AppRadius.chip),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.chip),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.chip),
            border: Border.all(
              color: selected ? AppColors.primary : AppColors.border,
            ),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: AppTextStyles.bodySmall.copyWith(
              color: selected ? AppColors.primary : AppColors.textSecondary,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
            ),
          ),
        ),
      ),
    );
  }
}
