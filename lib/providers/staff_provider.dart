import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/models/application_model.dart';
import '../data/models/student_model.dart';
import '../data/repositories/application_repository.dart';
import 'student_provider.dart';

// Repository provider. Applications are primarily managed here (staff
// inbox/review flow) and imported elsewhere (public application form,
// admin analytics) rather than redeclared.
final applicationRepositoryProvider = Provider<ApplicationRepository>((ref) => ApplicationRepository());

/// All applications, for the staff applications inbox.
final applicationsInboxProvider = StreamProvider<List<ApplicationModel>>((ref) {
  return ref.watch(applicationRepositoryProvider).watchAll();
});

/// Applications filtered by status, for the inbox's status tabs/filters.
final applicationsByStatusProvider =
    StreamProvider.family<List<ApplicationModel>, ApplicationStatus>((ref, status) {
  return ref.watch(applicationRepositoryProvider).watchByStatus(status);
});

/// Full student registry, for the staff "student registry" and "assign
/// cohort" screens.
final studentRegistryProvider = StreamProvider<List<StudentModel>>((ref) {
  return ref.watch(studentRepositoryProvider).watchAll();
});
