import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/models/certificate_model.dart';
import '../../../data/models/cohort_model.dart';
import '../../../data/models/grade_model.dart';
import '../../../data/models/student_model.dart';
import '../../../data/models/trainer_model.dart';
import '../../../data/repositories/certificate_repository.dart';
import '../../../providers/student_provider.dart';
import '../../../providers/trainer_provider.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../../shared/widgets/primary_button.dart';

/// Pass/fail grading and evaluation for a cohort's students — the final
/// Trainer-flow screen. Marking a student `passed: true` here also unlocks
/// their [CertificateModel] for this track (see [_unlockCertificateIfNeeded]),
/// closing the loop for Screen 14 (My Certificate): a certificate is locked
/// specifically until a trainer records a passing evaluation.
///
/// Evaluation record ids are deterministic — `'{cohortId}_{studentId}'`, one
/// per student per cohort — so re-submitting a student's evaluation updates
/// it in place instead of duplicating, matching Attendance Marking's
/// established id convention (no `AttendanceRepository`/date component here
/// since grading isn't per-session).
class GradingEvaluationScreen extends ConsumerStatefulWidget {
  const GradingEvaluationScreen({super.key, required this.cohortId});

  final String cohortId;

  @override
  ConsumerState<GradingEvaluationScreen> createState() => _GradingEvaluationScreenState();
}

class _GradingEvaluationScreenState extends ConsumerState<GradingEvaluationScreen> {
  /// Existing records, keyed by studentId — used to pre-fill selections.
  final Map<String, GradeModel> _existingGrades = {};
  final Map<String, bool?> _passed = {};
  final Map<String, TextEditingController> _scoreControllers = {};
  final Map<String, TextEditingController> _notesControllers = {};
  final Set<String> _notesExpanded = {};

  bool _loadingExisting = true;
  bool _existingLoadFailed = false;
  bool _isSaving = false;

  // Refreshed every build via `ref.watch` below — see Attendance Marking's
  // identical comment on why a bare `ref.read` in an event handler isn't
  // safe here (it can still be loading if nothing else has watched it yet).
  TrainerModel? _currentTrainer;
  CohortModel? _cohort;

  @override
  void initState() {
    super.initState();
    _loadExisting();
  }

