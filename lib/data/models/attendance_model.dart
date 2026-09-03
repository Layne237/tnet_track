import 'package:cloud_firestore/cloud_firestore.dart';

/// Attendance status for a single student on a single session date.
enum AttendanceStatus {
  present,
  absent,
  late,
  excused;

  static AttendanceStatus fromString(String value) {
    return AttendanceStatus.values.firstWhere(
      (e) => e.name == value,
      orElse: () => AttendanceStatus.absent,
    );
  }
}

/// One attendance record: a student's status for a cohort on a given date,
/// marked by a trainer. Trainers create one of these per student per
/// session; students/staff read aggregates from these for progress and
/// analytics screens.
class AttendanceModel {
  const AttendanceModel({
    required this.id,
    required this.studentId,
    required this.cohortId,
    required this.sessionDate,
    required this.status,
    required this.markedByTrainerId,
    this.moduleId,
    this.notes,
    required this.createdAt,
  });

  final String id;
  final String studentId;
  final String cohortId;
  final DateTime sessionDate;
  final AttendanceStatus status;
  final String markedByTrainerId;

  /// Optional link to the [TrainingModuleItem] covered in this session.
  final String? moduleId;
  final String? notes;

  final DateTime createdAt;

  factory AttendanceModel.fromFirestore(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data()!;
    return AttendanceModel(
      id: doc.id,
      studentId: data['studentId'] as String? ?? '',
      cohortId: data['cohortId'] as String? ?? '',
      sessionDate: (data['sessionDate'] as Timestamp?)?.toDate() ?? DateTime.now(),
      status: AttendanceStatus.fromString(data['status'] as String? ?? 'absent'),
      markedByTrainerId: data['markedByTrainerId'] as String? ?? '',
      moduleId: data['moduleId'] as String?,
      notes: data['notes'] as String?,
      createdAt: (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'studentId': studentId,
      'cohortId': cohortId,
      'sessionDate': Timestamp.fromDate(sessionDate),
      'status': status.name,
      'markedByTrainerId': markedByTrainerId,
      'moduleId': moduleId,
      'notes': notes,
      'createdAt': Timestamp.fromDate(createdAt),
    };
  }
}
