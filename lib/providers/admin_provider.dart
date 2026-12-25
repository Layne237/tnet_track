import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/config/backend_config.dart';
import '../core/constants/app_constants.dart';
import '../core/utils/firestore_error.dart';
import '../data/models/grade_model.dart';
import '../data/models/student_model.dart';
import '../data/models/trainer_model.dart';
import '../data/models/user_account_model.dart';
import '../data/repositories/user_account_repository.dart';
import '../features/admin/account_provisioning_service.dart';
import '../features/admin/alumni_wall.dart';
import '../features/admin/analytics_calculator.dart';
import '../features/admin/program_summary.dart';
import '../shared/models/user_role.dart';
import 'auth_provider.dart';
import 'staff_provider.dart';
import 'student_provider.dart';
import 'trainer_provider.dart';

/// All trainers, for admin's trainer/staff management screen.
final allTrainersProvider = StreamProvider<List<TrainerModel>>((ref) {
  return logAndRethrow(
    AppConstants.trainersCollection,
    'list trainers for training program summaries',
    ref.watch(trainerRepositoryProvider).watchAll(),
  );
});

final userAccountRepositoryProvider = Provider<UserAccountRepository>((ref) => UserAccountRepository());

/// The signed-in user's own `users/{uid}` doc, live — for Settings (account
/// info, notification preferences) and the Notifications feed's category
/// filter. Every role has this doc; it's the one shared account record.
final currentUserAccountProvider = StreamProvider<UserAccountModel?>((ref) {
  final user = ref.watch(authStateChangesProvider).value;
  if (user == null) return Stream.value(null);
  return ref.watch(userAccountRepositoryProvider).watchById(user.uid);
});

/// The one seam for creating a trainer/staff account without disturbing
/// the signed-in admin's own session — see this class's own doc comment
/// in account_provisioning_service.dart for why that seam has to exist.
final accountProvisioningServiceProvider = Provider<AccountProvisioningService>(
  (ref) => kUseFirebase ? FirebaseAccountProvisioningService() : MockAccountProvisioningService(),
);

/// Trainer and staff accounts, for the admin's Trainer & Staff Management
/// screen (Screen 27).
final trainerStaffAccountsProvider = StreamProvider<List<UserAccountModel>>((ref) {
  return ref.watch(userAccountRepositoryProvider).watchByRoles(const [UserRole.trainer, UserRole.staff]);
});

// allCohortsProvider (used by admin's training-programs management and
// analytics screens too) lives in trainer_provider.dart, declared once
// alongside cohortRepositoryProvider which it wraps — don't redeclare it
// here; it was duplicated by mistake once already (fixed 2026-10-05, see
// staff_home_screen.dart's import of the trainer_provider.dart version).

/// Every evaluation institution-wide, for admin analytics — declared here
/// (not trainer_provider.dart) since no trainer-side screen needs the full
/// unfiltered collection, only this one and Screen 29's filtered views.
final allGradesProvider = StreamProvider<List<GradeModel>>((ref) {
  return logAndRethrow(
    AppConstants.gradesCollection,
    'list grades for training program summaries',
    ref.watch(gradeRepositoryProvider).watchAll(),
  );
});

/// Combines two [AsyncValue]s into one, propagating loading/error instead
/// of defaulting either side to an empty list — so a computed stat is
/// loading/erroring exactly when one of its real data sources is, keeping
/// each KPI/chart's state independent of its siblings (same principle as
/// Cohort Roster's/Staff Home's independent tiles).
AsyncValue<C> _combine2<A, B, C>(
  AsyncValue<A> a,
  AsyncValue<B> b,
  C Function(A, B) combiner,
) {
  if (a.hasError) {
    return AsyncValue.error(a.error!, a.stackTrace ?? StackTrace.current);
  }
  if (b.hasError) {
    return AsyncValue.error(b.error!, b.stackTrace ?? StackTrace.current);
  }
  if (a is AsyncData<A> && b is AsyncData<B>) {
    return AsyncValue.data(combiner(a.value, b.value));
  }
  return const AsyncValue.loading();
}

AsyncValue<D> _combine3<A, B, C, D>(
  AsyncValue<A> a,
  AsyncValue<B> b,
  AsyncValue<C> c,
  D Function(A, B, C) combiner,
) {
  if (a.hasError) {
    return AsyncValue.error(a.error!, a.stackTrace ?? StackTrace.current);
  }
  if (b.hasError) {
    return AsyncValue.error(b.error!, b.stackTrace ?? StackTrace.current);
  }
  if (c.hasError) {
    return AsyncValue.error(c.error!, c.stackTrace ?? StackTrace.current);
  }
  if (a is AsyncData<A> && b is AsyncData<B> && c is AsyncData<C>) {
    return AsyncValue.data(combiner(a.value, b.value, c.value));
  }
  return const AsyncValue.loading();
}

