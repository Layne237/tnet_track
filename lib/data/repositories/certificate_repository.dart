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

  Future<void> update(String id, Map<String, dynamic> data) => _service.update(id, data);

  Future<void> delete(String id) => _service.delete(id);
}