  @override
  void dispose() {
    for (final controller in _scoreControllers.values) {
      controller.dispose();
    }
    for (final controller in _notesControllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  TextEditingController _scoreController(String studentId) =>
      _scoreControllers.putIfAbsent(studentId, () => TextEditingController());

  TextEditingController _notesController(String studentId) =>
      _notesControllers.putIfAbsent(studentId, () => TextEditingController());

  static String _formatScore(double score) => score == score.roundToDouble() ? score.toStringAsFixed(0) : '$score';

  Future<void> _loadExisting() async {
    setState(() {
      _loadingExisting = true;
      _existingLoadFailed = false;
    });
    try {
      final grades = await ref.read(gradeRepositoryProvider).watchByCohort(widget.cohortId).first;
      if (!mounted) return;
      setState(() {
        _existingGrades
          ..clear()
          ..addEntries(grades.map((g) => MapEntry(g.studentId, g)));
        _passed
          ..clear()
          ..addEntries(grades.map((g) => MapEntry(g.studentId, g.passed)));
        for (final grade in grades) {
          if (grade.score != null) {
            _scoreController(grade.studentId).text = _formatScore(grade.score!);
          }
          if (grade.notes != null && grade.notes!.isNotEmpty) {
            _notesController(grade.studentId).text = grade.notes!;
            _notesExpanded.add(grade.studentId);
          }
        }
        _loadingExisting = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _existingLoadFailed = true;
        _loadingExisting = false;
      });
    }
  }

  void _setPassed(String studentId, bool passed) {
    setState(() {
      // Tapping the already-selected chip clears it, matching Attendance
      // Marking's undo-a-mis-tap behavior.
      _passed[studentId] = _passed[studentId] == passed ? null : passed;
    });
  }

  void _toggleNotes(String studentId) {
    setState(() {
      if (!_notesExpanded.add(studentId)) _notesExpanded.remove(studentId);
    });
  }

  Future<void> _submit() async {
    final touched = _passed.entries.where((e) => e.value != null).toList();
    if (touched.isEmpty || _isSaving) return;

    final trainer = _currentTrainer;
    final cohort = _cohort;
    if (trainer == null || cohort == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Couldn't determine the cohort or who's signed in. Please try again.")),
      );
      return;
    }

    setState(() => _isSaving = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final gradeRepository = ref.read(gradeRepositoryProvider);
      final certificateRepository = ref.read(certificateRepositoryProvider);
      final now = DateTime.now();

      for (final entry in touched) {
        final studentId = entry.key;
        final passed = entry.value!;
        final scoreText = _scoreControllers[studentId]?.text.trim() ?? '';
        final score = scoreText.isEmpty ? null : double.tryParse(scoreText);
        final notesText = _notesControllers[studentId]?.text.trim() ?? '';
        final id = '${widget.cohortId}_$studentId';

        await gradeRepository.create(
          id,
          GradeModel(
            id: id,
            studentId: studentId,
            cohortId: widget.cohortId,
            trainingId: cohort.trainingId,
            score: score,
            passed: passed,
            notes: notesText.isEmpty ? null : notesText,
            evaluatedByTrainerId: trainer.id,
            evaluatedAt: now,
          ),
        );

        if (passed) {
          await _unlockCertificateIfNeeded(
            certificateRepository: certificateRepository,
            studentId: studentId,
            trainingId: cohort.trainingId,
            cohortId: widget.cohortId,
          );
        }
        // Marked failed: any existing certificate for them is left alone.
      }

      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(content: Text('Evaluations saved for ${touched.length} ${touched.length == 1 ? 'student' : 'students'}.')),
      );
      await _loadExisting();
    } catch (error) {
      if (!mounted) return;
      messenger.showSnackBar(
        const SnackBar(content: Text("Couldn't save evaluations. Your entries are unchanged — please try again.")),
      );
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  /// Unlocks the student's certificate for [trainingId]: updates an
  /// existing record in place (found by student+training, regardless of
  /// how its id was generated) if one exists and isn't already unlocked,
  /// otherwise creates one with a fresh certificate number. A PDF/QR
  /// payload isn't generated here — that's future scope; this screen's job
  /// is only to flip the unlock state once a pass is on record.
  static Future<void> _unlockCertificateIfNeeded({
    required CertificateRepository certificateRepository,
    required String studentId,
    required String trainingId,
    required String cohortId,
  }) async {
    final existing = await certificateRepository.getByStudentAndTraining(studentId, trainingId);
    final now = DateTime.now();

    if (existing != null) {
      if (existing.isUnlocked) return; // already issued — nothing to change
      await certificateRepository.update(existing.id, {
        'isUnlocked': true,
        'dateIssued': Timestamp.fromDate(now),
      });
      return;
    }

    final id = '${trainingId}_$studentId';
    // Matches the app's existing "TNT-{year}-{4 digits}" convention (see
    // the seeded certificates) without needing an atomic sequence counter,
    // which this mock backend has no clean way to provide.
    final certificateNumber = 'TNT-${now.year}-${(now.millisecondsSinceEpoch % 10000).toString().padLeft(4, '0')}';
    await certificateRepository.create(
      id,
      CertificateModel(
        id: id,
        studentId: studentId,
        trainingId: trainingId,
        cohortId: cohortId,
        certificateNumber: certificateNumber,
        isUnlocked: true,
        dateIssued: now,
        createdAt: now,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cohortAsync = ref.watch(cohortByIdProvider(widget.cohortId));
    _currentTrainer = ref.watch(currentTrainerProvider).valueOrNull;
    _cohort = cohortAsync.valueOrNull;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: AppColors.textPrimary),
          onPressed: () => context.pop(),
        ),
        title: Text(
          'Grading${_cohort != null ? ' — ${_cohort!.name}' : ''}',
          style: AppTextStyles.titleLarge,
          overflow: TextOverflow.ellipsis,
        ),
      ),
      body: SafeArea(
        child: cohortAsync.when(
          data: (cohort) {
            if (cohort == null) {
              return const EmptyState(
                icon: Icons.error_outline,
                title: 'Cohort not found',
                message: 'This cohort may no longer be available.',
              );
            }
            if (_loadingExisting) {
              return const Center(child: CircularProgressIndicator(color: AppColors.primary));
            }
            if (cohort.studentIds.isEmpty) {
              return const EmptyState(
                icon: Icons.person_off_outlined,
                title: 'No students enrolled yet',
                message: 'Once staff assigns students to this cohort, they\'ll show up here.',
              );
            }

            final markedCount = _passed.values.where((p) => p != null).length;

            return Column(
              children: [
                if (_existingLoadFailed)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.md, AppSpacing.lg, 0),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        "Couldn't load existing evaluations — starting blank.",
                        style: AppTextStyles.bodySmall.copyWith(color: AppColors.error),
                      ),
                    ),
                  ),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    children: [
                      for (final studentId in cohort.studentIds)
                        Padding(
                          padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                          child: _StudentGradeRow(
                            studentId: studentId,
                            passed: _passed[studentId],
                            scoreController: _scoreController(studentId),
                            notesController: _notesController(studentId),
                            notesExpanded: _notesExpanded.contains(studentId),
                            onSetPassed: (passed) => _setPassed(studentId, passed),
                            onToggleNotes: () => _toggleNotes(studentId),
                          ),
                        ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(AppSpacing.lg, 0, AppSpacing.lg, AppSpacing.lg),
                  child: PrimaryButton(
                    label: 'Submit Evaluations ($markedCount/${cohort.studentIds.length})',
                    isLoading: _isSaving,
                    onPressed: markedCount > 0 ? _submit : null,
                  ),
                ),
              ],
            );
          },
          loading: () => const Center(child: CircularProgressIndicator(color: AppColors.primary)),
          error: (error, stackTrace) => const EmptyState(
            icon: Icons.error_outline,
            title: 'Something went wrong',
            message: 'Could not load this cohort. Please try again later.',
          ),
        ),
      ),
    );
  }
}

