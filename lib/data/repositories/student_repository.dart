import '../../core/constants/app_constants.dart';
import '../models/student_model.dart';
import '../services/firestore_service.dart';

/// Data access for [StudentModel]s.
class StudentRepository {
  StudentRepository({FirestoreService<StudentModel>? service})
      : _service = service ??
            FirestoreService<StudentModel>(
              collectionPath: AppConstants.studentsCollection,
              fromFirestore: StudentModel.fromFirestore,
              toFirestore: (student) => student.toFirestore(),
            );

  final FirestoreService<StudentModel> _service;

  Future<StudentModel?> getById(String id) => _service.getById(id);

  Stream<StudentModel?> watchById(String id) => _service.watchById(id);

  /// Watches a student record by normalized email. Used as a fallback when a
  /// pre-signup student record was created by staff under a non-uid doc id and
  /// the applicant has since signed up (so `students/{uid}` does not exist yet).
  Stream<StudentModel?> watchByEmail(String email) {
    final normalized = email.trim().toLowerCase();
    if (normalized.isEmpty) return Stream.value(null);
    return _service.watchWhere(
      (ref) => ref.where('email', isEqualTo: normalized).limit(1),
    ).map((items) => items.isEmpty ? null : items.first);
  }

  Stream<List<StudentModel>> watchAll() => _service.watchAll();

  Stream<List<StudentModel>> watchByCohort(String cohortId) {
    return _service.watchWhere(
      (ref) => ref.where('currentCohortId', isEqualTo: cohortId),
    );
  }

  /// Alumni who may appear on the public wall, queried server-side so a
  /// public screen never downloads every student. Callers still apply
  /// [StudentModel.isVisibleOnAlumniWall] (see `visibleAlumni`).
  Stream<List<StudentModel>> watchAlumniWall() {
    return _service.watchWhere(
      (ref) => ref
          .where('status', isEqualTo: EnrollmentStatus.alumni.name)
          .where('showOnAlumniWall', isEqualTo: true)
          .where('wallHiddenByAdmin', isEqualTo: false),
    );
  }

  /// Resolves the student record for a signed-in user: by Auth uid first,
  /// then by normalized email for an approved applicant whose student record
  /// was created by staff before they signed up (so its doc id is not their
  /// uid). The returned model keeps its real Firestore doc id so downstream
  /// cohort/attendance/grade/certificate lookups use the right id.
  Future<StudentModel?> resolveForUser(String uid, String email) async {
    final byUid = await getById(uid);
    if (byUid != null) return byUid;
    return findByEmail(email);
  }

  /// Stream variant of [resolveForUser], switching to the email fallback only
  /// while `students/{uid}` does not exist.
  Stream<StudentModel?> watchForUser(String uid, String email) {
    return watchById(uid).asyncExpand((byUid) {
      if (byUid != null) return Stream.value(byUid);
      return watchByEmail(email);
    });
  }

  /// Finds a student record by (normalized) email. Used to link a pre-signup
  /// student record (created by staff when assigning an application) to the
  /// applicant's real Auth uid once they sign up.
  Future<StudentModel?> findByEmail(String email) async {
    final normalized = email.trim().toLowerCase();
    if (normalized.isEmpty) return null;
    final results = await _service.getWhere(
      (ref) => ref.where('email', isEqualTo: normalized).limit(1),
    );
    return results.isEmpty ? null : results.first;
  }

  Future<void> create(String id, StudentModel student) => _service.set(id, student);

  Future<void> update(String id, Map<String, dynamic> data) => _service.update(id, data);

  Future<void> delete(String id) => _service.delete(id);
}
