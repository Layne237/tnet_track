import 'package:cloud_firestore/cloud_firestore.dart';

/// A trainer (or lead trainer) who delivers one or more tracks/cohorts.
class TrainerModel {
  const TrainerModel({
    required this.id,
    required this.name,
    required this.email,
    required this.phone,
    this.bio,
    this.profilePhotoUrl,
    this.specializations = const [],
    this.assignedCohortIds = const [],
    this.isLeadTrainer = false,
    required this.createdAt,
  });

  final String id;
  final String name;
  final String email;
  final String phone;
  final String? bio;
  final String? profilePhotoUrl;

  /// Subject areas this trainer teaches, e.g. ["Frontend", "UI/UX"].
  final List<String> specializations;

  /// Ids of [CohortModel]s currently assigned to this trainer.
  final List<String> assignedCohortIds;

  final bool isLeadTrainer;
  final DateTime createdAt;

  factory TrainerModel.fromFirestore(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data()!;
    return TrainerModel(
      id: doc.id,
      name: data['name'] as String? ?? '',
      email: data['email'] as String? ?? '',
      phone: data['phone'] as String? ?? '',
      bio: data['bio'] as String?,
      profilePhotoUrl: data['profilePhotoUrl'] as String?,
      specializations: List<String>.from(data['specializations'] as List? ?? const []),
      assignedCohortIds: List<String>.from(data['assignedCohortIds'] as List? ?? const []),
      isLeadTrainer: data['isLeadTrainer'] as bool? ?? false,
      createdAt: (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'name': name,
      'email': email,
      'phone': phone,
      'bio': bio,
      'profilePhotoUrl': profilePhotoUrl,
      'specializations': specializations,
      'assignedCohortIds': assignedCohortIds,
      'isLeadTrainer': isLeadTrainer,
      'createdAt': Timestamp.fromDate(createdAt),
    };
  }

  TrainerModel copyWith({
    String? name,
    String? email,
    String? phone,
    String? bio,
    String? profilePhotoUrl,
    List<String>? specializations,
    List<String>? assignedCohortIds,
    bool? isLeadTrainer,
  }) {
    return TrainerModel(
      id: id,
      name: name ?? this.name,
      email: email ?? this.email,
      phone: phone ?? this.phone,
      bio: bio ?? this.bio,
      profilePhotoUrl: profilePhotoUrl ?? this.profilePhotoUrl,
      specializations: specializations ?? this.specializations,
      assignedCohortIds: assignedCohortIds ?? this.assignedCohortIds,
      isLeadTrainer: isLeadTrainer ?? this.isLeadTrainer,
      createdAt: createdAt,
    );
  }
}
