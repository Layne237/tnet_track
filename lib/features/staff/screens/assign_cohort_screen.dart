import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/models/application_model.dart';
import '../../../data/models/cohort_model.dart';
import '../../../data/models/student_model.dart';
import '../../../data/models/trainer_model.dart';
import '../../../providers/auth_provider.dart';
import '../../../providers/staff_provider.dart';
import '../../../providers/student_provider.dart';
import '../../../providers/trainer_provider.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../../shared/widgets/primary_button.dart';

/// Lets staff enroll either an existing registry student with no current
/// cohort, or a just-approved application, into an upcoming/active cohort.
/// This is where the Application -> Student gap confirmed at Screen 23
/// actually closes: for the application entry point, assigning a cohort is
/// what creates the real [StudentModel] doc.
///
/// One screen, two entry points — [studentId] (from Student Registry) and
/// [applicationId] (from the Applications Inbox's Reviewed tab) are
/// mutually exclusive; exactly one must be provided.
class AssignCohortScreen extends ConsumerStatefulWidget {
  const AssignCohortScreen({super.key, this.studentId, this.applicationId})
      : assert(
          (studentId == null) != (applicationId == null),
          'Provide exactly one of studentId or applicationId',
        );

  final String? studentId;
  final String? applicationId;

  @override
  ConsumerState<AssignCohortScreen> createState() => _AssignCohortScreenState();
}

class _AssignCohortScreenState extends ConsumerState<AssignCohortScreen> {
  String? _selectedCohortId;
  bool _isSubmitting = false;
  String? _errorMessage;

  // Cached every build via `ref.watch` below so the submit handler always
  // has the latest resolved value to read from synchronously — a bare
  // `ref.read` in a handler can come back loading/null if nothing else has
  // watched the provider yet (same gotcha as Attendance Marking's
  // `currentTrainerProvider` fix).
  ApplicationModel? _application;
  String? _linkedUserId;

