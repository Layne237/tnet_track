import 'package:cloud_firestore/cloud_firestore.dart';

/// Lifecycle status of a cohort (a scheduled run of a [TrainingModel]).
enum CohortStatus {
  upcoming,
  active,
  completed;

  static CohortStatus fromString(String value) {
    return CohortStatus.values.firstWhere(
      (e) => e.name == value,
      orElse: () => CohortStatus.upcoming,
    );
  }
}

/// A scheduled instance of a training track, e.g. "FL7" (Frontend cohort 7)
/// running from a start date to an end date, with assigned trainers and
/// enrolled students.
class CohortModel {
  const CohortModel({
    required this.id,
    required this.name,
    required this.trainingId,
    this.trainerIds = const [],
    this.studentIds = const [],
    required this.startDate,
    required this.endDate,
    this.status = CohortStatus.upcoming,
    this.maxCapacity,
    this.location,
    this.schedule,
    required this.createdAt,
  });

  final String id;

  /// Short cohort label shown in rosters and certificates, e.g. "FL7".
  final String name;

  final String trainingId;
  final List<String> trainerIds;
  final List<String> studentIds;

  final DateTime startDate;
  final DateTime endDate;
  final CohortStatus status;

  final int? maxCapacity;
  final String? location;

  /// Human-readable schedule summary, e.g. "Mon/Wed/Fri, 6-9pm".
  final String? schedule;

  final DateTime createdAt;

  factory CohortModel.fromFirestore(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data()!;
    return CohortModel(
      id: doc.id,
      name: data['name'] as String? ?? '',
      trainingId: data['trainingId'] as String? ?? '',
      trainerIds: List<String>.from(data['trainerIds'] as List? ?? const []),
      studentIds: List<String>.from(data['studentIds'] as List? ?? const []),
      startDate: (data['startDate'] as Timestamp?)?.toDate() ?? DateTime.now(),
      endDate: (data['endDate'] as Timestamp?)?.toDate() ?? DateTime.now(),
      status: CohortStatus.fromString(data['status'] as String? ?? 'upcoming'),
      maxCapacity: data['maxCapacity'] as int?,
      location: data['location'] as String?,
      schedule: data['schedule'] as String?,
      createdAt: (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'name': name,
      'trainingId': trainingId,
      'trainerIds': trainerIds,
      'studentIds': studentIds,
      'startDate': Timestamp.fromDate(startDate),
      'endDate': Timestamp.fromDate(endDate),
      'status': status.name,
      'maxCapacity': maxCapacity,
      'location': location,
      'schedule': schedule,
      'createdAt': Timestamp.fromDate(createdAt),
    };
  }
}
