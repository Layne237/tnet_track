import 'package:cloud_firestore/cloud_firestore.dart';

/// A trainer's evaluation of one student's performance in a cohort: an
/// optional numeric score, a pass/fail outcome, and optional notes. A
/// `passed: true` evaluation is what unlocks that student's [CertificateModel]
/// for the cohort's track (see the Grading & Evaluation screen).
class GradeModel {
  const GradeModel({
    required this.id,
    required this.studentId,
    required this.cohortId,
    required this.trainingId,
    this.score,
    required this.passed,
    this.notes,
    required this.evaluatedByTrainerId,
    required this.evaluatedAt,
  });

  final String id;
  final String studentId;
  final String cohortId;
  final String trainingId;

  /// Not every evaluation needs a numeric score.
  final double? score;

  final bool passed;
  final String? notes;
  final String evaluatedByTrainerId;
  final DateTime evaluatedAt;

  factory GradeModel.fromFirestore(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data()!;
    return GradeModel(
      id: doc.id,
      studentId: data['studentId'] as String? ?? '',
      cohortId: data['cohortId'] as String? ?? '',
      trainingId: data['trainingId'] as String? ?? '',
      score: (data['score'] as num?)?.toDouble(),
      passed: data['passed'] as bool? ?? false,
      notes: data['notes'] as String?,
      evaluatedByTrainerId: data['evaluatedByTrainerId'] as String? ?? '',
      evaluatedAt: (data['evaluatedAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'studentId': studentId,
      'cohortId': cohortId,
      'trainingId': trainingId,
      'score': score,
      'passed': passed,
      'notes': notes,
      'evaluatedByTrainerId': evaluatedByTrainerId,
      'evaluatedAt': Timestamp.fromDate(evaluatedAt),
    };
  }
}
