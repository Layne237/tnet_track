import '../../core/constants/app_constants.dart';
import '../models/training_model.dart';
import '../services/firestore_service.dart';

/// Data access for [TrainingModel]s (the public "tracks"/programs).
class TrainingRepository {
  TrainingRepository({FirestoreService<TrainingModel>? service})
      : _service = service ??
            FirestoreService<TrainingModel>(
              collectionPath: AppConstants.trainingsCollection,
              fromFirestore: TrainingModel.fromFirestore,
              toFirestore: (training) => training.toFirestore(),
            );

  final FirestoreService<TrainingModel> _service;

  Future<TrainingModel?> getById(String id) => _service.getById(id);

  Stream<TrainingModel?> watchById(String id) => _service.watchById(id);

  Stream<List<TrainingModel>> watchAll() => _service.watchAll();

  /// Published trainings only, for the public browse flow.
  Stream<List<TrainingModel>> watchPublished() {
    return _service.watchWhere(
      (ref) => ref.where('isPublished', isEqualTo: true),
    );
  }

  Future<void> create(String id, TrainingModel training) => _service.set(id, training);

  Future<void> update(String id, Map<String, dynamic> data) => _service.update(id, data);

  Future<void> delete(String id) => _service.delete(id);
}
