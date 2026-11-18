import '../../core/constants/app_constants.dart';
import '../models/attendance_model.dart';
import '../services/firestore_service.dart';

/// Data access for [AttendanceModel] records.
class AttendanceRepository {
  AttendanceRepository({FirestoreService<AttendanceModel>? service})
      : _service = service ??
            FirestoreService<AttendanceModel>(
              collectionPath: AppConstants.attendanceCollection,
              fromFirestore: AttendanceModel.fromFirestore,
              toFirestore: (attendance) => attendance.toFirestore(),
            );

  final FirestoreService<AttendanceModel> _service;

  Stream<List<AttendanceModel>> watchByStudent(String studentId) {
    return _service.watchWhere(
      (ref) => ref.where('studentId', isEqualTo: studentId),
    );
  }

  /// All attendance records for a cohort, across every session date and
  /// student — for the roster screen's per-student attendance summary.
  /// Fetching once and grouping client-side by `studentId` is much cheaper
  /// than a `watchByStudent` listener per roster row.
  Stream<List<AttendanceModel>> watchByCohort(String cohortId) {
    return _service.watchWhere(
      (ref) => ref.where('cohortId', isEqualTo: cohortId),
    );
  }

  /// Attendance across several cohorts in one listener (Firestore `whereIn`
  /// takes at most 30 values; a trainer never has anywhere near that many).
  Stream<List<AttendanceModel>> watchByCohorts(List<String> cohortIds) {
    if (cohortIds.isEmpty) return Stream.value(const []);
    return _service.watchWhere(
      (ref) => ref.where('cohortId', whereIn: cohortIds.take(30).toList()),
    );
  }

  Stream<List<AttendanceModel>> watchByCohortAndDate(String cohortId, DateTime date) {
    final dayStart = DateTime(date.year, date.month, date.day);
    final dayEnd = dayStart.add(const Duration(days: 1));
    return _service.watchWhere(
      (ref) => ref
          .where('cohortId', isEqualTo: cohortId)
          .where('sessionDate', isGreaterThanOrEqualTo: dayStart)
          .where('sessionDate', isLessThan: dayEnd),
    );
  }

  Future<void> create(String id, AttendanceModel attendance) => _service.set(id, attendance);

  Future<void> update(String id, Map<String, dynamic> data) => _service.update(id, data);

  Future<void> delete(String id) => _service.delete(id);
}
