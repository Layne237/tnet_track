import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/constants/app_constants.dart';
import '../core/utils/firestore_error.dart';
import '../data/models/attendance_model.dart';
import '../data/models/cohort_model.dart';
import '../data/models/grade_model.dart';
import '../data/models/trainer_model.dart';
import '../data/repositories/attendance_repository.dart';
import '../data/repositories/cohort_repository.dart';
import '../data/repositories/grade_repository.dart';
import '../data/repositories/trainer_repository.dart';
import '../data/services/storage_service.dart';
import 'auth_provider.dart';

// Repository providers. Cohorts, attendance, and grades are primarily
// written here (trainer roster/attendance-marking/grading flows) and
// imported elsewhere (staff cohort assignment, student progress views)
// rather than redeclared.
final trainerRepositoryProvider = Provider<TrainerRepository>((ref) => TrainerRepository());
final cohortRepositoryProvider = Provider<CohortRepository>((ref) => CohortRepository());
final attendanceRepositoryProvider = Provider<AttendanceRepository>((ref) => AttendanceRepository());
final gradeRepositoryProvider = Provider<GradeRepository>((ref) => GradeRepository());
final storageServiceProvider = Provider<StorageService>((ref) => StorageService());

/// The [TrainerModel] for the currently signed-in user.
final currentTrainerProvider = StreamProvider<TrainerModel?>((ref) {
  final user = ref.watch(authStateChangesProvider).value;
  if (user == null) return Stream.value(null);
  return ref.watch(trainerRepositoryProvider).watchById(user.uid);
});

/// Cohorts assigned to the signed-in trainer, for their home/roster screens.
final myCohortsProvider = StreamProvider<List<CohortModel>>((ref) {
  final user = ref.watch(authStateChangesProvider).value;
  if (user == null) return Stream.value(const []);
  return ref.watch(cohortRepositoryProvider).watchByTrainer(user.uid);
});

/// A single trainer by id, for displaying a trainer's name on cohort cards
/// (e.g. the student dashboard's "with {trainer name}" line).
final trainerByIdProvider = StreamProvider.family<TrainerModel?, String>((ref, trainerId) {
  return ref.watch(trainerRepositoryProvider).watchById(trainerId);
});

/// Cohorts assigned to an arbitrary trainer by id — unlike [myCohortsProvider],
/// which is scoped to whoever is signed in. Used by the admin's Trainer &
/// Staff Management screen to show (and guard deactivation against) a
/// trainer's active/upcoming cohort count from a list row, not a login
/// session.
final cohortsByTrainerIdProvider = StreamProvider.family<List<CohortModel>, String>((ref, trainerId) {
  return ref.watch(cohortRepositoryProvider).watchByTrainer(trainerId);
});

/// A single cohort by id, for screens that navigate here with just a
/// cohort id from the route (roster, attendance marking, grading).
final cohortByIdProvider = StreamProvider.family<CohortModel?, String>((ref, cohortId) {
  return ref.watch(cohortRepositoryProvider).watchById(cohortId);
});

/// Every cohort institution-wide, for Staff Home's active/upcoming cohort
/// counts (client-side filtered by status — same principle as the roster
/// screen's attendance grouping).
final allCohortsProvider = StreamProvider<List<CohortModel>>((ref) {
  return logAndRethrow(
    AppConstants.cohortsCollection,
    'list cohorts for staff/admin',
    ref.watch(cohortRepositoryProvider).watchAll(),
  );
});

/// Attendance across all of the signed-in trainer's cohorts, for the
/// Notifications feed's attendance reminders.
final myCohortsAttendanceProvider = StreamProvider<List<AttendanceModel>>((ref) {
  final cohorts = ref.watch(myCohortsProvider).valueOrNull;
  if (cohorts == null) return const Stream.empty();
  return ref.watch(attendanceRepositoryProvider).watchByCohorts([for (final c in cohorts) c.id]);
});

/// All attendance records for a cohort, for the roster screen's
/// per-student attendance summary (grouped client-side by studentId).
final cohortAttendanceProvider = StreamProvider.family<List<AttendanceModel>, String>((ref, cohortId) {
  return ref.watch(attendanceRepositoryProvider).watchByCohort(cohortId);
});

/// Attendance records for a given student, used on both trainer grading
/// screens and the student's own progress view.
final studentAttendanceProvider = StreamProvider.family<List<AttendanceModel>, String>((ref, studentId) {
  return logAndRecover(
    AppConstants.attendanceCollection,
    'query studentId=$studentId on attendance',
    ref.watch(attendanceRepositoryProvider).watchByStudent(studentId),
    fallback: const <AttendanceModel>[],
  );
});

/// All evaluations recorded for a cohort, for the Grading & Evaluation
/// screen's pre-fill.
final cohortGradesProvider = StreamProvider.family<List<GradeModel>, String>((ref, cohortId) {
  return ref.watch(gradeRepositoryProvider).watchByCohort(cohortId);
});
