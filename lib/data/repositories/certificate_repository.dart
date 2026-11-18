import 'package:cloud_firestore/cloud_firestore.dart';

import '../../core/constants/app_constants.dart';
import '../models/certificate_model.dart';
import '../services/firestore_service.dart';

/// Data access for [CertificateModel]s.
class CertificateRepository {
  CertificateRepository({FirestoreService<CertificateModel>? service})
      : _service = service ??
            FirestoreService<CertificateModel>(
              collectionPath: AppConstants.certificatesCollection,
              fromFirestore: CertificateModel.fromFirestore,
              toFirestore: (certificate) => certificate.toFirestore(),
            );

  final FirestoreService<CertificateModel> _service;

  Future<CertificateModel?> getById(String id) => _service.getById(id);

  Stream<CertificateModel?> watchById(String id) => _service.watchById(id);

  Stream<List<CertificateModel>> watchByStudent(String studentId) {
    return _service.watchWhere(
      (ref) => ref.where('studentId', isEqualTo: studentId),
    );
  }

  /// The student's existing certificate for a track, if any — regardless of
  /// how its id was originally generated (seed data uses auto-generated
  /// ids; the Grading & Evaluation screen uses a deterministic one for new
  /// certificates it creates) — so a trainer re-evaluating a passing
  /// student always finds and updates the one certificate rather than
  /// risking a duplicate.
  Future<CertificateModel?> getByStudentAndTraining(String studentId, String trainingId) async {
    final results = await _service.getWhere(
      (ref) => ref.where('studentId', isEqualTo: studentId).where('trainingId', isEqualTo: trainingId),
    );
    return results.isEmpty ? null : results.first;
  }

  Future<void> create(String id, CertificateModel certificate) => _service.set(id, certificate);

  /// The certificate number for the [seq]-th certificate issued in [year]:
  /// `TNT-{year}-{seq, 4 digits}` (the format the seeded certificates use).
  static String formatNumber(int year, int seq) => 'TNT-$year-${seq.toString().padLeft(4, '0')}';

  /// Unlocks the student's certificate for [trainingId], issuing one if none
  /// exists. A record found by student+training (whatever its id — seeded
  /// ones use auto-ids) is unlocked in place; otherwise one is created at the
  /// deterministic id `{trainingId}_{studentId}`. Either way, a certificate
  /// that has no number yet takes the next one from `counters/{year}` inside
  /// the same transaction: two trainers passing students at the same moment
  /// never get the same number, and a retry never issues a second one.
  Future<void> issueOrUnlock({
    required String studentId,
    required String trainingId,
    required String cohortId,
    DateTime? now,
  }) async {
    final issuedAt = now ?? DateTime.now();
    final existing = await getByStudentAndTraining(studentId, trainingId);
    if (existing != null && existing.isUnlocked) return; // already issued

    final collection = _service.collection;
    final firestore = collection.firestore;
    final id = existing?.id ?? '${trainingId}_$studentId';
    final certificateRef = collection.doc(id);
    final counterRef = firestore.collection(AppConstants.countersCollection).doc('${issuedAt.year}');

    await firestore.runTransaction((tx) async {
      // All reads before any write (a Firestore transaction rule).
      final current = (await tx.get(certificateRef)).data();
      final counter = (await tx.get(counterRef)).data();
      if (current != null && current.isUnlocked) return;

      String? number = current?.certificateNumber;
      if (number == null || number.isEmpty) {
        final seq = ((counter?['certificateSeq'] as num?)?.toInt() ?? 0) + 1;
        tx.set(counterRef, {'certificateSeq': seq}, SetOptions(merge: true));
        number = formatNumber(issuedAt.year, seq);
      }

      if (current != null) {
        tx.update(certificateRef, {
          'isUnlocked': true,
          'dateIssued': Timestamp.fromDate(issuedAt),
          'certificateNumber': number,
        });
        return;
      }
      tx.set(
        certificateRef,
        CertificateModel(
          id: id,
          studentId: studentId,
          trainingId: trainingId,
          cohortId: cohortId,
          certificateNumber: number,
          isUnlocked: true,
          dateIssued: issuedAt,
          createdAt: issuedAt,
        ),
      );
    });
  }

  Future<void> update(String id, Map<String, dynamic> data) => _service.update(id, data);

  Future<void> delete(String id) => _service.delete(id);
}
