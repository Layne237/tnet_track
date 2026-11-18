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

  /// A collision-free auto-id for a new training (never derived from the
  /// title, so two programmes with the same name can't overwrite each other).
  String newId() => _service.newId();

  Future<void> create(String id, TrainingModel training) => _service.set(id, training);

  Future<void> update(String id, Map<String, dynamic> data) => _service.update(id, data);

  /// Deliberately kept off every UI path: cohorts, students, certificates and
  /// grades reference trainings by id, so programmes are closed
  /// (`isPublished = false`), never deleted.
  Future<void> delete(String id) => _service.delete(id);
}
