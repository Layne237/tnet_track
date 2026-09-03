import 'package:cloud_firestore/cloud_firestore.dart';

/// Review status of a prospective student's application, as tracked by
/// both the applicant (public "track my application" flow) and staff
/// (applications inbox).
enum ApplicationStatus {
  submitted,
  pending,
  approved,
  rejected;

  static ApplicationStatus fromString(String value) {
    return ApplicationStatus.values.firstWhere(
      (e) => e.name == value,
      orElse: () => ApplicationStatus.submitted,
    );
  }
}

/// A prospective student's application to a [TrainingModel], submitted
/// through the public flow before any account exists. Once approved and
/// assigned to a cohort by staff, a corresponding [StudentModel] is created.
class ApplicationModel {
  const ApplicationModel({
    required this.id,
    required this.referenceCode,
    required this.applicantName,
    required this.email,
    required this.phone,
    required this.trainingId,
    this.preferredCohortId,
    this.status = ApplicationStatus.submitted,
    this.gender,
    this.dateOfBirth,
    this.city,
    this.highestEducation,
    this.motivationNote,
    this.reviewedByStaffId,
    this.reviewedAt,
    required this.submittedAt,
  });

  final String id;

  /// Public tracking reference shown to the applicant, e.g. "TNT-FL7-0042".
  final String referenceCode;

  final String applicantName;
  final String email;
  final String phone;

  final String trainingId;
  final String? preferredCohortId;

  final ApplicationStatus status;

  final String? gender;
  final DateTime? dateOfBirth;
  final String? city;
  final String? highestEducation;
  final String? motivationNote;

  final String? reviewedByStaffId;
  final DateTime? reviewedAt;

  final DateTime submittedAt;

  factory ApplicationModel.fromFirestore(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data()!;
    return ApplicationModel(
      id: doc.id,
      referenceCode: data['referenceCode'] as String? ?? '',
      applicantName: data['applicantName'] as String? ?? '',
      email: data['email'] as String? ?? '',
      phone: data['phone'] as String? ?? '',
      trainingId: data['trainingId'] as String? ?? '',
      preferredCohortId: data['preferredCohortId'] as String?,
      status: ApplicationStatus.fromString(data['status'] as String? ?? 'submitted'),
      gender: data['gender'] as String?,
      dateOfBirth: (data['dateOfBirth'] as Timestamp?)?.toDate(),
      city: data['city'] as String?,
      highestEducation: data['highestEducation'] as String?,
      motivationNote: data['motivationNote'] as String?,
      reviewedByStaffId: data['reviewedByStaffId'] as String?,
      reviewedAt: (data['reviewedAt'] as Timestamp?)?.toDate(),
      submittedAt: (data['submittedAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'referenceCode': referenceCode,
      'applicantName': applicantName,
      'email': email,
      'phone': phone,
      'trainingId': trainingId,
      'preferredCohortId': preferredCohortId,
      'status': status.name,
      'gender': gender,
      'dateOfBirth': dateOfBirth == null ? null : Timestamp.fromDate(dateOfBirth!),
      'city': city,
      'highestEducation': highestEducation,
      'motivationNote': motivationNote,
      'reviewedByStaffId': reviewedByStaffId,
      'reviewedAt': reviewedAt == null ? null : Timestamp.fromDate(reviewedAt!),
      'submittedAt': Timestamp.fromDate(submittedAt),
    };
  }
}
