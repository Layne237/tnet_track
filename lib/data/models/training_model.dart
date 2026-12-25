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
      order: _asInt(map['order']) ?? 0,
      title: _asString(map['title']) ?? '',
      description: _asString(map['description']),
    );
  }

  Map<String, dynamic> toMap() {
    return {'order': order, 'title': title, 'description': description};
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

  factory TrainingModel.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    return TrainingModel.fromMap(doc.id, doc.data() ?? const {});
  }

  /// Parses Firestore and imported JSON maps defensively. Older program
  /// documents may omit optional fields or store dates/numbers as strings.
  factory TrainingModel.fromMap(String id, Map<String, dynamic> data) {
    final rawCurriculum = data['curriculum'];
    final curriculum = <TrainingModuleItem>[];
    if (rawCurriculum is Iterable) {
      for (final item in rawCurriculum) {
        if (item is Map) {
          curriculum.add(
            TrainingModuleItem.fromMap(Map<String, dynamic>.from(item)),
          );
        }
      }
    }

    return TrainingModel(
      id: id,
      title: _asString(data['title']) ?? '',
      description: _asString(data['description']) ?? '',
      category: _asString(data['category']),
      durationWeeks: _asInt(data['durationWeeks']) ?? 0,
      prerequisites: _asStringList(data['prerequisites']),
      curriculum: curriculum,
      imageUrl: _asString(data['imageUrl']),
      isPublished: _asBool(data['isPublished']) ?? true,
      createdAt: _asDateTime(data['createdAt']) ?? DateTime.now(),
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

String? _asString(Object? value) => value is String ? value : null;

int? _asInt(Object? value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value.trim());
  return null;
}

bool? _asBool(Object? value) {
  if (value is bool) return value;
  if (value is String) {
    switch (value.trim().toLowerCase()) {
      case 'true':
        return true;
      case 'false':
        return false;
    }
  }
  return null;
}

List<String> _asStringList(Object? value) {
  if (value is! Iterable) return const [];
  return value.whereType<String>().toList();
}

DateTime? _asDateTime(Object? value) {
  if (value is Timestamp) return value.toDate();
  if (value is DateTime) return value;
  if (value is String) return DateTime.tryParse(value);
  if (value is num) return DateTime.fromMillisecondsSinceEpoch(value.toInt());
  return null;
}
