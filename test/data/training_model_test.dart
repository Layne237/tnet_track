import 'package:flutter_test/flutter_test.dart';
import 'package:tnet_track/data/models/training_model.dart';

void main() {
  group('TrainingModel.fromMap', () {
    test('accepts legacy optional fields and Timestamp/String mismatches', () {
      final createdAt = DateTime.utc(2025, 3, 4, 12);
      final model = TrainingModel.fromMap('legacy-program', {
        'title': 'Legacy programme',
        'durationWeeks': '12',
        'isPublished': 'false',
        'createdAt': createdAt.toIso8601String(),
        'prerequisites': ['Basic computer skills', 42],
        'curriculum': [
          {'order': 2.0, 'title': 'Second module'},
          'malformed module',
        ],
      });

      expect(model.id, 'legacy-program');
      expect(model.title, 'Legacy programme');
      expect(model.description, '');
      expect(model.durationWeeks, 12);
      expect(model.isPublished, isFalse);
      expect(model.createdAt, createdAt);
      expect(model.prerequisites, ['Basic computer skills']);
      expect(model.curriculum, hasLength(1));
      expect(model.curriculum.single.order, 2);
    });

    test(
      'malformed optional values fall back without rejecting the program',
      () {
        final model = TrainingModel.fromMap('sparse-program', {
          'title': 123,
          'description': null,
          'durationWeeks': 'unknown',
          'isPublished': 'unknown',
          'createdAt': 'not a date',
          'prerequisites': 'not a list',
          'curriculum': [
            null,
            5,
            {'order': 'bad', 'title': false},
          ],
        });

        expect(model.id, 'sparse-program');
        expect(model.title, '');
        expect(model.description, '');
        expect(model.durationWeeks, 0);
        expect(model.isPublished, isTrue);
        expect(model.prerequisites, isEmpty);
        expect(model.curriculum, hasLength(1));
        expect(model.curriculum.single.order, 0);
        expect(model.curriculum.single.title, '');
      },
    );
  });
}
