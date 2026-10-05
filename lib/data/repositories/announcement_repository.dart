import '../../core/constants/app_constants.dart';
import '../models/announcement_model.dart';
import '../services/firestore_service.dart';

/// Data access for [AnnouncementModel]s.
class AnnouncementRepository {
  AnnouncementRepository({FirestoreService<AnnouncementModel>? service})
    : _service =
          service ??
          FirestoreService<AnnouncementModel>(
            collectionPath: AppConstants.announcementsCollection,
            fromFirestore: AnnouncementModel.fromFirestore,
            toFirestore: (announcement) => announcement.toFirestore(),
          );

  final FirestoreService<AnnouncementModel> _service;

  Future<AnnouncementModel?> getById(String id) => _service.getById(id);

  Stream<AnnouncementModel?> watchById(String id) => _service.watchById(id);

  /// All announcements, newest first, for the student announcements feed
  /// and dashboard preview.
  Stream<List<AnnouncementModel>> watchRecent({int limit = 20}) {
    return _service.watchWhere(
      (ref) => ref.orderBy('postedAt', descending: true).limit(limit),
    );
  }

  Future<void> create(String id, AnnouncementModel announcement) =>
      _service.set(id, announcement);

  /// Posts a new announcement from the composer, letting Firestore generate
  /// the document id — an announcement has no natural deterministic id, and
  /// duplicate submits are prevented by disabling Publish while submitting,
  /// not by an id scheme. Returns the created doc's id.
  Future<String> submit(AnnouncementModel announcement) async {
    final ref = await _service.add(announcement);
    return ref.id;
  }

  Future<void> update(String id, Map<String, dynamic> data) =>
      _service.update(id, data);

  Future<void> delete(String id) => _service.delete(id);
}
