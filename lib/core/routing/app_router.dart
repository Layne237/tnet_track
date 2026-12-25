import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/admin/screens/alumni_wall_admin_screen.dart';
import '../../features/admin/screens/analytics_home_screen.dart';
import '../../features/admin/screens/detailed_analytics_screen.dart';
import '../../features/admin/screens/trainer_staff_management_screen.dart';
import '../../features/admin/screens/training_programs_management_screen.dart';
import '../../features/auth/screens/login_screen.dart';
import '../../features/auth/screens/onboarding_screen.dart';
import '../../features/auth/screens/role_redirect_screen.dart';
import '../../features/auth/screens/signup_screen.dart';
import '../../features/auth/screens/splash_screen.dart';
import '../../features/public/screens/application_confirmation_screen.dart';
import '../../features/public/screens/application_form_screen.dart';
import '../../features/public/screens/browse_trainings_screen.dart';
import '../../features/public/screens/program_detail_screen.dart';
import '../../features/shared_screens/screens/notifications_screen.dart';
import '../../features/shared_screens/screens/settings_screen.dart';
import '../../features/staff/screens/announcement_composer_screen.dart';
import '../../features/staff/screens/applications_inbox_screen.dart';
import '../../features/staff/screens/assign_cohort_screen.dart';
import '../../features/staff/screens/staff_home_screen.dart';
import '../../features/staff/screens/student_registry_screen.dart';
import '../../features/student/screens/announcements_screen.dart';
import '../../features/student/screens/materials_screen.dart';
import '../../features/student/screens/my_certificate_screen.dart';
import '../../features/student/screens/my_progress_screen.dart';
import '../../features/student/screens/student_home_screen.dart';
import '../../features/student/screens/student_profile_screen.dart';
import '../../features/trainer/screens/attendance_marking_screen.dart';
import '../../features/trainer/screens/cohort_roster_screen.dart';
import '../../features/trainer/screens/grading_evaluation_screen.dart';
import '../../features/trainer/screens/materials_upload_screen.dart';
import '../../features/trainer/screens/trainer_home_screen.dart';
import '../../providers/auth_provider.dart';
import '../../shared/models/user_role.dart';

/// Named routes for all 32 screens, grouped by flow. Paths embed params
/// directly (e.g. [programDetail]); use the `*Path` helpers to build a
/// concrete location for `context.go`/`context.push`.
class AppRoutes {
  AppRoutes._();

  // Auth
  static const splash = 'splash';
  static const onboarding = 'onboarding';
  static const login = 'login';
  static const signup = 'signup';
  static const roleRedirect = 'roleRedirect';

  // Public
  static const browseTrainings = 'browseTrainings';
  static const programDetail = 'programDetail';
  static const applicationForm = 'applicationForm';
  static const applicationConfirmation = 'applicationConfirmation';

  // Student
  static const studentHome = 'studentHome';
  static const myProgress = 'myProgress';
  static const studentMaterials = 'studentMaterials';
  static const studentAnnouncements = 'studentAnnouncements';
  static const myCertificate = 'myCertificate';
  static const studentProfile = 'studentProfile';

  // Trainer
  static const trainerHome = 'trainerHome';
  static const cohortRoster = 'cohortRoster';
  static const attendanceMarking = 'attendanceMarking';
  static const materialsUpload = 'materialsUpload';
  static const gradingEvaluation = 'gradingEvaluation';

  // Staff
  static const staffHome = 'staffHome';
  static const applicationsInbox = 'applicationsInbox';
  static const studentRegistry = 'studentRegistry';
  static const assignCohort = 'assignCohort';
  static const assignCohortFromApplication = 'assignCohortFromApplication';
  static const announcementComposer = 'announcementComposer';

  // Admin
  static const analyticsHome = 'analyticsHome';
  static const trainerStaffManagement = 'trainerStaffManagement';
  static const trainingProgramsManagement = 'trainingProgramsManagement';
  static const detailedAnalytics = 'detailedAnalytics';
  static const alumniWallAdmin = 'alumniWallAdmin';

  // Shared / cross-cutting
  static const notifications = 'notifications';
  static const settings = 'settings';

  // Fixed paths that are also navigated to from data (e.g. a notification's
  // `route`), declared once and used by the GoRoutes below.
  static const studentHomePath = '/student/home';
  static const studentAnnouncementsPath = '/student/announcements';
  static const myCertificatePath = '/student/certificate';
  static const applicationsInboxPath = '/staff/applications';
  static const trainerStaffManagementPath = '/admin/trainers-staff';
  static const notificationsPath = '/notifications';

