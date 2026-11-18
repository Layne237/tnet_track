import '../../data/models/cohort_model.dart';
import '../../data/models/grade_model.dart';
import '../../data/models/student_model.dart';
import '../../data/models/trainer_model.dart';
import '../../data/models/training_model.dart';
import 'analytics_calculator.dart';

/// A [TrainingModel] paired with the institution-wide numbers the admin's
/// Program Management screen (Screen 28) shows for each programme: how many
/// cohorts it has run (and how many are still active/upcoming), how many
/// students have ever enrolled in it, its all-time completion tally, and the
/// trainer it's most associated with.
///
/// None of this is stored on the training document itself — it's derived
/// from that training's cohorts (and their trainers/grades), so a program
/// card stays correct as cohorts are added, filled, and completed.
class ProgramSummary {
  const ProgramSummary({
    required this.training,
    required this.cohortCount,
    required this.liveCohortCount,
    required this.enrolledCount,
    required this.completion,
    this.leadTrainer,
  });

  final TrainingModel training;

  /// Every cohort ever scheduled for this training, whatever its status.
  final int cohortCount;

  /// Cohorts of this training that are [CohortStatus.active] or
  /// [CohortStatus.upcoming] — the ones the close-programme confirmation
  /// reassures the admin are left untouched.
  final int liveCohortCount;

  /// Students ever enrolled in this training: those whose
  /// [StudentModel.enrolledTracks] contains its id. Each student counts once.
  final int enrolledCount;

  /// All-time completion tally across this training's completed cohorts —
  /// see [cohortCompletionTally] for exactly how each cohort is judged.
  final CompletionTally completion;

  /// The trainer to surface on the card: the first cohort trainer flagged
  /// [TrainerModel.isLeadTrainer] if any, else the first one on record, else
  /// null when no cohort of this training has a trainer yet.
  final TrainerModel? leadTrainer;

  /// Whether the program is open for intake — i.e. visible in the public
  /// browse/apply flow ([TrainingModel.isPublished]).
  bool get isOpen => training.isPublished;

  double? get completionRate => completion.rate;
}

/// Builds one [ProgramSummary] per training, sorted alphabetically by
/// title. Pure and dependency-free so it can be unit-tested directly.
List<ProgramSummary> buildProgramSummaries({
  required List<TrainingModel> trainings,
  required List<CohortModel> cohorts,
  required List<TrainerModel> trainers,
  required List<GradeModel> grades,
  required List<StudentModel> students,
}) {
  final studentsById = {for (final s in students) s.id: s};
  final trainersById = {for (final t in trainers) t.id: t};

  final cohortsByTraining = <String, List<CohortModel>>{};
  for (final cohort in cohorts) {
    cohortsByTraining.putIfAbsent(cohort.trainingId, () => []).add(cohort);
  }

  final summaries = <ProgramSummary>[];
  for (final training in trainings) {
    final programCohorts = cohortsByTraining[training.id] ?? const <CohortModel>[];

    final enrolledCount = students
        .where((s) => s.enrolledTracks.contains(training.id))
        .length;
    final liveCohortCount = programCohorts
        .where(
          (c) =>
              c.status == CohortStatus.active ||
              c.status == CohortStatus.upcoming,
        )
        .length;

    final completion = programCohorts
        .map(
          (c) => cohortCompletionTally(
            cohort: c,
            grades: grades,
            studentsById: studentsById,
          ),
        )
        .fold(CompletionTally.zero, (a, b) => a + b);

    final trainerIds = <String>[];
    for (final cohort in programCohorts) {
      for (final id in cohort.trainerIds) {
        if (!trainerIds.contains(id)) trainerIds.add(id);
      }
    }
    TrainerModel? leadTrainer;
    for (final id in trainerIds) {
      final trainer = trainersById[id];
      if (trainer == null) continue;
      if (trainer.isLeadTrainer) {
        leadTrainer = trainer;
        break;
      }
      leadTrainer ??= trainer;
    }

    summaries.add(
      ProgramSummary(
        training: training,
        cohortCount: programCohorts.length,
        liveCohortCount: liveCohortCount,
        enrolledCount: enrolledCount,
        completion: completion,
        leadTrainer: leadTrainer,
      ),
    );
  }

  summaries.sort(
    (a, b) =>
        a.training.title.toLowerCase().compareTo(b.training.title.toLowerCase()),
  );
  return summaries;
}

/// The All / Open / Closed chips on the Program Management screen.
enum ProgramStatusFilter { all, open, closed }

/// Narrows [summaries] to those whose title contains [query]
/// (case-insensitive, trimmed) and whose open/closed state matches [filter].
/// Order is preserved.
List<ProgramSummary> filterProgramSummaries(
  List<ProgramSummary> summaries, {
  String query = '',
  ProgramStatusFilter filter = ProgramStatusFilter.all,
}) {
  final needle = query.trim().toLowerCase();
  return summaries.where((s) {
    final matchesFilter = switch (filter) {
      ProgramStatusFilter.all => true,
      ProgramStatusFilter.open => s.isOpen,
      ProgramStatusFilter.closed => !s.isOpen,
    };
    if (!matchesFilter) return false;
    return needle.isEmpty || s.training.title.toLowerCase().contains(needle);
  }).toList();
}

/// Splits a prerequisites field on commas and/or new lines into a clean
/// list, dropping blanks.
List<String> parsePrerequisites(String raw) {
  return raw
      .split(RegExp('[,\n]'))
      .map((p) => p.trim())
      .where((p) => p.isNotEmpty)
      .toList();
}

/// Turns the editor's ordered (title, description) rows into curriculum
/// entries numbered 1..n in list order, so [TrainingModuleItem.order] always
/// matches the on-screen position after adds, removals and reorders.
List<TrainingModuleItem> buildCurriculum(
  List<({String title, String description})> rows,
) {
  return [
    for (var i = 0; i < rows.length; i++)
      TrainingModuleItem(
        order: i + 1,
        title: rows[i].title.trim(),
        description: rows[i].description.trim().isEmpty
            ? null
            : rows[i].description.trim(),
      ),
  ];
}
