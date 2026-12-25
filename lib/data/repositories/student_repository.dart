import '../../core/constants/app_constants.dart';
import '../../core/utils/firestore_error.dart';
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

  /// The `users/{uid}.studentId` link, when set. Mirrors `myStudentId()` in
  /// `firestore.rules`: the authenticated user's own `users/{uid}` doc is
  /// always readable, so this is the authoritative way to discover which
  /// `students` doc belongs to the session (including a pre-signup record
  /// created by staff under an application's reference code).
  ///
  /// Failures are logged and treated as "no link" so a rules hiccup cannot
  /// crash the student providers.
  Future<String?> linkedStudentId(String uid) async {
    try {
      final doc = await _service.collection.firestore
          .collection(AppConstants.usersCollection)
          .doc(uid)
          .get();
      final linked = doc.data()?['studentId'] as String?;
      return (linked == null || linked.isEmpty) ? null : linked;
    } catch (error, stackTrace) {
      logFirestoreError(AppConstants.usersCollection, 'get users/$uid', error, stackTrace);
      return null;
    }
  }

  Stream<String?> watchLinkedStudentId(String uid) async* {
    try {
      await for (final doc in _service.collection.firestore
          .collection(AppConstants.usersCollection)
          .doc(uid)
          .snapshots()) {
        final linked = doc.data()?['studentId'] as String?;
        yield (linked == null || linked.isEmpty) ? null : linked;
      }
    } catch (error, stackTrace) {
      logFirestoreError(AppConstants.usersCollection, 'watch users/$uid', error, stackTrace);
      yield null;
    }
  }

  Stream<StudentModel?> _safeWatchById(String id) async* {
    try {
      await for (final student in watchById(id)) {
        yield student;
      }
    } catch (error, stackTrace) {
      logFirestoreError(
        AppConstants.studentsCollection,
        'get students/$id',
        error,
        stackTrace,
      );
      yield null;
    }
  }

  Stream<StudentModel?> _safeWatchByEmail(String email) async* {
    try {
      await for (final student in watchByEmail(email)) {
        yield student;
      }
    } catch (error, stackTrace) {
      logFirestoreError(
        AppConstants.studentsCollection,
        'query email on students',
        error,
        stackTrace,
      );
      yield null;
    }
  }

  /// Resolves the student record for a signed-in user: first the authoritative
  /// `users/{uid}.studentId` link (or `students/{uid}` when unlinked), then by
  /// normalized email for an approved applicant whose student record was
  /// created by staff before they signed up (so its doc id is not their uid).
  /// The returned model keeps its real Firestore doc id so downstream
  /// cohort/attendance/grade/certificate lookups use the right id.
  Future<StudentModel?> resolveForUser(String uid, String email) async {
    final linkedId = await linkedStudentId(uid);
    final targetId = linkedId ?? uid;

    StudentModel? byId;
    try {
      byId = await getById(targetId);
    } catch (error, stackTrace) {
      logFirestoreError(
        AppConstants.studentsCollection,
        'get students/$targetId',
        error,
        stackTrace,
      );
    }
    if (byId != null) return byId;
    // When an explicit link is set, that record is authoritative: never claim
    // a different student by email while the link points elsewhere.
    if (linkedId != null) return null;

    try {
      return await findByEmail(email);
    } catch (error, stackTrace) {
      logFirestoreError(
        AppConstants.studentsCollection,
        'query email on students',
        error,
        stackTrace,
      );
      return null;
    }
  }

  /// Stream variant of [resolveForUser]. Reads `users/{uid}` for the link
  /// first, then watches the linked `students` doc directly so a linked user
  /// never performs a denied `get` on a non-existent `students/{uid}` doc.
  Stream<StudentModel?> watchForUser(String uid, String email) {
    return watchLinkedStudentId(uid).asyncExpand((linkedId) {
      final targetId = linkedId ?? uid;
      return _safeWatchById(targetId).asyncExpand((byId) {
        if (byId != null) return Stream.value(byId);
        if (linkedId != null) return Stream.value(null);
        return _safeWatchByEmail(email);
      });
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
