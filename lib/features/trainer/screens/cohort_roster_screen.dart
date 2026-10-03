import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/routing/app_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/models/attendance_model.dart';
import '../../../data/models/cohort_model.dart';
import '../../../data/models/student_model.dart';
import '../../../providers/student_provider.dart';
import '../../../providers/trainer_provider.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../../shared/widgets/primary_button.dart';
import '../../../shared/widgets/secondary_button.dart';
import '../../../shared/widgets/status_badge.dart';

/// Roster of students enrolled in a given cohort, for a trainer to review
/// before marking attendance or grading. Reached from Trainer Home with
/// just a cohort id — a sub-screen, not an entry point, so it keeps a back
/// button rather than the shared `AppLogo`.
class CohortRosterScreen extends ConsumerWidget {
  const CohortRosterScreen({super.key, required this.cohortId});

  final String cohortId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cohortAsync = ref.watch(cohortByIdProvider(cohortId));

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: AppColors.textPrimary),
          onPressed: () => context.pop(),
        ),
        title: cohortAsync.valueOrNull != null ? _RosterTitle(cohort: cohortAsync.valueOrNull!) : const Text('Cohort Roster'),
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
            return _RosterBody(cohort: cohort);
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

class _RosterTitle extends ConsumerWidget {
  const _RosterTitle({required this.cohort});

  final CohortModel cohort;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final training = ref.watch(trainingByIdProvider(cohort.trainingId)).valueOrNull;
    final title = training == null ? cohort.name : '${training.title} — ${cohort.name}';
    return Text(title, style: AppTextStyles.titleLarge, overflow: TextOverflow.ellipsis);
  }
}

class _RosterBody extends ConsumerWidget {
  const _RosterBody({required this.cohort});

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
    final (status, statusLabel) = _statusStyle(cohort.status);
    // Attendance is fetched once for the whole cohort and grouped
    // client-side below — a load failure here shouldn't block the roster
    // itself from rendering, so it's read via `valueOrNull` rather than
    // propagating through an outer `.when`.
    final attendance = ref.watch(cohortAttendanceProvider(cohort.id)).valueOrNull;
    final attendanceLoadFailed = ref.watch(cohortAttendanceProvider(cohort.id)).hasError;

    final attendanceByStudent = <String, List<AttendanceModel>>{};
    if (attendance != null) {
      for (final record in attendance) {
        attendanceByStudent.putIfAbsent(record.studentId, () => []).add(record);
      }
    }

    return ListView(
      padding: const EdgeInsets.all(AppSpacing.lg),
      children: [
        Row(
          children: [
            Text(
              '${cohort.studentIds.length} ${cohort.studentIds.length == 1 ? 'student' : 'students'}',
              style: AppTextStyles.bodyMedium.copyWith(color: AppColors.textSecondary),
            ),
            const Spacer(),
            StatusBadge(status: status, label: statusLabel),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        Row(
          children: [
            Expanded(
              child: PrimaryButton(
                label: 'Attendance',
                icon: Icons.checklist_outlined,
                onPressed: () => context.push(AppRoutes.attendanceMarkingPath(cohort.id)),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: SecondaryButton(
                label: 'Grading',
                icon: Icons.grade_outlined,
                onPressed: () => context.push(AppRoutes.gradingEvaluationPath(cohort.id)),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: SecondaryButton(
                label: 'Materials',
                icon: Icons.upload_file_outlined,
                onPressed: () => context.push(AppRoutes.materialsUploadPath(cohort.id)),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        Text('Roster', style: AppTextStyles.titleMedium),
        const SizedBox(height: AppSpacing.sm),
        if (attendanceLoadFailed)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
            child: Text(
              "Couldn't load attendance summaries — showing the roster without them.",
              style: AppTextStyles.bodySmall.copyWith(color: AppColors.error),
            ),
          ),
        if (cohort.studentIds.isEmpty)
          const EmptyState(
            icon: Icons.person_off_outlined,
            title: 'No students enrolled yet',
            message: 'Once staff assigns students to this cohort, they\'ll show up here.',
          )
        else
          for (final studentId in cohort.studentIds)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: _StudentRow(
                studentId: studentId,
                cohortId: cohort.id,
                attendance: attendanceByStudent[studentId],
              ),
            ),
      ],
    );
  }
}

class _StudentRow extends ConsumerWidget {
  const _StudentRow({required this.studentId, required this.cohortId, required this.attendance});

  final String studentId;
  final String cohortId;

  /// Null while attendance is still loading or failed to load; an empty
  /// list means it loaded fine but this student has no records yet.
  final List<AttendanceModel>? attendance;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final studentAsync = ref.watch(studentByIdProvider(studentId));
    final student = studentAsync.valueOrNull;

    return AppCard(
      child: Row(
        children: [
          _Avatar(student: student),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  student?.name ?? (studentAsync.isLoading ? 'Loading…' : 'Unknown student'),
                  style: AppTextStyles.bodyMedium.copyWith(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 2),
                Text(_attendanceLabel(), style: AppTextStyles.bodySmall),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _attendanceLabel() {
    if (attendance == null) return 'Attendance unavailable';
    if (attendance!.isEmpty) return 'No sessions yet';
    final attended = attendance!
        .where((a) => a.status == AttendanceStatus.present || a.status == AttendanceStatus.late)
        .length;
    return '$attended/${attendance!.length} sessions';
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
      radius: 20,
      backgroundColor: AppColors.primarySoft,
      backgroundImage: hasPhoto ? NetworkImage(photoUrl) : null,
      child: hasPhoto ? null : const Icon(Icons.person, size: 18, color: AppColors.primary),
    );
  }
}
