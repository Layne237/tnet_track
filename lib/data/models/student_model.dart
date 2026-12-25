import 'package:cloud_firestore/cloud_firestore.dart';

/// Enrollment lifecycle status for a student within their current track.
enum EnrollmentStatus {
  active,
  completed,
  droppedOut,
  alumni;

  static EnrollmentStatus fromString(String value) {
    return EnrollmentStatus.values.firstWhere(
      (e) => e.name == value,
      orElse: () => EnrollmentStatus.active,
    );
  }
}

/// A student/trainee (and, once graduated, alumni) profile.
///
/// [enrolledTracks] holds the ids of every [TrainingModel] the student has
/// ever been enrolled in, supporting multi-track history (e.g. a student who
/// completed "Frontend" and later joined "Data Analysis"). [currentCohortId]
/// is null once a student has no active cohort (e.g. between programs).
class StudentModel {
  const StudentModel({
    required this.id,
    required this.name,
    required this.email,
    required this.phone,
    required this.enrolledTracks,
    this.currentCohortId,
    this.profilePhotoUrl,
    this.status = EnrollmentStatus.active,
    this.gender,
    this.dateOfBirth,
    this.city,
    this.highestEducation,
    this.isEmployed,
    this.employer,
    this.testimonial,
    this.showOnAlumniWall = false,
    this.wallHiddenByAdmin = false,
    this.wallEditedByAdminAt,
    this.wallEditedByAdminUid,
    this.userId,
    required this.createdAt,
  });

  final String id;
  final String name;
  final String email;
  final String phone;

  /// The Auth uid of the account that owns this student record, when it was
  /// created/assigned to an existing user. Absent for pre-signup records;
  /// those are linked via `users/{uid}.studentId` once the applicant signs up.
  final String? userId;

  /// Ids of every [TrainingModel] track this student has been enrolled in.
  final List<String> enrolledTracks;

  final String? currentCohortId;
  final String? profilePhotoUrl;
  final EnrollmentStatus status;

  final String? gender;
  final DateTime? dateOfBirth;
  final String? city;
  final String? highestEducation;

  /// Post-graduation employment tracking, shown on the alumni wall.
  final bool? isEmployed;
  final String? employer;

  /// The alumnus's own words for the alumni wall (max 300 characters, set
  /// from their Profile screen).
  final String? testimonial;

  /// The alumnus's own consent to appear on the public alumni wall. Only they
  /// set it (Profile screen); a missing value means **not** consented.
  final bool showOnAlumniWall;

  /// Admin moderation: hides a consenting alumnus from the public wall
  /// without touching their own [showOnAlumniWall] choice.
  final bool wallHiddenByAdmin;

  /// Lightweight audit of the last admin correction to wall display fields.
  final DateTime? wallEditedByAdminAt;
  final String? wallEditedByAdminUid;

  /// The single public-wall visibility rule: an alumnus who opted in and
  /// hasn't been hidden by an admin.
  bool get isVisibleOnAlumniWall =>
      status == EnrollmentStatus.alumni && showOnAlumniWall && !wallHiddenByAdmin;

  final DateTime createdAt;

  factory StudentModel.fromFirestore(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data()!;
    return StudentModel(
      id: doc.id,
      name: data['name'] as String? ?? '',
      email: data['email'] as String? ?? '',
      phone: data['phone'] as String? ?? '',
      userId: data['userId'] as String?,
      enrolledTracks: List<String>.from(data['enrolledTracks'] as List? ?? const []),
      currentCohortId: data['currentCohortId'] as String?,
      profilePhotoUrl: data['profilePhotoUrl'] as String?,
      status: EnrollmentStatus.fromString(data['status'] as String? ?? 'active'),
      gender: data['gender'] as String?,
      dateOfBirth: (data['dateOfBirth'] as Timestamp?)?.toDate(),
      city: data['city'] as String?,
      highestEducation: data['highestEducation'] as String?,
      isEmployed: data['isEmployed'] as bool?,
      employer: data['employer'] as String?,
      testimonial: data['testimonial'] as String?,
      showOnAlumniWall: data['showOnAlumniWall'] as bool? ?? false,
      wallHiddenByAdmin: data['wallHiddenByAdmin'] as bool? ?? false,
      wallEditedByAdminAt: (data['wallEditedByAdminAt'] as Timestamp?)?.toDate(),
      wallEditedByAdminUid: data['wallEditedByAdminUid'] as String?,
      createdAt: (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'name': name,
      'email': email,
      'phone': phone,
      'userId': userId,
      'enrolledTracks': enrolledTracks,
      'currentCohortId': currentCohortId,
      'profilePhotoUrl': profilePhotoUrl,
      'status': status.name,
      'gender': gender,
      'dateOfBirth': dateOfBirth == null ? null : Timestamp.fromDate(dateOfBirth!),
      'city': city,
      'highestEducation': highestEducation,
      'isEmployed': isEmployed,
      'employer': employer,
      'testimonial': testimonial,
      'showOnAlumniWall': showOnAlumniWall,
      'wallHiddenByAdmin': wallHiddenByAdmin,
      'wallEditedByAdminAt':
          wallEditedByAdminAt == null ? null : Timestamp.fromDate(wallEditedByAdminAt!),
      'wallEditedByAdminUid': wallEditedByAdminUid,
      'createdAt': Timestamp.fromDate(createdAt),
    };
  }

  StudentModel copyWith({
    String? name,
    String? email,
    String? phone,
    String? userId,
    List<String>? enrolledTracks,
    String? currentCohortId,
    String? profilePhotoUrl,
    EnrollmentStatus? status,
    String? gender,
    DateTime? dateOfBirth,
    String? city,
    String? highestEducation,
    bool? isEmployed,
    String? employer,
    String? testimonial,
    bool? showOnAlumniWall,
    bool? wallHiddenByAdmin,
    DateTime? wallEditedByAdminAt,
    String? wallEditedByAdminUid,
  }) {
    return StudentModel(
      id: id,
      name: name ?? this.name,
      email: email ?? this.email,
      phone: phone ?? this.phone,
      userId: userId ?? this.userId,
      enrolledTracks: enrolledTracks ?? this.enrolledTracks,
      currentCohortId: currentCohortId ?? this.currentCohortId,
      profilePhotoUrl: profilePhotoUrl ?? this.profilePhotoUrl,
      status: status ?? this.status,
      gender: gender ?? this.gender,
      dateOfBirth: dateOfBirth ?? this.dateOfBirth,
      city: city ?? this.city,
      highestEducation: highestEducation ?? this.highestEducation,
      isEmployed: isEmployed ?? this.isEmployed,
      employer: employer ?? this.employer,
      testimonial: testimonial ?? this.testimonial,
      showOnAlumniWall: showOnAlumniWall ?? this.showOnAlumniWall,
      wallHiddenByAdmin: wallHiddenByAdmin ?? this.wallHiddenByAdmin,
      wallEditedByAdminAt: wallEditedByAdminAt ?? this.wallEditedByAdminAt,
      wallEditedByAdminUid: wallEditedByAdminUid ?? this.wallEditedByAdminUid,
      createdAt: createdAt,
    );
  }
}