AsyncValue<E> _combine5<A, B, C, D, F, E>(
  AsyncValue<A> a,
  AsyncValue<B> b,
  AsyncValue<C> c,
  AsyncValue<D> d,
  AsyncValue<F> f,
  E Function(A, B, C, D, F) combiner,
) {
  for (final source in [a, b, c, d, f]) {
    if (source.hasError) {
      return AsyncValue.error(
        source.error!,
        source.stackTrace ?? StackTrace.current,
      );
    }
  }
  if (a is AsyncData<A> &&
      b is AsyncData<B> &&
      c is AsyncData<C> &&
      d is AsyncData<D> &&
      f is AsyncData<F>) {
    return AsyncValue.data(combiner(a.value, b.value, c.value, d.value, f.value));
  }
  return const AsyncValue.loading();
}

/// Total students all-time, for Analytics Home's first KPI card.
final totalStudentsAllTimeProvider = Provider<AsyncValue<int>>((ref) {
  return ref.watch(studentRegistryProvider).whenData(totalStudentsAllTime);
});

/// Active cohorts institution-wide, for Analytics Home's second KPI card.
final activeCohortsCountProvider = Provider<AsyncValue<int>>((ref) {
  return ref.watch(allCohortsProvider).whenData(activeCohortsCount);
});

/// Overall completion rate (see [overallCompletionTally]'s doc comment for
/// exactly how it's computed), for Analytics Home's third KPI card.
final overallCompletionTallyProvider = Provider<AsyncValue<CompletionTally>>((
  ref,
) {
  final cohorts = ref.watch(allCohortsProvider);
  final grades = ref.watch(allGradesProvider);
  final students = ref.watch(studentRegistryProvider);
  return _combine3(
    cohorts,
    grades,
    students,
    (c, g, s) => overallCompletionTally(cohorts: c, grades: g, students: s),
  );
});

/// Completion rate by calendar year, for Analytics Home's success-rate
/// chart (and reusable as-is by Screen 29's year filter).
final completionTallyByYearProvider =
    Provider<AsyncValue<Map<int, CompletionTally>>>((ref) {
      final cohorts = ref.watch(allCohortsProvider);
      final grades = ref.watch(allGradesProvider);
      final students = ref.watch(studentRegistryProvider);
      return _combine3(
        cohorts,
        grades,
        students,
        (c, g, s) => completionTallyByYear(cohorts: c, grades: g, students: s),
      );
    });

/// All-time enrollment share per training, for Analytics Home's
/// popular-themes donut (and reusable as-is by Screen 29's theme filter).
final popularThemesProvider = Provider<AsyncValue<List<ThemeEnrollment>>>((
  ref,
) {
  final students = ref.watch(studentRegistryProvider);
  final trainings = ref.watch(allTrainingsForStaffProvider);
  return _combine2(
    students,
    trainings,
    (s, t) => popularThemes(students: s, trainings: t),
  );
});

/// One row per training program, with its institution-wide enrollment,
/// completion, and lead trainer — for the admin's Program Management screen
/// (Screen 28). Combines trainings, cohorts, trainers, grades, and the
/// student registry; loading/error propagates if any one of them is.
final programSummariesProvider = Provider<AsyncValue<List<ProgramSummary>>>((
  ref,
) {
  final trainings = ref.watch(allTrainingsForStaffProvider);
  final cohorts = ref.watch(allCohortsProvider);
  final trainers = ref.watch(allTrainersProvider);
  final grades = ref.watch(allGradesProvider);
  final students = ref.watch(studentRegistryProvider);
  return _combine5(
    trainings,
    cohorts,
    trainers,
    grades,
    students,
    (tr, co, tn, gr, st) => buildProgramSummaries(
      trainings: tr,
      cohorts: co,
      trainers: tn,
      grades: gr,
      students: st,
    ),
  );
});

/// Institution-wide enrollment summary, computed client-side from the
/// student registry. Backs the analytics-home KPI tiles (completion rate,
/// dropout vs. completion) until a dedicated aggregation is needed.
class EnrollmentSummary {
  const EnrollmentSummary({
    required this.total,
    required this.active,
    required this.completed,
    required this.droppedOut,
    required this.alumni,
  });

  final int total;
  final int active;
  final int completed;
  final int droppedOut;
  final int alumni;

