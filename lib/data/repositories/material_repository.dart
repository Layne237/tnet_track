import '../../core/constants/app_constants.dart';
import '../models/material_model.dart';
import '../services/firestore_service.dart';

/// Data access for [MaterialModel] records.
class MaterialRepository {
  MaterialRepository({FirestoreService<MaterialModel>? service})
      : _service = service ??
            FirestoreService<MaterialModel>(
              collectionPath: AppConstants.materialsCollection,
              fromFirestore: MaterialModel.fromFirestore,
              toFirestore: (material) => material.toFirestore(),
            );

  final FirestoreService<MaterialModel> _service;

  Stream<List<MaterialModel>> watchByTraining(String trainingId) {
    return _service.watchWhere(
      (ref) => ref.where('trainingId', isEqualTo: trainingId),
    );
  }

  /// Adds a new material with a Firestore-assigned id — used by the
  /// trainer's upload form, where (unlike attendance/grading) there's no
  /// natural deterministic id to upsert against; each submission is a
  /// genuinely new list item, same as how the seed data creates these.
  Future<void> add(MaterialModel material) => _service.add(material);

  Future<void> create(String id, MaterialModel material) => _service.set(id, material);

  Future<void> update(String id, Map<String, dynamic> data) => _service.update(id, data);

  Future<void> delete(String id) => _service.delete(id);
}