  Future<void> _assign(CohortModel cohort) async {
    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    try {
      final cohortRepo = ref.read(cohortRepositoryProvider);
      final studentRepo = ref.read(studentRepositoryProvider);

      // Re-fetch the cohort right before writing — the list on screen may
      // be a few seconds stale, and the full/already-enrolled checks below
      // need the freshest seat count.
      final freshCohort = await cohortRepo.getById(cohort.id) ?? cohort;

      final resolvedStudentId = widget.studentId ?? await _resolveOrCreateStudentId();
      final existingStudent = await studentRepo.getById(resolvedStudentId);

      final alreadyEnrolled =
          freshCohort.studentIds.contains(resolvedStudentId) || existingStudent?.currentCohortId == freshCohort.id;
      if (alreadyEnrolled) {
        throw const _AssignmentBlocked('This student is already in this cohort.');
      }
      final isFull = freshCohort.maxCapacity != null && freshCohort.studentIds.length >= freshCohort.maxCapacity!;
      if (isFull) {
        throw const _AssignmentBlocked('This cohort is full.');
      }

      final studentToSave = _buildStudentToSave(resolvedStudentId, existingStudent, freshCohort);
      // A full set(), not a partial update — but built above by merging
      // onto the freshly-fetched existing doc (when there is one), so this
      // is write-equivalent to an update, not a silent overwrite.
      await studentRepo.create(resolvedStudentId, studentToSave);

      final updatedStudentIds = {...freshCohort.studentIds, resolvedStudentId}.toList();
      await cohortRepo.update(freshCohort.id, {'studentIds': updatedStudentIds});

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Student assigned to cohort.')),
      );
      context.pop();
    } on _AssignmentBlocked catch (e) {
      setState(() => _errorMessage = e.message);
    } catch (_) {
      setState(() => _errorMessage = "Couldn't assign this student. Please try again.");
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  /// Resolves the student doc id for the application entry point.
  ///
  /// Priority:
  /// 1. an existing `users/{uid}` account with the same (normalized) email —
  ///    use that uid so the student doc id matches the applicant's real Auth
  ///    uid;
  /// 2. an existing `students` record with the same email (a pre-signup
  ///    record created earlier by staff) — reuse its id so we don't create a
  ///    duplicate;
  /// 3. otherwise fall back to the application id (deterministic, so retries
  ///    after a partial failure target the same doc).
  Future<String> _resolveOrCreateStudentId() async {
    final application = _application!;
    final email = application.email.trim().toLowerCase();
    _linkedUserId = null;

    final matchedUid = await ref.read(authServiceProvider).findUserIdByEmail(email);
    if (matchedUid != null) {
      _linkedUserId = matchedUid;
      return matchedUid;
    }

    final existingByEmail = await ref.read(studentRepositoryProvider).findByEmail(email);
    if (existingByEmail != null) return existingByEmail.id;

    return application.id;
  }

  StudentModel _buildStudentToSave(String id, StudentModel? existing, CohortModel cohort) {
    if (existing != null) {
      return existing.copyWith(
        email: existing.email.trim().toLowerCase(),
        userId: id == _linkedUserId ? id : existing.userId,
        enrolledTracks: {...existing.enrolledTracks, cohort.trainingId}.toList(),
        currentCohortId: cohort.id,
        status: EnrollmentStatus.active,
      );
    }

    final application = _application!;
    return StudentModel(
      id: id,
      name: application.applicantName,
      email: application.email.trim().toLowerCase(),
      phone: application.phone,
      userId: id == _linkedUserId ? id : null,
      enrolledTracks: [cohort.trainingId],
      currentCohortId: cohort.id,
      status: EnrollmentStatus.active,
      gender: application.gender,
      dateOfBirth: application.dateOfBirth,
      city: application.city,
      highestEducation: application.highestEducation,
      createdAt: DateTime.now(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final studentId = widget.studentId;
    final applicationId = widget.applicationId;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: AppColors.textPrimary),
          onPressed: () => context.pop(),
        ),
        title: Text('Assign to Cohort', style: AppTextStyles.titleLarge),
      ),
      body: SafeArea(
        child: studentId != null ? _buildForStudent(studentId) : _buildForApplication(applicationId!),
      ),
    );
  }

  Widget _buildForStudent(String studentId) {
    final studentAsync = ref.watch(studentByIdProvider(studentId));

    return studentAsync.when(
      data: (student) {
        if (student == null) {
          return const EmptyState(
            icon: Icons.person_off_outlined,
            title: 'Student not found',
            message: 'This student may have been removed.',
          );
        }
        return _buildBody(
          headerTitle: student.name,
          headerSubtitle: student.email,
          eligibleCohorts: (allCohorts) => allCohorts.where(_isOpenStatus).toList(),
          noCohortsMessage: 'No open cohorts right now.',
        );
      },
      loading: () => const Center(child: CircularProgressIndicator(color: AppColors.primary)),
      error: (error, stackTrace) => const EmptyState(
        icon: Icons.error_outline,
        title: 'Something went wrong',
        message: 'Could not load this student. Please try again later.',
      ),
    );
  }

  Widget _buildForApplication(String applicationId) {
    final applicationAsync = ref.watch(applicationByIdProvider(applicationId));

    return applicationAsync.when(
      data: (application) {
        if (application == null) {
          return const EmptyState(
            icon: Icons.assignment_late_outlined,
            title: 'Application not found',
            message: 'This application may have been removed.',
          );
        }
        _application = application;
        final training = ref.watch(trainingByIdProvider(application.trainingId)).valueOrNull;

        return _buildBody(
          headerTitle: application.applicantName,
          headerSubtitle: application.email,
          headerTrailingLine: training == null ? null : 'Applied to ${training.title}',
          eligibleCohorts: (allCohorts) =>
              allCohorts.where(_isOpenStatus).where((c) => c.trainingId == application.trainingId).toList(),
          preferredCohortId: application.preferredCohortId,
          noCohortsMessage: 'No open cohorts for this track yet.',
        );
      },
      loading: () => const Center(child: CircularProgressIndicator(color: AppColors.primary)),
      error: (error, stackTrace) => const EmptyState(
        icon: Icons.error_outline,
        title: 'Something went wrong',
        message: 'Could not load this application. Please try again later.',
      ),
    );
  }

  bool _isOpenStatus(CohortModel cohort) => cohort.status == CohortStatus.upcoming || cohort.status == CohortStatus.active;

  Widget _buildBody({
    required String headerTitle,
    required String headerSubtitle,
    required List<CohortModel> Function(List<CohortModel> allCohorts) eligibleCohorts,
    required String noCohortsMessage,
    String? headerTrailingLine,
    String? preferredCohortId,
  }) {
    final allCohortsAsync = ref.watch(allCohortsProvider);

    return allCohortsAsync.when(
      data: (allCohorts) {
        final eligible = eligibleCohorts(allCohorts)..sort((a, b) => a.startDate.compareTo(b.startDate));
        final effectiveSelection = _selectedCohortId ??
            (preferredCohortId != null && eligible.any((c) => c.id == preferredCohortId) ? preferredCohortId : null);

        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: _HeaderCard(title: headerTitle, subtitle: headerSubtitle, trailingLine: headerTrailingLine),
            ),
            Expanded(
              child: eligible.isEmpty
                  ? EmptyState(icon: Icons.event_busy_outlined, title: 'No open cohorts', message: noCohortsMessage)
                  : ListView(
                      padding: const EdgeInsets.fromLTRB(AppSpacing.lg, 0, AppSpacing.lg, AppSpacing.lg),
                      children: [
                        for (final cohort in eligible)
                          Padding(
                            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                            child: _CohortOptionCard(
                              cohort: cohort,
                              selected: cohort.id == effectiveSelection,
                              showTrainingTitle: widget.studentId != null,
                              onTap: () => setState(() {
                                _selectedCohortId = cohort.id;
                                _errorMessage = null;
                              }),
                            ),
                          ),
                      ],
                    ),
            ),
            if (_errorMessage != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(AppSpacing.lg, 0, AppSpacing.lg, AppSpacing.sm),
                child: Text(_errorMessage!, style: AppTextStyles.bodySmall.copyWith(color: AppColors.error)),
              ),
            if (eligible.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(AppSpacing.lg, 0, AppSpacing.lg, AppSpacing.lg),
                child: PrimaryButton(
                  label: 'Assign',
                  isLoading: _isSubmitting,
                  onPressed: effectiveSelection == null
                      ? null
                      : () => _assign(eligible.firstWhere((c) => c.id == effectiveSelection)),
                ),
              ),
          ],
        );
      },
      loading: () => const Center(child: CircularProgressIndicator(color: AppColors.primary)),
      error: (error, stackTrace) => const EmptyState(
        icon: Icons.error_outline,
        title: 'Something went wrong',
        message: 'Could not load cohorts. Please try again later.',
      ),
    );
  }
}

