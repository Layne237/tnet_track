import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/models/student_model.dart';
import '../data/models/trainer_model.dart';
import 'staff_provider.dart';
import 'trainer_provider.dart';

/// All trainers, for admin's trainer/staff management screen.
final allTrainersProvider = StreamProvider<List<TrainerModel>>((ref) {
  return ref.watch(trainerRepositoryProvider).watchAll();
});

// allCohortsProvider (used by admin's training-programs management and
// analytics screens too) lives in trainer_provider.dart, declared once
// alongside cohortRepositoryProvider which it wraps — don't redeclare it
// here; it was duplicated by mistake once already (fixed 2026-10-05, see
// staff_home_screen.dart's import of the trainer_provider.dart version).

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
  final students = ref.watch(studentRegistryProvider).value ?? const <StudentModel>[];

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
