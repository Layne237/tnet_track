import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/models/certificate_model.dart';
import '../data/models/cohort_model.dart';
import '../data/models/student_model.dart';
import '../data/models/training_model.dart';
import '../data/repositories/certificate_repository.dart';
import '../data/repositories/student_repository.dart';
import '../data/repositories/training_repository.dart';
import 'auth_provider.dart';
import 'trainer_provider.dart' show cohortRepositoryProvider;

// Repository providers. Trainings and certificates are primarily read here
// (student browsing / "my certificates"), and imported elsewhere (public
// browse flow, staff/admin management screens) rather than redeclared.
final studentRepositoryProvider = Provider<StudentRepository>((ref) => StudentRepository());
final trainingRepositoryProvider = Provider<TrainingRepository>((ref) => TrainingRepository());
final certificateRepositoryProvider = Provider<CertificateRepository>((ref) => CertificateRepository());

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