class _AssignmentBlocked implements Exception {
  const _AssignmentBlocked(this.message);
  final String message;
}

class _HeaderCard extends StatelessWidget {
  const _HeaderCard({required this.title, required this.subtitle, this.trailingLine});

  final String title;
  final String subtitle;
  final String? trailingLine;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Row(
        children: [
          const CircleAvatar(
            radius: 20,
            backgroundColor: AppColors.primarySoft,
            child: Icon(Icons.person, size: 18, color: AppColors.primary),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: AppTextStyles.bodyMedium.copyWith(fontWeight: FontWeight.w700)),
                const SizedBox(height: 2),
                Text(subtitle, style: AppTextStyles.bodySmall),
                if (trailingLine != null) ...[
                  const SizedBox(height: 2),
                  Text(trailingLine!, style: AppTextStyles.bodySmall.copyWith(color: AppColors.primary)),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CohortOptionCard extends ConsumerWidget {
  const _CohortOptionCard({
    required this.cohort,
    required this.selected,
    required this.showTrainingTitle,
    required this.onTap,
  });

  final CohortModel cohort;
  final bool selected;
  final bool showTrainingTitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final training = showTrainingTitle ? ref.watch(trainingByIdProvider(cohort.trainingId)).valueOrNull : null;
    final trainers = cohort.trainerIds
        .map((id) => ref.watch(trainerByIdProvider(id)).valueOrNull)
        .whereType<TrainerModel>()
        .toList();
    final isFull = cohort.maxCapacity != null && cohort.studentIds.length >= cohort.maxCapacity!;
    final seatsLeft = cohort.maxCapacity == null ? null : cohort.maxCapacity! - cohort.studentIds.length;

    final titleLine = [if (showTrainingTitle) training?.title, cohort.name]
        .where((s) => s != null && s.isNotEmpty)
        .join(' · ');
    final detailParts = [
      if (trainers.isNotEmpty) trainers.map((t) => t.name).join(', '),
      'Starts ${DateFormat.yMMMd().format(cohort.startDate)}',
    ];

    return Opacity(
      opacity: isFull ? 0.5 : 1,
      child: AppCard(
        onTap: isFull ? null : onTap,
        child: Row(
          children: [
            Icon(
              selected ? Icons.radio_button_checked : Icons.radio_button_unchecked,
              color: selected ? AppColors.primary : AppColors.textSecondary,
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(titleLine, style: AppTextStyles.bodyMedium.copyWith(fontWeight: FontWeight.w600)),
                  const SizedBox(height: 2),
                  Text(detailParts.join(' · '), style: AppTextStyles.bodySmall),
                  if (seatsLeft != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      isFull ? 'Full' : '$seatsLeft seats left',
                      style: AppTextStyles.bodySmall.copyWith(color: isFull ? AppColors.error : AppColors.textSecondary),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
