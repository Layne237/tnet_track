import '../../core/constants/app_constants.dart';
import '../models/trainer_model.dart';
import '../services/firestore_service.dart';

/// Data access for [TrainerModel]s.
class TrainerRepository {
  TrainerRepository({FirestoreService<TrainerModel>? service})
      : _service = service ??
            FirestoreService<TrainerModel>(
              collectionPath: AppConstants.trainersCollection,
              fromFirestore: TrainerModel.fromFirestore,
              toFirestore: (trainer) => trainer.toFirestore(),
            );

  final FirestoreService<TrainerModel> _service;

  Future<TrainerModel?> getById(String id) => _service.getById(id);

  Stream<TrainerModel?> watchById(String id) => _service.watchById(id);

  Stream<List<TrainerModel>> watchAll() => _service.watchAll();

  Future<void> create(String id, TrainerModel trainer) => _service.set(id, trainer);

  Future<void> update(String id, Map<String, dynamic> data) => _service.update(id, data);

  Future<void> delete(String id) => _service.delete(id);
}
