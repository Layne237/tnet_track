import 'package:cloud_firestore/cloud_firestore.dart';

import '../../data/models/cohort_model.dart';
import '../../data/models/student_model.dart';
import '../../data/repositories/student_repository.dart';

/// Where an alumnus stands relative to the public alumni wall.
enum AlumniWallState {
  /// Opted in, not hidden: shown publicly.
  visible,

  /// Opted in, but an admin hid them. Their consent is untouched.
  hiddenByAdmin,

  /// Never opted in (or withdrew). Nobody but the alumnus can change this.
  notOnWall,
}

AlumniWallState alumniWallStateOf(StudentModel student) {
  if (!student.showOnAlumniWall) return AlumniWallState.notOnWall;
  return student.wallHiddenByAdmin ? AlumniWallState.hiddenByAdmin : AlumniWallState.visible;
}

/// The public-wall rule, in one place: alumni who opted in and weren't
/// hidden by an admin (see [StudentModel.isVisibleOnAlumniWall]). A future
/// public wall must use this (via `visibleAlumniProvider`), never its own.
List<StudentModel> visibleAlumni(List<StudentModel> students) {
  return students.where((s) => s.isVisibleOnAlumniWall).toList()
    ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
}

/// One card on the admin wall.
class AlumniWallEntry {
  const AlumniWallEntry({
    required this.student,
    required this.trackId,
    required this.moreTracks,
  });

  final StudentModel student;

  /// The most recently completed track (see [buildAlumniWallEntries]), or
  /// null for an alumnus with no tracks on record.
  final String? trackId;

  /// How many other tracks they have, for a "+N more" hint.
  final int moreTracks;

  AlumniWallState get state => alumniWallStateOf(student);
}

/// One entry per `status == alumni` student, sorted by name.
///
/// The shown track is the one whose completed cohort (containing this
/// student) ended most recently; with no such cohort on record it falls back
/// to the last entry of [StudentModel.enrolledTracks] (tracks are appended
/// in enrolment order).
List<AlumniWallEntry> buildAlumniWallEntries({
  required List<StudentModel> students,
  required List<CohortModel> cohorts,
}) {
  final entries = <AlumniWallEntry>[];
  for (final student in students) {
    if (student.status != EnrollmentStatus.alumni) continue;
    final tracks = student.enrolledTracks;

    CohortModel? latest;
    for (final cohort in cohorts) {
      if (cohort.status != CohortStatus.completed) continue;
      if (!cohort.studentIds.contains(student.id)) continue;
      if (!tracks.contains(cohort.trainingId)) continue;
      if (latest == null || cohort.endDate.isAfter(latest.endDate)) latest = cohort;
    }

    entries.add(
      AlumniWallEntry(
        student: student,
        trackId: latest?.trainingId ?? (tracks.isEmpty ? null : tracks.last),
        moreTracks: tracks.toSet().length > 1 ? tracks.toSet().length - 1 : 0,
      ),
    );
  }
  entries.sort((a, b) => a.student.name.toLowerCase().compareTo(b.student.name.toLowerCase()));
  return entries;
}

/// The status chips on the admin wall.
enum AlumniWallFilter { all, visible, hiddenByAdmin, notOnWall }

List<AlumniWallEntry> filterAlumniWallEntries(
  List<AlumniWallEntry> entries, {
  String query = '',
  AlumniWallFilter filter = AlumniWallFilter.all,
  String? trackId,
}) {
  final needle = query.trim().toLowerCase();
  return entries.where((e) {
    final matchesState = switch (filter) {
      AlumniWallFilter.all => true,
      AlumniWallFilter.visible => e.state == AlumniWallState.visible,
      AlumniWallFilter.hiddenByAdmin => e.state == AlumniWallState.hiddenByAdmin,
      AlumniWallFilter.notOnWall => e.state == AlumniWallState.notOnWall,
    };
    return matchesState &&
        (trackId == null || e.trackId == trackId) &&
        (needle.isEmpty || e.student.name.toLowerCase().contains(needle));
  }).toList();
}

const int testimonialMaxLength = 300;

/// Every write the admin can make to the wall. Deliberately has **no** way to
/// set `showOnAlumniWall`: consent belongs to the alumnus alone, so an admin
/// can hide or restore a consenting alumnus but never put someone on the
/// wall who didn't opt in. Name, track and status are never written here.
class AlumniWallModeration {
  AlumniWallModeration(this._students);

  final StudentRepository _students;

  Future<void> hide(String studentId) =>
      _students.update(studentId, {'wallHiddenByAdmin': true});

  Future<void> restore(String studentId) =>
      _students.update(studentId, {'wallHiddenByAdmin': false});

  /// Corrects display fields (typos), stamping who and when. Blank values
  /// are stored as null.
  Future<void> editDisplayFields(
    String studentId, {
    required String testimonial,
    String? employer,
    String? adminUid,
  }) {
    String? clean(String? v) => (v == null || v.trim().isEmpty) ? null : v.trim();
    return _students.update(studentId, {
      'testimonial': clean(testimonial),
      if (employer != null) 'employer': clean(employer),
      'wallEditedByAdminAt': Timestamp.now(),
      'wallEditedByAdminUid': adminUid,
    });
  }
}
