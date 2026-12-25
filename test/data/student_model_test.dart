import 'package:flutter_test/flutter_test.dart';
import 'package:tnet_track/data/models/student_model.dart';

void main() {
  group('StudentModel.fromMap', () {
    test('parses optional fields and ISO date strings from legacy records', () {
      final createdAt = DateTime.utc(2024, 7, 8, 9);
      final dateOfBirth = DateTime.utc(2001, 2, 3);
      final model = StudentModel.fromMap('student-1', {
        'name': 'Awa N.',
        'email': 'awa@example.cm',
        'phone': '+237 690 00 00 01',
        'status': 'alumni',
        'enrolledTracks': ['track-1', 42],
        'dateOfBirth': dateOfBirth.toIso8601String(),
        'createdAt': createdAt.toIso8601String(),
        'isEmployed': 'true',
        'showOnAlumniWall': true,
      });

      expect(model.id, 'student-1');
      expect(model.status, EnrollmentStatus.alumni);
      expect(model.enrolledTracks, ['track-1']);
      expect(model.dateOfBirth, dateOfBirth);
      expect(model.createdAt, createdAt);
      expect(model.isEmployed, isTrue);
      expect(model.wallHiddenByAdmin, isFalse);
    });

    test('malformed optional fields use safe defaults', () {
      final model = StudentModel.fromMap('student-2', {
        'name': 123,
        'email': null,
        'phone': false,
        'status': 8,
        'enrolledTracks': 'not a list',
        'dateOfBirth': 'not a date',
        'createdAt': 'not a date',
        'showOnAlumniWall': 'unknown',
        'wallHiddenByAdmin': 1,
      });

      expect(model.name, '');
      expect(model.email, '');
      expect(model.phone, '');
      expect(model.status, EnrollmentStatus.active);
      expect(model.enrolledTracks, isEmpty);
      expect(model.dateOfBirth, isNull);
      expect(model.showOnAlumniWall, isFalse);
      expect(model.wallHiddenByAdmin, isFalse);
    });
  });
}
