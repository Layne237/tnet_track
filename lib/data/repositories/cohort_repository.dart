import '../../core/constants/app_constants.dart';
import '../models/cohort_model.dart';
import '../services/firestore_service.dart';

/// Data access for [CohortModel]s.
class CohortRepository {
  CohortRepository({FirestoreService<CohortModel>? service})
      : _service = service ??
            FirestoreService<CohortModel>(
              collectionPath: AppConstants.cohortsCollection,
              fromFirestore: CohortModel.fromFirestore,
              toFirestore: (cohort) => cohort.toFirestore(),
            );

  final FirestoreService<CohortModel> _service;

  Future<CohortModel?> getById(String id) => _service.getById(id);

  Stream<CohortModel?> watchById(String id) => _service.watchById(id);

  Stream<List<CohortModel>> watchAll() => _service.watchAll();

  Stream<List<CohortModel>> watchByTrainer(String trainerId) {
    return _service.watchWhere(
      (ref) => ref.where('trainerIds', arrayContains: trainerId),
    );
  }

  Stream<List<CohortModel>> watchByTraining(String trainingId) {
    return _service.watchWhere(
      (ref) => ref.where('trainingId', isEqualTo: trainingId),
    );
  }

  Future<void> create(String id, CohortModel cohort) => _service.set(id, cohort);

  Future<void> update(String id, Map<String, dynamic> data) => _service.update(id, data);

  Future<void> delete(String id) => _service.delete(id);
}
