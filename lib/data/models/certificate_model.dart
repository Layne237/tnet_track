import 'package:cloud_firestore/cloud_firestore.dart';

/// A certificate of completion issued to a student for a finished track.
/// Certificates stay locked (see [isUnlocked]) until staff/admin confirm
/// all completion requirements (attendance, grading) are met.
class CertificateModel {
  const CertificateModel({
    required this.id,
    required this.studentId,
    required this.trainingId,
    required this.cohortId,
    required this.certificateNumber,
    this.isUnlocked = false,
    this.dateIssued,
    this.pdfUrl,
    this.qrCodeData,
    required this.createdAt,
  });

  final String id;
  final String studentId;
  final String trainingId;
  final String cohortId;

  /// Human-readable certificate reference, e.g. "TNT-2026-0418".
  final String certificateNumber;

  /// Whether the certificate has been issued and is available to view/
  /// download. False while requirements are still outstanding.
  final bool isUnlocked;

  final DateTime? dateIssued;
  final String? pdfUrl;

  /// Data encoded in the certificate's verification QR code (typically a
  /// verification URL containing [certificateNumber]).
  final String? qrCodeData;

  final DateTime createdAt;

  factory CertificateModel.fromFirestore(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data()!;
    return CertificateModel(
      id: doc.id,
      studentId: data['studentId'] as String? ?? '',
      trainingId: data['trainingId'] as String? ?? '',
      cohortId: data['cohortId'] as String? ?? '',
      certificateNumber: data['certificateNumber'] as String? ?? '',
      isUnlocked: data['isUnlocked'] as bool? ?? false,
      dateIssued: (data['dateIssued'] as Timestamp?)?.toDate(),
      pdfUrl: data['pdfUrl'] as String?,
      qrCodeData: data['qrCodeData'] as String?,
      createdAt: (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'studentId': studentId,
      'trainingId': trainingId,
      'cohortId': cohortId,
      'certificateNumber': certificateNumber,
      'isUnlocked': isUnlocked,
      'dateIssued': dateIssued == null ? null : Timestamp.fromDate(dateIssued!),
      'pdfUrl': pdfUrl,
      'qrCodeData': qrCodeData,
      'createdAt': Timestamp.fromDate(createdAt),
    };
  }
}
