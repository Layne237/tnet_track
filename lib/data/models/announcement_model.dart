import 'package:cloud_firestore/cloud_firestore.dart';

/// A message posted by staff for students to see on their dashboard and
/// announcements feed. [cohortId]/[trainingId] narrow the audience; both
/// null means a broadcast to every student.
class AnnouncementModel {
  const AnnouncementModel({
    required this.id,
    required this.title,
    required this.message,
    required this.postedByStaffId,
    required this.postedByName,
    this.cohortId,
    this.trainingId,
    required this.postedAt,
  });

  final String id;
  final String title;
  final String message;

  final String postedByStaffId;
  final String postedByName;

  /// Narrows the audience to a single cohort, e.g. a schedule change.
  final String? cohortId;

  /// Narrows the audience to every cohort of one track.
  final String? trainingId;

  final DateTime postedAt;

  factory AnnouncementModel.fromFirestore(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data()!;
    return AnnouncementModel(
      id: doc.id,
      title: data['title'] as String? ?? '',
      message: data['message'] as String? ?? '',
      postedByStaffId: data['postedByStaffId'] as String? ?? '',
      postedByName: data['postedByName'] as String? ?? '',
      cohortId: data['cohortId'] as String?,
      trainingId: data['trainingId'] as String?,
      postedAt: (data['postedAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'title': title,
      'message': message,
      'postedByStaffId': postedByStaffId,
      'postedByName': postedByName,
      'cohortId': cohortId,
      'trainingId': trainingId,
      'postedAt': Timestamp.fromDate(postedAt),
    };
  }
}

/// Screen 13's targeting rule, in one place: an announcement reaches a member
/// of [cohort] when it's a broadcast (no cohort/track target), aimed at that
/// cohort, or aimed at that cohort's track. With no cohort, only broadcasts.
/// Used by the student Announcements feed and the Notifications feed.
bool announcementTargetsCohort(
  AnnouncementModel announcement, {
  required String? cohortId,
  required String? trainingId,
}) {
  final isBroadcast = announcement.cohortId == null && announcement.trainingId == null;
  final matchesCohort = cohortId != null && announcement.cohortId == cohortId;
  final matchesTraining = trainingId != null && announcement.trainingId == trainingId;
  return isBroadcast || matchesCohort || matchesTraining;
}
