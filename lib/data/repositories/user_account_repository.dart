import '../../core/constants/app_constants.dart';
import '../../shared/models/user_role.dart';
import '../models/user_account_model.dart';
import '../services/firestore_service.dart';

/// Data access for [UserAccountModel]s — a view over the shared `users`
/// collection (every role's doc lives there), not a collection of its own.
class UserAccountRepository {
  UserAccountRepository({FirestoreService<UserAccountModel>? service})
      : _service = service ??
            FirestoreService<UserAccountModel>(
              collectionPath: AppConstants.usersCollection,
              fromFirestore: UserAccountModel.fromFirestore,
              toFirestore: (account) => account.toFirestore(),
            );

  final FirestoreService<UserAccountModel> _service;

  Future<UserAccountModel?> getById(String uid) => _service.getById(uid);

  Stream<UserAccountModel?> watchById(String uid) => _service.watchById(uid);

  /// Accounts with any of [roles], for the admin's Trainer & Staff
  /// Management screen. Filtered client-side (over the one `watchAll()`
  /// listener) rather than a Firestore `whereIn`, consistent with how the
  /// rest of this app filters small collections — avoids depending on a
  /// query feature that may not be supported by the vendored
  /// fake_cloud_firestore fork used in tests.
  Stream<List<UserAccountModel>> watchByRoles(List<UserRole> roles) {
    return _service.watchAll().map((all) => all.where((a) => roles.contains(a.role)).toList());
  }

  Future<void> update(String uid, Map<String, dynamic> data) => _service.update(uid, data);
}
