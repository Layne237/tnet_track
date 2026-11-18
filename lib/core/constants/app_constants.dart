/// App-wide constants that aren't design-system values (those live in
/// core/theme/). Firebase collection names live here so repositories and
/// providers reference a single source of truth.
class AppConstants {
  AppConstants._();

  static const String appName = 'TNET TRACK';
  static const String organizationName = 'THE NET';
  static const String organizationCity = 'Douala, Cameroon';

  /// THE NET's logo mark (white artwork, transparent background) — use via
  /// the [AppLogo] shared widget rather than `Image.asset` directly.
  static const String logoAssetPath = 'assets/images/tnet_track_logo.png';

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
  static const String materialsCollection = 'materials';
  static const String gradesCollection = 'grades';

  /// `counters/{year}` — `{certificateSeq: int}`, the last certificate
  /// number issued that year (see CertificateRepository.issueOrUnlock).
  static const String countersCollection = 'counters';

  // Storage paths.
  static const String profilePhotosPath = 'profile_photos';
  static const String materialsPath = 'materials';
  static const String certificatesPath = 'certificates';

  // SharedPreferences keys.
  /// Whether the onboarding carousel has already been shown on this device.
  static const String onboardingSeenPrefKey = 'onboarding_seen';

  /// Per-user notification read state (suffixed with the uid): the ids read
  /// individually, and the "mark all as read" time.
  static const String notificationReadIdsPrefKey = 'notifications_read_ids';
  static const String notificationLastSeenPrefKey = 'notifications_last_seen';

  /// UI language chosen in Settings ('en' / 'fr'); absent = follow device.
  static const String localePrefKey = 'app_locale';

  /// Shown in Settings → About. Keep in step with `version:` in pubspec.yaml
  /// (package_info_plus isn't a dependency).
  static const String appVersion = '1.0.0';

  // Misc.
  static const Duration defaultAnimationDuration = Duration(milliseconds: 250);
  static const int paginationPageSize = 20;
}
