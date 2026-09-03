/// App-wide constants that aren't design-system values (those live in
/// core/theme/). Firebase collection names live here so repositories and
/// providers reference a single source of truth.
class AppConstants {
  AppConstants._();

  static const String appName = 'TNET TRACK';
  static const String organizationName = 'THE NET';
  static const String organizationCity = 'Douala, Cameroon';

  // Firestore collection names.
  static const String usersCollection = 'users';
  static const String studentsCollection = 'students';
  static const String trainersCollection = 'trainers';
  static const String cohortsCollection = 'cohorts';
  static const String trainingsCollection = 'trainings';
  static const String attendanceCollection = 'attendance';
  static const String certificatesCollection = 'certificates';
  static const String applicationsCollection = 'applications';
  static const String announcementsCollection = 'announcements';

  // Storage paths.
  static const String profilePhotosPath = 'profile_photos';
  static const String materialsPath = 'materials';
  static const String certificatesPath = 'certificates';

  // Misc.
  static const Duration defaultAnimationDuration = Duration(milliseconds: 250);
  static const int paginationPageSize = 20;
}
