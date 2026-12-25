import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

/// Human-readable diagnostics for Firestore failures, including the error code
/// when the SDK throws a [FirebaseException] (e.g. `permission-denied`,
/// `failed-precondition` for a missing composite index).
String describeFirestoreError(Object error) {
  if (error is FirebaseException) {
    return '${error.code}: ${error.message ?? 'no message'}';
  }
  return error.toString();
}

/// Logs a Firestore failure with the collection, operation and error code so
/// live (web) failures can be diagnosed from the browser console / device logs.
void logFirestoreError(
  String collection,
  String operation,
  Object error, [
  StackTrace? stackTrace,
]) {
  debugPrint(
    '[firestore] $operation on $collection failed (${describeFirestoreError(error)})',
  );
  if (stackTrace != null) {
    debugPrint('[firestore] stack: $stackTrace');
  }
}

/// Wraps a Firestore read stream so an error is logged with its collection and
/// code, then replaced by [fallback] instead of bubbling into a provider error
/// state (which would render a "Something went wrong" screen for a user who
/// simply has no data yet or whose record isn't provisioned).
Stream<T> logAndRecover<T>(
  String collection,
  String operation,
  Stream<T> source, {
  required T fallback,
}) async* {
  try {
    await for (final value in source) {
      yield value;
    }
  } catch (error, stackTrace) {
    logFirestoreError(collection, operation, error, stackTrace);
    yield fallback;
  }
}

/// Logs a Firestore stream failure with collection, operation and Firebase
/// error details, then preserves the provider's error state for its UI.
Stream<T> logAndRethrow<T>(
  String collection,
  String operation,
  Stream<T> source,
) async* {
  try {
    await for (final value in source) {
      yield value;
    }
  } catch (error, stackTrace) {
    logFirestoreError(collection, operation, error, stackTrace);
    Error.throwWithStackTrace(error, stackTrace);
  }
}
