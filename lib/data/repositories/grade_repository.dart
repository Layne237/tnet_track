import '../../core/constants/app_constants.dart';
import '../models/grade_model.dart';
import '../services/firestore_service.dart';

/// Data access for [GradeModel] records.
class GradeRepository {
  GradeRepository({FirestoreService<GradeModel>? service})
    : _service =
          service ??
          FirestoreService<GradeModel>(
            collectionPath: AppConstants.gradesCollection,
            fromFirestore: GradeModel.fromFirestore,
            toFirestore: (grade) => grade.toFirestore(),
          );

  final FirestoreService<GradeModel> _service;

  /// All evaluations recorded for a cohort, for the Grading & Evaluation
  /// screen's pre-fill.
  Stream<List<GradeModel>> watchByCohort(String cohortId) {
    return _service.watchWhere(
      (ref) => ref.where('cohortId', isEqualTo: cohortId),
    );
  }

  /// Every evaluation institution-wide, for admin analytics' completion-rate
  /// calculations.
  Stream<List<GradeModel>> watchAll() => _service.watchAll();

  Future<void> create(String id, GradeModel grade) => _service.set(id, grade);

  Future<void> update(String id, Map<String, dynamic> data) =>
      _service.update(id, data);

  Future<void> delete(String id) => _service.delete(id);
}
