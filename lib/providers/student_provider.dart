import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/constants/app_constants.dart';
import '../core/utils/firestore_error.dart';
import '../data/models/announcement_model.dart';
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
import '../data/models/application_model.dart';
import 'staff_provider.dart' show announcementRepositoryProvider, applicationRepositoryProvider;
import 'trainer_provider.dart' show cohortRepositoryProvider, studentAttendanceProvider;

// Repository providers. Trainings and certificates are primarily read here
// (student browsing / "my certificates"), and imported elsewhere (public
// browse flow, staff/admin management screens) rather than redeclared.
final studentRepositoryProvider = Provider<StudentRepository>((ref) => StudentRepository());
final trainingRepositoryProvider = Provider<TrainingRepository>((ref) => TrainingRepository());
final certificateRepositoryProvider = Provider<CertificateRepository>((ref) => CertificateRepository());
final materialRepositoryProvider = Provider<MaterialRepository>((ref) => MaterialRepository());

/// The [StudentModel] for the currently signed-in user. Resolves by Auth uid
/// first, then falls back to the email-matched pre-signup student record
/// created when staff assigned their application before they had an account.
final currentStudentProvider = StreamProvider<StudentModel?>((ref) {
  // Await the auth provider's first value rather than reading .value, so a
  // provider first read before the auth stream has emitted doesn't complete
  // early with null before the signed-in user arrives.
  return ref.watch(authStateChangesProvider.future).asStream().asyncExpand((user) {
    if (user == null) return Stream.value(null);
    return ref
        .read(studentRepositoryProvider)
        .watchForUser(user.uid, user.email ?? '');
  });
});

/// A single student by id, for the trainer's cohort roster screen (and any
/// other per-student lookup by id elsewhere) — mirrors [trainerByIdProvider].
final studentByIdProvider = StreamProvider.family<StudentModel?, String>((ref, studentId) {
  return ref.watch(studentRepositoryProvider).watchById(studentId);
});

/// All published tracks, for the student's "browse"/"my training" views.
final allTrainingsProvider = StreamProvider<List<TrainingModel>>((ref) {
  return ref.watch(trainingRepositoryProvider).watchPublished();
});

/// Every track regardless of publish status, for staff/admin screens that
/// need the full catalog (e.g. Student Registry's track filter — a student
/// can be enrolled in a track that's since been unpublished/archived).
/// Unlike [allTrainingsProvider], which is published-only for the public
/// browse flow.
final allTrainingsForStaffProvider = StreamProvider<List<TrainingModel>>((ref) {
  return logAndRethrow(
    AppConstants.trainingsCollection,
    'list trainings for staff/admin',
    ref.watch(trainingRepositoryProvider).watchAll(),
  );
});

/// A single track by id, for the public program detail screen (and the
/// student's training history / certificate / materials views).
final trainingByIdProvider = StreamProvider.family<TrainingModel?, String>((ref, trainingId) {
  return logAndRecover(
    AppConstants.trainingsCollection,
    'get trainings/$trainingId',
    ref.watch(trainingRepositoryProvider).watchById(trainingId),
    fallback: null,
  );
});

/// Cohorts scheduled for a given track, for the public application form's
/// cohort-preference step.
final cohortsByTrainingProvider = StreamProvider.family<List<CohortModel>, String>((ref, trainingId) {
  return ref.watch(cohortRepositoryProvider).watchByTraining(trainingId);
});

/// Certificates belonging to the signed-in student (keyed by the resolved
/// student doc id, which may be a pre-signup record's id).
final myCertificatesProvider = StreamProvider<List<CertificateModel>>((ref) {
  final student = ref.watch(currentStudentProvider).valueOrNull;
  if (student == null) return Stream.value(const []);
  return logAndRecover(
    AppConstants.certificatesCollection,
    'query studentId=${student.id} on certificates',
    ref.watch(certificateRepositoryProvider).watchByStudent(student.id),
    fallback: const <CertificateModel>[],
  );
});

/// The signed-in student's current cohort, or null while between programs
/// (see [StudentModel.currentCohortId]).
final currentCohortProvider = StreamProvider<CohortModel?>((ref) {
  final student = ref.watch(currentStudentProvider).valueOrNull;
  final cohortId = student?.currentCohortId;
  if (cohortId == null) return Stream.value(null);
  return logAndRecover(
    AppConstants.cohortsCollection,
    'get cohorts/$cohortId',
    ref.watch(cohortRepositoryProvider).watchById(cohortId),
    fallback: null,
  );
});

/// Materials shared for the track of the signed-in student's current
/// cohort, across all of its modules. Empty while between programs.
final myTrainingMaterialsProvider = StreamProvider<List<MaterialModel>>((ref) {
  final cohort = ref.watch(currentCohortProvider).valueOrNull;
  if (cohort == null) return Stream.value(const []);
  return logAndRecover(
    AppConstants.materialsCollection,
    'query trainingId=${cohort.trainingId} on materials',
    ref.watch(materialRepositoryProvider).watchByTraining(cohort.trainingId),
    fallback: const <MaterialModel>[],
  );
});

/// Materials for an arbitrary track by id, for the trainer's Materials
/// Upload screen (reached with a cohortId -> trainingId, not the signed-in
/// student's own current one).
final materialsByTrainingProvider = StreamProvider.family<List<MaterialModel>, String>((ref, trainingId) {
  return ref.watch(materialRepositoryProvider).watchByTraining(trainingId);
});

/// Announcements relevant to the signed-in student, newest first: broadcasts
/// (no cohort/track target), ones aimed at their current cohort, and ones
/// aimed at that cohort's track. Reuses the shared newest-first stream from
/// [AnnouncementRepository.watchRecent]; the wider limit keeps announcements
/// for other cohorts from crowding relevant ones out before filtering.
final myAnnouncementsProvider = StreamProvider<List<AnnouncementModel>>((ref) {
  final cohort = ref.watch(currentCohortProvider).valueOrNull;
  final recent = logAndRecover(
    AppConstants.announcementsCollection,
    'query orderBy postedAt on announcements',
    ref.watch(announcementRepositoryProvider).watchRecent(limit: 100),
    fallback: const <AnnouncementModel>[],
  );
  return recent.map((all) {
    return all
        .where((a) => announcementTargetsCohort(a, cohortId: cohort?.id, trainingId: cohort?.trainingId))
        .toList();
  });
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

/// The signed-in student's own applications, linked by email (applications
/// carry no uid). Feeds application-status notifications.
final myApplicationsProvider = StreamProvider<List<ApplicationModel>>((ref) {
  final student = ref.watch(currentStudentProvider).valueOrNull;
  if (student == null || student.email.isEmpty) return Stream.value(const []);
  return logAndRecover(
    AppConstants.applicationsCollection,
    'query email on applications',
    ref.watch(applicationRepositoryProvider).watchByEmail(student.email),
    fallback: const <ApplicationModel>[],
  );
});
