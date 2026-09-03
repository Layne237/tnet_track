import 'package:cloud_firestore/cloud_firestore.dart';

/// A single curriculum module within a [TrainingModel]'s syllabus, e.g.
/// "State management with Riverpod" as module 4 of the Frontend track.
class TrainingModuleItem {
  const TrainingModuleItem({
    required this.order,
    required this.title,
    this.description,
  });

  final int order;
  final String title;
  final String? description;

  factory TrainingModuleItem.fromMap(Map<String, dynamic> map) {
    return TrainingModuleItem(
      order: map['order'] as int? ?? 0,
      title: map['title'] as String? ?? '',
      description: map['description'] as String?,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'order': order,
      'title': title,
      'description': description,
    };
  }
}

/// A training program / track offered by THE NET, e.g. "Frontend
/// Development" or "Data Analysis". Prospective students browse published
/// trainings publicly before applying.
class TrainingModel {
  const TrainingModel({
    required this.id,
    required this.title,
    required this.description,
    this.category,
    required this.durationWeeks,
    this.prerequisites = const [],
    this.curriculum = const [],
    this.imageUrl,
    this.isPublished = true,
    required this.createdAt,
  });

  final String id;
  final String title;
  final String description;
  final String? category;
  final int durationWeeks;

  /// Requirements a prospective student must meet, e.g. "Baccalauréat /
  /// A-Level", "Basic computer literacy".
  final List<String> prerequisites;

  final List<TrainingModuleItem> curriculum;
  final String? imageUrl;

  /// Whether this training is visible in the public browse/apply flow.
  final bool isPublished;

  final DateTime createdAt;

  factory TrainingModel.fromFirestore(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data()!;
    return TrainingModel(
      id: doc.id,
      title: data['title'] as String? ?? '',
      description: data['description'] as String? ?? '',
      category: data['category'] as String?,
      durationWeeks: data['durationWeeks'] as int? ?? 0,
      prerequisites: List<String>.from(data['prerequisites'] as List? ?? const []),
      curriculum: (data['curriculum'] as List? ?? const [])
          .map((m) => TrainingModuleItem.fromMap(Map<String, dynamic>.from(m as Map)))
          .toList(),
      imageUrl: data['imageUrl'] as String?,
      isPublished: data['isPublished'] as bool? ?? true,
      createdAt: (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'title': title,
      'description': description,
      'category': category,
      'durationWeeks': durationWeeks,
      'prerequisites': prerequisites,
      'curriculum': curriculum.map((m) => m.toMap()).toList(),
      'imageUrl': imageUrl,
      'isPublished': isPublished,
      'createdAt': Timestamp.fromDate(createdAt),
    };
  }
}
