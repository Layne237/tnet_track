import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/models/attendance_model.dart';
import '../data/models/certificate_model.dart';
import '../data/models/cohort_model.dart';
import '../data/models/material_model.dart';
import '../data/models/student_model.dart';
import '../data/models/training_model.dart';
import '../data/repositories/certificate_repository.dart';
import '../data/repositories/material_repository.dart';
import '../data/repositories/student_repository.dart';
import '../data/repositories/training_repository.dart';
import 'auth_provider.dart';
import 'trainer_provider.dart' show cohortRepositoryProvider, studentAttendanceProvider;

// Repository providers. Trainings and certificates are primarily read here
// (student browsing / "my certificates"), and imported elsewhere (public
// browse flow, staff/admin management screens) rather than redeclared.
final studentRepositoryProvider = Provider<StudentRepository>((ref) => StudentRepository());
final trainingRepositoryProvider = Provider<TrainingRepository>((ref) => TrainingRepository());
final certificateRepositoryProvider = Provider<CertificateRepository>((ref) => CertificateRepository());
final materialRepositoryProvider = Provider<MaterialRepository>((ref) => MaterialRepository());

/// The [StudentModel] for the currently signed-in user, keyed by Firebase
/// Auth uid (student documents are stored with the uid as their doc id).
final currentStudentProvider = StreamProvider<StudentModel?>((ref) {
  final user = ref.watch(authStateChangesProvider).value;
  if (user == null) return Stream.value(null);
  return ref.watch(studentRepositoryProvider).watchById(user.uid);
});

/// All published tracks, for the student's "browse"/"my training" views.
final allTrainingsProvider = StreamProvider<List<TrainingModel>>((ref) {
  return ref.watch(trainingRepositoryProvider).watchPublished();
});

/// A single track by id, for the public program detail screen.
final trainingByIdProvider = StreamProvider.family<TrainingModel?, String>((ref, trainingId) {
  return ref.watch(trainingRepositoryProvider).watchById(trainingId);
});

/// Cohorts scheduled for a given track, for the public application form's
/// cohort-preference step.
final cohortsByTrainingProvider = StreamProvider.family<List<CohortModel>, String>((ref, trainingId) {
  return ref.watch(cohortRepositoryProvider).watchByTraining(trainingId);
});

/// Certificates belonging to the signed-in student.
final myCertificatesProvider = StreamProvider<List<CertificateModel>>((ref) {
  final user = ref.watch(authStateChangesProvider).value;
  if (user == null) return Stream.value(const []);
  return ref.watch(certificateRepositoryProvider).watchByStudent(user.uid);
});

/// The signed-in student's current cohort, or null while between programs
/// (see [StudentModel.currentCohortId]).
final currentCohortProvider = StreamProvider<CohortModel?>((ref) {
  final student = ref.watch(currentStudentProvider).valueOrNull;
  final cohortId = student?.currentCohortId;
  if (cohortId == null) return Stream.value(null);
  return ref.watch(cohortRepositoryProvider).watchById(cohortId);
});

/// Materials shared for the track of the signed-in student's current
/// cohort, across all of its modules. Empty while between programs.
final myTrainingMaterialsProvider = StreamProvider<List<MaterialModel>>((ref) {
  final cohort = ref.watch(currentCohortProvider).valueOrNull;
  if (cohort == null) return Stream.value(const []);
  return ref.watch(materialRepositoryProvider).watchByTraining(cohort.trainingId);
});

/// Curriculum-modules-covered vs. total, for the dashboard's track progress
/// bar. There's no per-student "completed modules" field on [CohortModel]
/// or [StudentModel] — this derives it from attended [AttendanceModel]
/// records (present/late) that reference a module, against the track's
/// full curriculum length.
class TrackProgress {
  const TrackProgress({required this.completedModules, required this.totalModules});

  final int completedModules;
  final int totalModules;

  double get ratio => totalModules == 0 ? 0 : completedModules / totalModules;
}

final myTrackProgressProvider = Provider<TrackProgress?>((ref) {
  final student = ref.watch(currentStudentProvider).valueOrNull;
  final cohort = ref.watch(currentCohortProvider).valueOrNull;
  if (student == null || cohort == null) return null;

  final training = ref.watch(trainingByIdProvider(cohort.trainingId)).valueOrNull;
  if (training == null) return null;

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

  return TrackProgress(
    completedModules: attendedModuleIds.length,
    totalModules: training.curriculum.length,
  );
});
