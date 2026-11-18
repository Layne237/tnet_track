import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';

import '../../core/mock/mock_backend.dart';

/// Generic Firestore CRUD helper. Repositories instantiate one per
/// collection, supplying the model's `fromFirestore`/`toFirestore`
/// converters, so query/streaming boilerplate lives in one place instead of
/// being repeated per model.
///
/// Falls back to [MockBackend.firestore] when no Firebase project is
/// configured yet (see `main.dart`), so every repository works end-to-end
/// against in-memory seed data instead of throwing.
class FirestoreService<T> {
  FirestoreService({
    required String collectionPath,
    required T Function(DocumentSnapshot<Map<String, dynamic>> doc) fromFirestore,
    required Map<String, dynamic> Function(T value) toFirestore,
    FirebaseFirestore? firestore,
  })  : _fromFirestore = fromFirestore,
        _toFirestore = toFirestore,
        _collection = (firestore ?? (Firebase.apps.isNotEmpty ? FirebaseFirestore.instance : MockBackend.firestore))
            .collection(collectionPath)
            .withConverter<T>(
              fromFirestore: (snapshot, _) => fromFirestore(snapshot),
              toFirestore: (value, _) => toFirestore(value),
            );

  final T Function(DocumentSnapshot<Map<String, dynamic>> doc) _fromFirestore;
  final Map<String, dynamic> Function(T value) _toFirestore;
  final CollectionReference<T> _collection;

  // Keep references for callers that need raw converter access.
  T Function(DocumentSnapshot<Map<String, dynamic>> doc) get fromFirestore => _fromFirestore;
  Map<String, dynamic> Function(T value) get toFirestore => _toFirestore;

  CollectionReference<T> get collection => _collection;

  Future<T?> getById(String id) async {
    final doc = await _collection.doc(id).get();
    return doc.data();
  }

  Stream<T?> watchById(String id) {
    return _collection.doc(id).snapshots().map((doc) => doc.data());
  }

  Stream<List<T>> watchAll() {
    return _collection.snapshots().map((snap) => snap.docs.map((d) => d.data()).toList());
  }

  Stream<List<T>> watchWhere(Query<T> Function(CollectionReference<T> ref) queryBuilder) {
    return queryBuilder(_collection).snapshots().map((snap) => snap.docs.map((d) => d.data()).toList());
  }

  Future<List<T>> getWhere(Query<T> Function(CollectionReference<T> ref) queryBuilder) async {
    final snap = await queryBuilder(_collection).get();
    return snap.docs.map((d) => d.data()).toList();
  }

  /// A fresh Firestore auto-id for this collection, without writing
  /// anything — for callers that need the id up front (e.g. to embed it in
  /// the model) and then `set` the document themselves.
  String newId() => _collection.doc().id;

  Future<DocumentReference<T>> add(T value) {
    return _collection.add(value);
  }

  Future<void> set(String id, T value) {
    return _collection.doc(id).set(value);
  }

  Future<void> update(String id, Map<String, dynamic> data) {
    return _collection.doc(id).update(data);
  }

  Future<void> delete(String id) {
    return _collection.doc(id).delete();
  }
}
