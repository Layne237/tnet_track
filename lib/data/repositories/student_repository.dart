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

  Future<void> create(String id, StudentModel student) => _service.set(id, student);

  Future<void> update(String id, Map<String, dynamic> data) => _service.update(id, data);

  Future<void> delete(String id) => _service.delete(id);
}
