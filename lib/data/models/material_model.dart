import 'package:cloud_firestore/cloud_firestore.dart';

/// The kind of resource a [MaterialModel] points at, used to pick its icon
/// and to describe it in the UI.
enum MaterialFileType {
  pdf,
  video,
  link,
  doc,
  other;

  static MaterialFileType fromString(String value) {
    return MaterialFileType.values.firstWhere(
      (e) => e.name == value,
      orElse: () => MaterialFileType.other,
    );
  }
}

/// One course resource (slides, video, link, document) shared by a trainer
/// for a module of a track. Students browse these grouped by module;
/// trainers upload them.
class MaterialModel {
  const MaterialModel({
    required this.id,
    required this.trainingId,
    required this.moduleOrder,
    required this.title,
    required this.fileType,
    required this.fileUrl,
    required this.uploadedByTrainerId,
    required this.uploadedAt,
  });

  final String id;

  /// The track this material belongs to ([TrainingModel.id]).
  final String trainingId;

  /// Matches [TrainingModuleItem.order], so materials can be grouped per
  /// curriculum module.
  final int moduleOrder;

  final String title;
  final MaterialFileType fileType;
  final String fileUrl;
  final String uploadedByTrainerId;
  final DateTime uploadedAt;

  factory MaterialModel.fromFirestore(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data()!;
    return MaterialModel(
      id: doc.id,
      trainingId: data['trainingId'] as String? ?? '',
      moduleOrder: data['moduleOrder'] as int? ?? 0,
      title: data['title'] as String? ?? '',
      fileType: MaterialFileType.fromString(data['fileType'] as String? ?? 'other'),
      fileUrl: data['fileUrl'] as String? ?? '',
      uploadedByTrainerId: data['uploadedByTrainerId'] as String? ?? '',
      uploadedAt: (data['uploadedAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'trainingId': trainingId,
      'moduleOrder': moduleOrder,
      'title': title,
      'fileType': fileType.name,
      'fileUrl': fileUrl,
      'uploadedByTrainerId': uploadedByTrainerId,
      'uploadedAt': Timestamp.fromDate(uploadedAt),
    };
  }
}
