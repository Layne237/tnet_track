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

  /// Public tracking lookup. Reads the application document directly by its
  /// [referenceCode], which is also the Firestore document id. This uses a
  /// document `get` (not a collection `where` query) so it complies with the
  /// public-read rule in `firestore.rules`.
  Future<ApplicationModel?> getByReferenceCode(String referenceCode) {
    return _service.getById(referenceCode);
  }

  /// Creates an application using [referenceCode] as the Firestore document id.
  /// The public confirmation/lookup flow and the security rules both key off
  /// this value, so the doc id and `referenceCode` field must stay identical.
  Future<void> create(String id, ApplicationModel application) {
    assert(id == application.referenceCode, 'Application doc id must equal referenceCode');
    return _service.set(id, application);
  }

  /// Submits a new application from the public application form. The
  /// reference code is used as the document id so public lookups can fetch it
  /// by id without a collection query.
  Future<String> submit(ApplicationModel application) async {
    await _service.set(application.referenceCode, application);
    return application.referenceCode;
  }

  /// A collision-free suffix for a new reference code, derived from a fresh
  /// Firestore auto-id (since the reference code is now the document id, a
  /// random 4-digit suffix could overwrite an existing application).
  String newReferenceSuffix() => _service.newId().substring(0, 8).toUpperCase();

  Future<void> update(String id, Map<String, dynamic> data) => _service.update(id, data);

  Future<void> delete(String id) => _service.delete(id);
}
