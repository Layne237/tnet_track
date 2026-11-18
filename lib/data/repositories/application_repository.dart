import '../../core/constants/app_constants.dart';
import '../models/application_model.dart';
import '../services/firestore_service.dart';

/// Data access for [ApplicationModel]s.
class ApplicationRepository {
  ApplicationRepository({FirestoreService<ApplicationModel>? service})
      : _service = service ??
            FirestoreService<ApplicationModel>(
              collectionPath: AppConstants.applicationsCollection,
              fromFirestore: ApplicationModel.fromFirestore,
              toFirestore: (application) => application.toFirestore(),
            );

  final FirestoreService<ApplicationModel> _service;

  Future<ApplicationModel?> getById(String id) => _service.getById(id);

  Stream<ApplicationModel?> watchById(String id) => _service.watchById(id);

  Stream<List<ApplicationModel>> watchAll() => _service.watchAll();

  Stream<List<ApplicationModel>> watchByStatus(ApplicationStatus status) {
    return _service.watchWhere(
      (ref) => ref.where('status', isEqualTo: status.name),
    );
  }

  /// Applications submitted with [email] — how a signed-in student's own
  /// application is linked, since applications are created before an
  /// account exists and carry no uid.
  Stream<List<ApplicationModel>> watchByEmail(String email) {
    return _service.watchWhere((ref) => ref.where('email', isEqualTo: email));
  }

  Future<ApplicationModel?> getByReferenceCode(String referenceCode) async {
    final results = await _service.getWhere(
      (ref) => ref.where('referenceCode', isEqualTo: referenceCode).limit(1),
    );
    return results.isEmpty ? null : results.first;
  }

  Future<void> create(String id, ApplicationModel application) => _service.set(id, application);

  /// Submits a new application from the public application form, letting
  /// Firestore generate the document id. Returns the created doc's id.
  Future<String> submit(ApplicationModel application) async {
    final ref = await _service.add(application);
    return ref.id;
  }

  Future<void> update(String id, Map<String, dynamic> data) => _service.update(id, data);

  Future<void> delete(String id) => _service.delete(id);
}
