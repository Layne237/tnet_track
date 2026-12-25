import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/constants/app_constants.dart';
import '../core/utils/firestore_error.dart';
import '../data/models/announcement_model.dart';
import '../data/models/application_model.dart';
import '../data/models/student_model.dart';
import '../data/repositories/announcement_repository.dart';
import '../data/repositories/application_repository.dart';
import 'auth_provider.dart';
import 'student_provider.dart';

// Repository providers. Applications and announcements are primarily
// managed here (staff inbox/review and announcement-composer flows) and
// imported elsewhere (public application form, student dashboard/feed,
// admin analytics) rather than redeclared.
final applicationRepositoryProvider = Provider<ApplicationRepository>((ref) => ApplicationRepository());
final announcementRepositoryProvider = Provider<AnnouncementRepository>((ref) => AnnouncementRepository());

/// Announcements newest-first, for the student dashboard preview, the
/// student announcements feed, and staff's own composer history.
final recentAnnouncementsProvider = StreamProvider<List<AnnouncementModel>>((ref) {
  return ref.watch(announcementRepositoryProvider).watchRecent();
});

/// All applications, for the staff applications inbox.
final applicationsInboxProvider = StreamProvider<List<ApplicationModel>>((ref) {
  return ref.watch(applicationRepositoryProvider).watchAll();
});

/// Applications filtered by status, for the inbox's status tabs/filters.
final applicationsByStatusProvider =
    StreamProvider.family<List<ApplicationModel>, ApplicationStatus>((ref, status) {
  return ref.watch(applicationRepositoryProvider).watchByStatus(status);
});

/// A single application by id, for the Assign to Cohort screen's
/// application entry point.
final applicationByIdProvider = StreamProvider.family<ApplicationModel?, String>((ref, applicationId) {
  return ref.watch(applicationRepositoryProvider).watchById(applicationId);
});

/// Full student registry, for the staff "student registry" and "assign
/// cohort" screens.
final studentRegistryProvider = StreamProvider<List<StudentModel>>((ref) {
  return logAndRethrow(
    AppConstants.studentsCollection,
    'list students for training program summaries',
    ref.watch(studentRepositoryProvider).watchAll(),
  );
});

/// The signed-in staff member's `users/{uid}` profile (fullName, email,
/// phone) — there's no dedicated StaffModel, just this doc (see
/// AuthService.getUserProfile). Used for Staff Home's greeting.
final currentStaffProfileProvider = FutureProvider<Map<String, dynamic>?>((ref) {
  final user = ref.watch(authStateChangesProvider).value;
  if (user == null) return Future.value(null);
  return ref.watch(authServiceProvider).getUserProfile(user.uid);
});