  double get completionRate => total == 0 ? 0 : (completed + alumni) / total;
  double get dropoutRate => total == 0 ? 0 : droppedOut / total;
}

final enrollmentSummaryProvider = Provider<EnrollmentSummary>((ref) {
  final students =
      ref.watch(studentRegistryProvider).value ?? const <StudentModel>[];

  var active = 0, completed = 0, droppedOut = 0, alumni = 0;
  for (final student in students) {
    switch (student.status) {
      case EnrollmentStatus.active:
        active++;
      case EnrollmentStatus.completed:
        completed++;
      case EnrollmentStatus.droppedOut:
        droppedOut++;
      case EnrollmentStatus.alumni:
        alumni++;
    }
  }

  return EnrollmentSummary(
    total: students.length,
    active: active,
    completed: completed,
    droppedOut: droppedOut,
    alumni: alumni,
  );
});

// ---------------------------------------------------------------------------
// Detailed Analytics (Screen 29). Each section gets its own provider so a
// failure in one (e.g. trainings for the chart labels) never blanks another.
// All of them call the same pure calculator functions as Screen 26, with an
// [AnalyticsFilter]; AnalyticsFilter.none reproduces Screen 26 exactly.
// ---------------------------------------------------------------------------

/// KPI row: tally + number of completed cohorts included.
final filteredAnalyticsKpisProvider =
    Provider.family<AsyncValue<AnalyticsKpis>, AnalyticsFilter>((ref, filter) {
      return _combine3(
        ref.watch(allCohortsProvider),
        ref.watch(allGradesProvider),
        ref.watch(studentRegistryProvider),
        (c, g, s) =>
            analyticsKpis(cohorts: c, grades: g, students: s, filter: filter),
      );
    });

/// Chart data by year, narrowed by the filter.
final filteredTallyByYearProvider =
    Provider.family<AsyncValue<Map<int, CompletionTally>>, AnalyticsFilter>((
      ref,
      filter,
    ) {
      return _combine3(
        ref.watch(allCohortsProvider),
        ref.watch(allGradesProvider),
        ref.watch(studentRegistryProvider),
        (c, g, s) => completionTallyByYear(
          cohorts: c,
          grades: g,
          students: s,
          filter: filter,
        ),
      );
    });

/// Chart data by training id, narrowed by the filter.
final filteredTallyByTrainingProvider =
    Provider.family<AsyncValue<Map<String, CompletionTally>>, AnalyticsFilter>(
      (ref, filter) {
        return _combine3(
          ref.watch(allCohortsProvider),
          ref.watch(allGradesProvider),
          ref.watch(studentRegistryProvider),
          (c, g, s) => completionTallyByTraining(
            cohorts: c,
            grades: g,
            students: s,
            filter: filter,
          ),
        );
      },
    );

/// Breakdown table / CSV rows, narrowed by the filter.
final cohortBreakdownProvider =
    Provider.family<AsyncValue<List<CohortBreakdownRow>>, AnalyticsFilter>((
      ref,
      filter,
    ) {
      return _combine5(
        ref.watch(allCohortsProvider),
        ref.watch(allGradesProvider),
        ref.watch(studentRegistryProvider),
        ref.watch(allTrainingsForStaffProvider),
        ref.watch(allTrainersProvider),
        (c, g, s, tr, tn) => cohortBreakdown(
          cohorts: c,
          grades: g,
          students: s,
          trainings: tr,
          trainers: tn,
          filter: filter,
        ),
      );
    });

// ---------------------------------------------------------------------------
// Alumni Wall (Screen 30)
// ---------------------------------------------------------------------------

/// Every alumnus with their wall state and most recent track, for the admin
/// moderation grid.
final alumniWallEntriesProvider = Provider<AsyncValue<List<AlumniWallEntry>>>((ref) {
  return _combine2(
    ref.watch(studentRegistryProvider),
    ref.watch(allCohortsProvider),
    (s, c) => buildAlumniWallEntries(students: s, cohorts: c),
  );
});

/// The public-wall visibility rule as a single provider
/// (`showOnAlumniWall && !wallHiddenByAdmin`, alumni only). No public wall
/// screen exists yet in the 32-screen design; a future one must read this.
final visibleAlumniProvider = StreamProvider<List<StudentModel>>((ref) {
  return ref.watch(studentRepositoryProvider).watchAlumniWall().map(visibleAlumni);
});

final alumniWallModerationProvider = Provider<AlumniWallModeration>((ref) {
  return AlumniWallModeration(ref.watch(studentRepositoryProvider));
});
