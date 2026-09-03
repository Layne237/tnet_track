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

  Future<void> create(String id, StudentModel student) => _service.set(id, student);

  Future<void> update(String id, Map<String, dynamic> data) => _service.update(id, data);

  Future<void> delete(String id) => _service.delete(id);
}
