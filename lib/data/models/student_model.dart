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
      status == EnrollmentStatus.alumni &&
      showOnAlumniWall &&
      !wallHiddenByAdmin;

  final DateTime createdAt;

  factory StudentModel.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    return StudentModel.fromMap(doc.id, doc.data() ?? const {});
  }

  /// Defensive map parser for older/imported student documents. Firestore
  /// records can predate optional fields or contain date values serialized as
  /// ISO strings instead of native timestamps.
  factory StudentModel.fromMap(String id, Map<String, dynamic> data) {
    return StudentModel(
      id: id,
      name: _studentString(data['name']) ?? '',
      email: _studentString(data['email']) ?? '',
      phone: _studentString(data['phone']) ?? '',
      userId: _studentString(data['userId']),
      enrolledTracks: _studentStringList(data['enrolledTracks']),
      currentCohortId: _studentString(data['currentCohortId']),
      profilePhotoUrl: _studentString(data['profilePhotoUrl']),
      status: EnrollmentStatus.fromString(
        _studentString(data['status']) ?? 'active',
      ),
      gender: _studentString(data['gender']),
      dateOfBirth: _studentDateTime(data['dateOfBirth']),
      city: _studentString(data['city']),
      highestEducation: _studentString(data['highestEducation']),
      isEmployed: _studentBool(data['isEmployed']),
      employer: _studentString(data['employer']),
      testimonial: _studentString(data['testimonial']),
      showOnAlumniWall: _studentBool(data['showOnAlumniWall']) ?? false,
      wallHiddenByAdmin: _studentBool(data['wallHiddenByAdmin']) ?? false,
      wallEditedByAdminAt: _studentDateTime(data['wallEditedByAdminAt']),
      wallEditedByAdminUid: _studentString(data['wallEditedByAdminUid']),
      createdAt: _studentDateTime(data['createdAt']) ?? DateTime.now(),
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
      'dateOfBirth': dateOfBirth == null
          ? null
          : Timestamp.fromDate(dateOfBirth!),
      'city': city,
      'highestEducation': highestEducation,
      'isEmployed': isEmployed,
      'employer': employer,
      'testimonial': testimonial,
      'showOnAlumniWall': showOnAlumniWall,
      'wallHiddenByAdmin': wallHiddenByAdmin,
      'wallEditedByAdminAt': wallEditedByAdminAt == null
          ? null
          : Timestamp.fromDate(wallEditedByAdminAt!),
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

String? _studentString(Object? value) => value is String ? value : null;

bool? _studentBool(Object? value) {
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

List<String> _studentStringList(Object? value) {
  if (value is! Iterable) return const [];
  return value.whereType<String>().toList();
}

DateTime? _studentDateTime(Object? value) {
  if (value is Timestamp) return value.toDate();
  if (value is DateTime) return value;
  if (value is String) return DateTime.tryParse(value);
  if (value is num) return DateTime.fromMillisecondsSinceEpoch(value.toInt());
  return null;
}
