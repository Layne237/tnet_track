import '../../data/models/cohort_model.dart';
import '../../data/models/grade_model.dart';
import '../../data/models/student_model.dart';
import '../../data/models/trainer_model.dart';
import '../../data/models/training_model.dart';
import 'analytics_calculator.dart';

/// A [TrainingModel] paired with the institution-wide numbers the admin's
/// Program Management screen (Screen 28) shows on each program card:
/// how many students are/were enrolled across its cohorts, its all-time
/// completion tally, and the trainer it's most associated with.
///
/// None of this is stored on the training document itself — it's derived
/// from that training's cohorts (and their trainers/grades), so a program
/// card stays correct as cohorts are added, filled, and completed.
class ProgramSummary {
  const ProgramSummary({
    required this.training,
    required this.enrolledCount,
    required this.completion,
    this.leadTrainer,
  });

  final TrainingModel training;

  /// Distinct students across every cohort of this training (a student who
  /// repeated a cohort still counts once), not a sum of cohort sizes.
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

    final enrolled = <String>{};
    for (final cohort in programCohorts) {
      enrolled.addAll(cohort.studentIds);
    }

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
        enrolledCount: enrolled.length,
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