class _StudentGradeRow extends ConsumerWidget {
  const _StudentGradeRow({
    required this.studentId,
    required this.passed,
    required this.scoreController,
    required this.notesController,
    required this.notesExpanded,
    required this.onSetPassed,
    required this.onToggleNotes,
  });

  final String studentId;
  final bool? passed;
  final TextEditingController scoreController;
  final TextEditingController notesController;
  final bool notesExpanded;
  final ValueChanged<bool> onSetPassed;
  final VoidCallback onToggleNotes;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final student = ref.watch(studentByIdProvider(studentId)).valueOrNull;
    final hasNote = notesController.text.isNotEmpty;

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _Avatar(student: student),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  student?.name ?? 'Student',
                  style: AppTextStyles.bodyMedium.copyWith(fontWeight: FontWeight.w600),
                ),
              ),
              SizedBox(
                width: 64,
                child: TextField(
                  controller: scoreController,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  textAlign: TextAlign.center,
                  decoration: const InputDecoration(
                    isDense: true,
                    hintText: 'Score',
                    contentPadding: EdgeInsets.symmetric(vertical: 8, horizontal: 4),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              Expanded(
                child: _PassFailChip(
                  label: 'Pass',
                  color: AppColors.success,
                  selected: passed == true,
                  onTap: () => onSetPassed(true),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: _PassFailChip(
                  label: 'Fail',
                  color: AppColors.error,
                  selected: passed == false,
                  onTap: () => onSetPassed(false),
                ),
              ),
              const SizedBox(width: 6),
              IconButton(
                tooltip: notesExpanded ? 'Hide note' : 'Add note',
                icon: Icon(
                  notesExpanded || hasNote ? Icons.sticky_note_2 : Icons.sticky_note_2_outlined,
                  color: notesExpanded || hasNote ? AppColors.primary : AppColors.textSecondary,
                ),
                onPressed: onToggleNotes,
              ),
            ],
          ),
          if (notesExpanded) ...[
            const SizedBox(height: AppSpacing.xs),
            TextField(
              controller: notesController,
              maxLines: 2,
              decoration: const InputDecoration(isDense: true, hintText: 'Evaluation notes (optional)'),
            ),
          ],
        ],
      ),
    );
  }
}

class _PassFailChip extends StatelessWidget {
  const _PassFailChip({required this.label, required this.color, required this.selected, required this.onTap});

  final String label;
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? color.withValues(alpha: 0.12) : AppColors.background,
      borderRadius: BorderRadius.circular(AppRadius.chip),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.chip),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.chip),
            border: Border.all(color: selected ? color : AppColors.border),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: AppTextStyles.bodySmall.copyWith(
              color: selected ? color : AppColors.textSecondary,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
            ),
          ),
        ),
      ),
    );
  }
}

class _Avatar extends StatelessWidget {
  const _Avatar({required this.student});

  final StudentModel? student;

  @override
  Widget build(BuildContext context) {
    final photoUrl = student?.profilePhotoUrl;
    final hasPhoto = photoUrl != null && photoUrl.isNotEmpty;

    return CircleAvatar(
      radius: 18,
      backgroundColor: AppColors.primarySoft,
      backgroundImage: hasPhoto ? NetworkImage(photoUrl) : null,
      child: hasPhoto ? null : const Icon(Icons.person, size: 16, color: AppColors.primary),
    );
  }
}