  static String programDetailPath(String trainingId) => '/programs/$trainingId';
  static String applicationFormPath(String trainingId) => '/programs/$trainingId/apply';
  static String applicationConfirmationPath(String referenceCode) => '/apply/confirmation/$referenceCode';
  static String cohortRosterPath(String cohortId) => '/trainer/cohorts/$cohortId/roster';
  static String attendanceMarkingPath(String cohortId) => '/trainer/cohorts/$cohortId/attendance';
  static String materialsUploadPath(String cohortId) => '/trainer/cohorts/$cohortId/materials';
  static String gradingEvaluationPath(String cohortId) => '/trainer/cohorts/$cohortId/grading';
  static String assignCohortPath(String studentId) => '/staff/students/$studentId/assign-cohort';
  static String assignCohortFromApplicationPath(String applicationId) =>
      '/staff/applications/$applicationId/assign-cohort';

  /// Home route name for a given role, used by the redirect logic below.
  static String homeRouteFor(UserRole role) {
    switch (role) {
      case UserRole.student:
      case UserRole.alumni:
        return studentHome;
      case UserRole.trainer:
        return trainerHome;
      case UserRole.staff:
        return staffHome;
      case UserRole.superAdmin:
        return analyticsHome;
      case UserRole.prospectiveStudent:
        return browseTrainings;
    }
  }

  /// Top-level path prefix for a role's protected flow, used to detect
  /// cross-role access to another flow's routes.
  static String homePathPrefixFor(UserRole role) {
    switch (role) {
      case UserRole.student:
      case UserRole.alumni:
        return '/student';
      case UserRole.trainer:
        return '/trainer';
      case UserRole.staff:
        return '/staff';
      case UserRole.superAdmin:
        return '/admin';
      case UserRole.prospectiveStudent:
        return '/';
    }
  }
}

/// Route path prefixes that require an authenticated session.
const _protectedPrefixes = ['/student', '/trainer', '/staff', '/admin'];

/// Routes reachable only while signed out or while role resolution is
/// pending (login/signup/onboarding/role-redirect).
const _authOnlyPaths = ['/login', '/signup', '/onboarding', '/role-redirect'];

