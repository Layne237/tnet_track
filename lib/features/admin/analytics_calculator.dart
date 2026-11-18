import '../../data/models/cohort_model.dart';
import '../../data/models/grade_model.dart';
import '../../data/models/student_model.dart';
import '../../data/models/trainer_model.dart';
import '../../data/models/training_model.dart';

/// A passed/evaluated tally. [rate] is `null` when nothing has been
/// evaluated yet (a zero denominator) — render that as "—", never as 0%
/// or NaN.
class CompletionTally {
  const CompletionTally({required this.passed, required this.evaluated});

  static const zero = CompletionTally(passed: 0, evaluated: 0);

  final int passed;
  final int evaluated;

  double? get rate => evaluated == 0 ? null : passed / evaluated;

  CompletionTally operator +(CompletionTally other) {
    return CompletionTally(
      passed: passed + other.passed,
      evaluated: evaluated + other.evaluated,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is CompletionTally &&
      other.passed == passed &&
      other.evaluated == evaluated;

  @override
  int get hashCode => Object.hash(passed, evaluated);

  @override
  String toString() =>
      'CompletionTally(passed: $passed, evaluated: $evaluated)';
}

/// Year / theme / trainer narrowing for the Detailed Analytics screen
/// (Screen 29). A null field means "All". Criteria combine with AND, and
/// only completed cohorts are ever included — the same completion-rate
/// definition as Screen 26 (passed ÷ evaluated, completed cohorts only).
class AnalyticsFilter {
  const AnalyticsFilter({this.year, this.trainingId, this.trainerId});

  /// No narrowing: identical to Screen 26's unfiltered figures.
  static const none = AnalyticsFilter();

  /// Matches the year of [CohortModel.endDate].
  final int? year;
  final String? trainingId;

  /// Matches when the id is in [CohortModel.trainerIds], so a cohort with
  /// several trainers counts for each of them.
  final String? trainerId;

  bool get isNone => year == null && trainingId == null && trainerId == null;

  /// Whether [cohort] is completed and satisfies every set criterion.
  bool includes(CohortModel cohort) {
    return cohort.status == CohortStatus.completed &&
        (year == null || cohort.endDate.year == year) &&
        (trainingId == null || cohort.trainingId == trainingId) &&
        (trainerId == null || cohort.trainerIds.contains(trainerId));
  }

  @override
  bool operator ==(Object other) =>
      other is AnalyticsFilter &&
      other.year == year &&
      other.trainingId == trainingId &&
      other.trainerId == trainerId;

  @override
  int get hashCode => Object.hash(year, trainingId, trainerId);

  @override
  String toString() =>
      'AnalyticsFilter(year: $year, trainingId: $trainingId, trainerId: $trainerId)';
}

/// One training's share of all-time enrollment, for the popular-themes
/// donut.
class ThemeEnrollment {
  const ThemeEnrollment({required this.label, required this.studentCount});

  final String label;
  final int studentCount;

  @override
  bool operator ==(Object other) =>
      other is ThemeEnrollment &&
      other.label == label &&
      other.studentCount == studentCount;

  @override
  int get hashCode => Object.hash(label, studentCount);

  @override
  String toString() =>
      'ThemeEnrollment(label: $label, studentCount: $studentCount)';
}

int totalStudentsAllTime(List<StudentModel> students) => students.length;

int activeCohortsCount(List<CohortModel> cohorts) {
  return cohorts.where((c) => c.status == CohortStatus.active).length;
}

/// The completion tally for a single cohort.
///
/// Only cohorts with `status == CohortStatus.completed` have a completion
/// rate at all — an in-progress cohort can't be judged yet, and is never
/// silently counted as a failure, so this returns [CompletionTally.zero]
/// (not, say, zero-passed-but-nonzero-evaluated) for anything else.
///
/// [GradeModel] records for the cohort are the source of truth when any
/// exist (one per evaluated student, written by Grading & Evaluation).
/// If none exist yet, this falls back to each roster student's
/// [StudentModel.status]: `completed`/`alumni` count as a pass, `droppedOut`
/// counts as a fail, and `active` is excluded entirely (a completed cohort
/// with a still-"active" student is a data inconsistency, not a pass or a
/// fail — counting it either way would misrepresent the rate).
CompletionTally cohortCompletionTally({
  required CohortModel cohort,
  required List<GradeModel> grades,
  required Map<String, StudentModel> studentsById,
}) {
  if (cohort.status != CohortStatus.completed) return CompletionTally.zero;

  final cohortGrades = grades.where((g) => g.cohortId == cohort.id).toList();
  if (cohortGrades.isNotEmpty) {
    final passed = cohortGrades.where((g) => g.passed).length;
    return CompletionTally(passed: passed, evaluated: cohortGrades.length);
  }

  var passed = 0;
  var evaluated = 0;
  for (final studentId in cohort.studentIds) {
    final student = studentsById[studentId];
    if (student == null) continue;
    switch (student.status) {
      case EnrollmentStatus.completed:
      case EnrollmentStatus.alumni:
        passed++;
        evaluated++;
      case EnrollmentStatus.droppedOut:
        evaluated++;
      case EnrollmentStatus.active:
        break;
    }
  }
  return CompletionTally(passed: passed, evaluated: evaluated);
}

/// Overall completion tally across every completed cohort institution-wide,
/// narrowed by [filter] (Screen 29). With the default [AnalyticsFilter.none]
/// this is exactly Screen 26's figure.
CompletionTally overallCompletionTally({
  required List<CohortModel> cohorts,
  required List<GradeModel> grades,
  required List<StudentModel> students,
  AnalyticsFilter filter = AnalyticsFilter.none,
}) {
  final studentsById = {for (final s in students) s.id: s};
  return cohorts
      .where(filter.includes)
      .map(
        (c) => cohortCompletionTally(
          cohort: c,
          grades: grades,
          studentsById: studentsById,
        ),
      )
      .fold(CompletionTally.zero, (a, b) => a + b);
}

/// Completed cohorts' tallies grouped by calendar year.
///
/// Grouped by the year of [CohortModel.endDate] — that field isn't
/// nullable on this model (it always resolves to a real `DateTime`, see
/// `CohortModel.fromFirestore`), so there's no `startDate` fallback to
/// apply here.
///
/// A year with no entry in the returned map has no completed-cohort data
/// at all; a year that IS present but whose [CompletionTally.evaluated]
/// is 0 is a real "zero-denominator" data point (a completed cohort with
/// nobody to evaluate) and must be rendered as "—", not skipped silently.
Map<int, CompletionTally> completionTallyByYear({
  required List<CohortModel> cohorts,
  required List<GradeModel> grades,
  required List<StudentModel> students,
  AnalyticsFilter filter = AnalyticsFilter.none,
}) {
  final studentsById = {for (final s in students) s.id: s};
  final result = <int, CompletionTally>{};
  for (final cohort in cohorts) {
    if (!filter.includes(cohort)) continue;
    final year = cohort.endDate.year;
    final tally = cohortCompletionTally(
      cohort: cohort,
      grades: grades,
      studentsById: studentsById,
    );
    result[year] = (result[year] ?? CompletionTally.zero) + tally;
  }
  return result;
}

/// Enrollment share per training, all-time, for the popular-themes donut.
///
/// Counts a student once per training they've ever had in
/// [StudentModel.enrolledTracks] (not just their current one), sorted
/// largest first. Trainings beyond [otherThreshold] are folded into a
/// single "Other" slice — only when there actually are more than that many,
/// so a small catalog never gets an "Other" slice of its own.
List<ThemeEnrollment> popularThemes({
  required List<StudentModel> students,
  required List<TrainingModel> trainings,
  int otherThreshold = 5,
}) {
  final counts = <String, int>{};
  for (final student in students) {
    for (final trainingId in student.enrolledTracks) {
      counts[trainingId] = (counts[trainingId] ?? 0) + 1;
    }
  }

  final titleById = {for (final t in trainings) t.id: t.title};
  final slices =
      counts.entries
          .map(
            (e) => ThemeEnrollment(
              label: titleById[e.key] ?? 'Unknown track',
              studentCount: e.value,
            ),
          )
          .toList()
        ..sort((a, b) => b.studentCount.compareTo(a.studentCount));

  if (slices.length <= otherThreshold) return slices;

  final kept = slices.take(otherThreshold).toList();
  final otherCount = slices
      .skip(otherThreshold)
      .fold(0, (sum, s) => sum + s.studentCount);
  kept.add(ThemeEnrollment(label: 'Other', studentCount: otherCount));
  return kept;
}

// ---------------------------------------------------------------------------
// Detailed Analytics (Screen 29) — filtered views over the same maths
// ---------------------------------------------------------------------------

/// The KPI row for a filter: the completion tally plus how many completed
/// cohorts were included. [cohortCount] == 0 is the "no completed cohorts
/// match these filters" state — distinct from a 0% rate.
class AnalyticsKpis {
  const AnalyticsKpis({required this.tally, required this.cohortCount});

  final CompletionTally tally;
  final int cohortCount;

  bool get hasData => cohortCount > 0;

  @override
  bool operator ==(Object other) =>
      other is AnalyticsKpis &&
      other.tally == tally &&
      other.cohortCount == cohortCount;

  @override
  int get hashCode => Object.hash(tally, cohortCount);

  @override
  String toString() => 'AnalyticsKpis(tally: $tally, cohortCount: $cohortCount)';
}

AnalyticsKpis analyticsKpis({
  required List<CohortModel> cohorts,
  required List<GradeModel> grades,
  required List<StudentModel> students,
  AnalyticsFilter filter = AnalyticsFilter.none,
}) {
  return AnalyticsKpis(
    tally: overallCompletionTally(
      cohorts: cohorts,
      grades: grades,
      students: students,
      filter: filter,
    ),
    cohortCount: cohorts.where(filter.includes).length,
  );
}

/// Completed cohorts' tallies grouped by training id, narrowed by [filter].
/// Like [completionTallyByYear], a present key with 0 evaluated is a real
/// zero-denominator point ("—"), not missing data.
Map<String, CompletionTally> completionTallyByTraining({
  required List<CohortModel> cohorts,
  required List<GradeModel> grades,
  required List<StudentModel> students,
  AnalyticsFilter filter = AnalyticsFilter.none,
}) {
  final studentsById = {for (final s in students) s.id: s};
  final result = <String, CompletionTally>{};
  for (final cohort in cohorts.where(filter.includes)) {
    final tally = cohortCompletionTally(
      cohort: cohort,
      grades: grades,
      studentsById: studentsById,
    );
    result[cohort.trainingId] =
        (result[cohort.trainingId] ?? CompletionTally.zero) + tally;
  }
  return result;
}

/// Every year that has at least one completed cohort (by `endDate`),
/// ascending — the Year filter's options.
List<int> completedCohortYears(List<CohortModel> cohorts) {
  return {
    for (final c in cohorts)
      if (c.status == CohortStatus.completed) c.endDate.year,
  }.toList()
    ..sort();
}

/// One row of the Detailed Analytics breakdown table / CSV export.
class CohortBreakdownRow {
  const CohortBreakdownRow({
    required this.cohortId,
    required this.trainingTitle,
    required this.cohortName,
    required this.year,
    required this.trainerNames,
    required this.tally,
  });

  final String cohortId;
  final String trainingTitle;
  final String cohortName;
  final int year;
  final List<String> trainerNames;
  final CompletionTally tally;

  @override
  String toString() =>
      'CohortBreakdownRow($trainingTitle $cohortName $year $trainerNames $tally)';
}

/// One [CohortBreakdownRow] per completed cohort matching [filter], newest
/// year first, then by training title and cohort name. Titles and trainer
/// names are resolved by id at call time (never stored copies); an unknown
/// training shows as "Unknown track" and an unknown trainer id is skipped.
List<CohortBreakdownRow> cohortBreakdown({
  required List<CohortModel> cohorts,
  required List<GradeModel> grades,
  required List<StudentModel> students,
  required List<TrainingModel> trainings,
  required List<TrainerModel> trainers,
  AnalyticsFilter filter = AnalyticsFilter.none,
}) {
  final studentsById = {for (final s in students) s.id: s};
  final titleById = {for (final t in trainings) t.id: t.title};
  final trainerNameById = {for (final t in trainers) t.id: t.name};

  final rows = [
    for (final cohort in cohorts.where(filter.includes))
      CohortBreakdownRow(
        cohortId: cohort.id,
        trainingTitle: titleById[cohort.trainingId] ?? 'Unknown track',
        cohortName: cohort.name,
        year: cohort.endDate.year,
        trainerNames: [
          for (final id in cohort.trainerIds)
            if (trainerNameById[id] != null) trainerNameById[id]!,
        ],
        tally: cohortCompletionTally(
          cohort: cohort,
          grades: grades,
          studentsById: studentsById,
        ),
      ),
  ];
  rows.sort((a, b) {
    final byYear = b.year.compareTo(a.year);
    if (byYear != 0) return byYear;
    final byTitle =
        a.trainingTitle.toLowerCase().compareTo(b.trainingTitle.toLowerCase());
    if (byTitle != 0) return byTitle;
    return a.cohortName.compareTo(b.cohortName);
  });
  return rows;
}

/// "63%" for a rate, "—" for a zero denominator.
String formatRate(double? rate) =>
    rate == null ? '—' : '${(rate * 100).round()}%';

/// Quotes a CSV field per RFC 4180: wrapped in double quotes (inner quotes
/// doubled) whenever it contains a comma, quote, CR or LF.
String csvField(String value) {
  if (value.contains(RegExp('[",\r\n]'))) {
    return '"${value.replaceAll('"', '""')}"';
  }
  return value;
}

/// The breakdown table as CSV: one header line (no comments, no BOM), one
/// line per row, then a totals line. Lines end in CRLF (RFC 4180). Rates
/// are whole percentages; a zero denominator leaves the rate cell empty
/// rather than writing a non-ASCII "—" spreadsheets may mis-decode.
/// Multiple trainers are joined with "; ".
String breakdownCsv(List<CohortBreakdownRow> rows) {
  String rateCell(CompletionTally t) =>
      t.rate == null ? '' : '${(t.rate! * 100).round()}%';

  final total = rows.fold(CompletionTally.zero, (sum, r) => sum + r.tally);
  final lines = <List<String>>[
    ['Training', 'Cohort', 'Year', 'Trainers', 'Evaluated', 'Passed', 'Completion rate'],
    for (final r in rows)
      [
        r.trainingTitle,
        r.cohortName,
        '${r.year}',
        r.trainerNames.join('; '),
        '${r.tally.evaluated}',
        '${r.tally.passed}',
        rateCell(r.tally),
      ],
    [
      'Total',
      '${rows.length} cohort${rows.length == 1 ? '' : 's'}',
      '',
      '',
      '${total.evaluated}',
      '${total.passed}',
      rateCell(total),
    ],
  ];
  return '${lines.map((l) => l.map(csvField).join(',')).join('\r\n')}\r\n';
}
