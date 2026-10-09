import '../../data/models/cohort_model.dart';
import '../../data/models/grade_model.dart';
import '../../data/models/student_model.dart';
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

/// Overall completion tally across every completed cohort institution-wide.
CompletionTally overallCompletionTally({
  required List<CohortModel> cohorts,
  required List<GradeModel> grades,
  required List<StudentModel> students,
}) {
  final studentsById = {for (final s in students) s.id: s};
  return cohorts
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
}) {
  final studentsById = {for (final s in students) s.id: s};
  final result = <int, CompletionTally>{};
  for (final cohort in cohorts) {
    if (cohort.status != CohortStatus.completed) continue;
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