final routerProvider = Provider<GoRouter>((ref) {
  final authService = ref.watch(authServiceProvider);

  // Declared before the GoRouter it holds so `redirect` can reference the
  // router itself via this closure. `GoRouter.of(context)` is NOT reliable
  // here — the `context` a redirect callback receives isn't guaranteed to
  // already sit under this router's own InheritedWidget (e.g. the very
  // first redirect, before any route has built), so it can throw "No
  // GoRouter found in context".
  late final GoRouter router;

  router = GoRouter(
    initialLocation: '/splash',
    refreshListenable: GoRouterRefreshStream(authService.authStateChanges),
    redirect: (context, state) async {
      final path = state.matchedLocation;
      if (path == '/splash') return null;

      final user = authService.currentUser;
      final isLoggedIn = user != null;
      final isProtected = _protectedPrefixes.any(path.startsWith);
      final isAuthOnly = _authOnlyPaths.contains(path);

      if (!isLoggedIn) {
        if (isProtected) return '/login';
        // /role-redirect only makes sense with a session — its whole job is
        // to send a signed-in user to their role home. Force-signing-out a
        // deactivated account (below) can strand a now-signed-out user here,
        // so send them to /login rather than leaving them on the spinner.
        if (path == '/role-redirect') return '/login';
        return null;
      }

      // Signed in: resolve role once to drive post-login and cross-role
      // redirects.
      UserRole? role;
      try {
        role = await authService.getUserRole(user.uid);
      } catch (error) {
        // Unreadable users/{uid} (offline with no cache, or denied by the
        // security rules): don't crash the redirect — treat it as no role.
        debugPrint('Could not read the role for ${user.uid}: $error');
      }

      // A session with no users/{uid} doc (or one without a role) — e.g. an
      // Auth user created by hand in the Firebase console, or a session
      // restored after the doc was deleted. Sign-up writes the doc before it
      // navigates to /role-redirect, so a null role there (or on a role
      // route) can't be "still provisioning": sign out and explain.
      if (role == null && (isProtected || path == '/role-redirect')) {
        await authService.signOut();
        ref.read(authErrorMessageProvider.notifier).state =
            'This account has not been set up yet. Contact the administrator.';
        return '/login';
      }

      // Link a pre-signup student record (created when staff assigned their
      // approved application) to this Auth session if it hasn't been linked
      // yet. Best-effort: never block routing on an optional link failure.
      if (role == UserRole.student || role == UserRole.alumni) {
        try {
          await authService.ensureStudentLink(user);
        } catch (error) {
          debugPrint('Could not link the student record for ${user.uid}: $error');
        }
      }

      // An admin can deactivate an account (Trainer & Staff Management,
      // Screen 27) while that person is still signed in elsewhere —
      // AuthService.signIn only catches a *new* sign-in attempt, so an
      // already-live session needs this check on every redirect instead.
      if (role != null && !(await authService.isAccountActive(user.uid))) {
        await authService.signOut();
        ref.read(authErrorMessageProvider.notifier).state =
            'This account has been deactivated. Contact the administrator.';
        return '/login';
      }

      if (isAuthOnly) {
        if (role == null) return null; // still provisioning; stay put
        return router.namedLocation(AppRoutes.homeRouteFor(role));
      }

      if (isProtected && role != null) {
        final currentPrefix = '/${path.split('/')[1]}';
        final homePrefix = AppRoutes.homePathPrefixFor(role);
        // Block cross-role access (e.g. a student hitting /trainer/home);
        // same-flow sub-routes (e.g. /student/progress) are left alone.
        if (currentPrefix != homePrefix) {
          return router.namedLocation(AppRoutes.homeRouteFor(role));
        }
      }

      return null;
    },
    routes: [
      GoRoute(
        path: '/splash',
        name: AppRoutes.splash,
        builder: (context, state) => const SplashScreen(),
      ),
      GoRoute(
        path: '/onboarding',
        name: AppRoutes.onboarding,
        builder: (context, state) => const OnboardingScreen(),
      ),
      GoRoute(
        path: '/login',
        name: AppRoutes.login,
        builder: (context, state) => const LoginScreen(),
      ),
      GoRoute(
        path: '/signup',
        name: AppRoutes.signup,
        builder: (context, state) => const SignupScreen(),
      ),
      GoRoute(
        path: '/role-redirect',
        name: AppRoutes.roleRedirect,
        builder: (context, state) => const RoleRedirectScreen(),
      ),

      // Public
      GoRoute(
        path: '/',
        name: AppRoutes.browseTrainings,
        builder: (context, state) => const BrowseTrainingsScreen(),
      ),
      GoRoute(
        path: '/programs/:trainingId',
        name: AppRoutes.programDetail,
        builder: (context, state) => ProgramDetailScreen(
          trainingId: state.pathParameters['trainingId']!,
        ),
      ),
      GoRoute(
        path: '/programs/:trainingId/apply',
        name: AppRoutes.applicationForm,
        builder: (context, state) => ApplicationFormScreen(
          trainingId: state.pathParameters['trainingId']!,
        ),
      ),
      GoRoute(
        path: '/apply/confirmation/:referenceCode',
        name: AppRoutes.applicationConfirmation,
        builder: (context, state) => ApplicationConfirmationScreen(
          referenceCode: state.pathParameters['referenceCode']!,
        ),
      ),

      // Student
      GoRoute(
        path: AppRoutes.studentHomePath,
        name: AppRoutes.studentHome,
        builder: (context, state) => const StudentHomeScreen(),
      ),
      GoRoute(
        path: '/student/progress',
        name: AppRoutes.myProgress,
        builder: (context, state) => const MyProgressScreen(),
      ),
      GoRoute(
        path: '/student/materials',
        name: AppRoutes.studentMaterials,
        builder: (context, state) => const MaterialsScreen(),
      ),
      GoRoute(
        path: AppRoutes.studentAnnouncementsPath,
        name: AppRoutes.studentAnnouncements,
        builder: (context, state) => const AnnouncementsScreen(),
      ),
      GoRoute(
        path: AppRoutes.myCertificatePath,
        name: AppRoutes.myCertificate,
        builder: (context, state) => const MyCertificateScreen(),
      ),
      GoRoute(
        path: '/student/profile',
        name: AppRoutes.studentProfile,
        builder: (context, state) => const StudentProfileScreen(),
      ),

      // Trainer
      GoRoute(
        path: '/trainer/home',
        name: AppRoutes.trainerHome,
        builder: (context, state) => const TrainerHomeScreen(),
      ),
      GoRoute(
        path: '/trainer/cohorts/:cohortId/roster',
        name: AppRoutes.cohortRoster,
        builder: (context, state) => CohortRosterScreen(
          cohortId: state.pathParameters['cohortId']!,
        ),
      ),
      GoRoute(
        path: '/trainer/cohorts/:cohortId/attendance',
        name: AppRoutes.attendanceMarking,
        builder: (context, state) => AttendanceMarkingScreen(
          cohortId: state.pathParameters['cohortId']!,
        ),
      ),
      GoRoute(
        path: '/trainer/cohorts/:cohortId/materials',
        name: AppRoutes.materialsUpload,
        builder: (context, state) => MaterialsUploadScreen(
          cohortId: state.pathParameters['cohortId']!,
        ),
      ),
      GoRoute(
        path: '/trainer/cohorts/:cohortId/grading',
        name: AppRoutes.gradingEvaluation,
        builder: (context, state) => GradingEvaluationScreen(
          cohortId: state.pathParameters['cohortId']!,
        ),
      ),

      // Staff
      GoRoute(
        path: '/staff/home',
        name: AppRoutes.staffHome,
        builder: (context, state) => const StaffHomeScreen(),
      ),
      GoRoute(
        path: AppRoutes.applicationsInboxPath,
        name: AppRoutes.applicationsInbox,
        builder: (context, state) => const ApplicationsInboxScreen(),
      ),
      GoRoute(
        path: '/staff/students',
        name: AppRoutes.studentRegistry,
        builder: (context, state) => const StudentRegistryScreen(),
      ),
      GoRoute(
        path: '/staff/students/:studentId/assign-cohort',
        name: AppRoutes.assignCohort,
        builder: (context, state) => AssignCohortScreen(
          studentId: state.pathParameters['studentId']!,
        ),
      ),
      GoRoute(
        path: '/staff/applications/:applicationId/assign-cohort',
        name: AppRoutes.assignCohortFromApplication,
        builder: (context, state) => AssignCohortScreen(
          applicationId: state.pathParameters['applicationId']!,
        ),
      ),
      GoRoute(
        path: '/staff/announcements/new',
        name: AppRoutes.announcementComposer,
        builder: (context, state) => const AnnouncementComposerScreen(),
      ),

      // Admin
      GoRoute(
        path: '/admin/home',
        name: AppRoutes.analyticsHome,
        builder: (context, state) => const AnalyticsHomeScreen(),
      ),
      GoRoute(
        path: AppRoutes.trainerStaffManagementPath,
        name: AppRoutes.trainerStaffManagement,
        builder: (context, state) => const TrainerStaffManagementScreen(),
      ),
      GoRoute(
        path: '/admin/programs',
        name: AppRoutes.trainingProgramsManagement,
        builder: (context, state) => const TrainingProgramsManagementScreen(),
      ),
      GoRoute(
        path: '/admin/analytics',
        name: AppRoutes.detailedAnalytics,
        builder: (context, state) => const DetailedAnalyticsScreen(),
      ),
      GoRoute(
        path: '/admin/alumni-wall',
        name: AppRoutes.alumniWallAdmin,
        builder: (context, state) => const AlumniWallAdminScreen(),
      ),

      // Shared / cross-cutting
      GoRoute(
        path: AppRoutes.notificationsPath,
        name: AppRoutes.notifications,
        builder: (context, state) => const NotificationsScreen(),
      ),
      GoRoute(
        path: '/settings',
        name: AppRoutes.settings,
        builder: (context, state) => const SettingsScreen(),
      ),
    ],
  );

  return router;
});

/// Bridges a [Stream] (Firebase auth state) into a [Listenable] so
/// [GoRouter]'s `refreshListenable` re-evaluates `redirect` whenever auth
/// state changes.
class GoRouterRefreshStream extends ChangeNotifier {
  GoRouterRefreshStream(Stream<User?> stream) {
    notifyListeners();
    _subscription = stream.asBroadcastStream().listen((_) => notifyListeners());
  }

  late final StreamSubscription<User?> _subscription;

  @override
  void dispose() {
    _subscription.cancel();
    super.dispose();
  }
}
