import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:tnet_track/core/mock/mock_backend.dart';
import 'package:tnet_track/data/models/cohort_model.dart';
import 'package:tnet_track/data/models/student_model.dart';
import 'package:tnet_track/data/models/training_model.dart';
import 'package:tnet_track/data/repositories/cohort_repository.dart';
import 'package:tnet_track/data/repositories/student_repository.dart';
import 'package:tnet_track/data/repositories/training_repository.dart';
import 'package:tnet_track/data/services/firestore_service.dart';
import 'package:tnet_track/features/admin/alumni_wall.dart';
import 'package:tnet_track/features/admin/screens/alumni_wall_admin_screen.dart';
import 'package:tnet_track/features/student/screens/student_profile_screen.dart';
import 'package:tnet_track/providers/admin_provider.dart';
import 'package:tnet_track/providers/auth_provider.dart';
import 'package:tnet_track/providers/student_provider.dart';
import 'package:tnet_track/providers/trainer_provider.dart';
import 'package:tnet_track/shared/widgets/status_badge.dart';

// ---------------------------------------------------------------------------
// Helpers
// ---------------------------------------------------------------------------

StudentModel _alumnus(
  String id, {
  String? name,
  List<String> tracks = const ['t-web'],
  bool consent = false,
  bool hidden = false,
  String? testimonial,
  EnrollmentStatus status = EnrollmentStatus.alumni,
}) {
  return StudentModel(
    id: id,
    name: name ?? 'Alum $id',
    email: '$id@t.cm',
    phone: '+237 600 00 00 00',
    enrolledTracks: tracks,
    status: status,
    showOnAlumniWall: consent,
    wallHiddenByAdmin: hidden,
    testimonial: testimonial,
    isEmployed: true,
    employer: 'Employer $id',
    createdAt: DateTime(2023),
  );
}

CohortModel _cohort(String id, String trainingId, DateTime end, List<String> students,
    {CohortStatus status = CohortStatus.completed}) {
  return CohortModel(
    id: id,
    name: id,
    trainingId: trainingId,
    studentIds: students,
    startDate: end.subtract(const Duration(days: 120)),
    endDate: end,
    status: status,
    createdAt: end,
  );
}

FirestoreService<T> _service<T>(
  FakeFirebaseFirestore fs,
  String path,
  T Function(DocumentSnapshot<Map<String, dynamic>>) from,
  Map<String, dynamic> Function(T) to,
) =>
    FirestoreService<T>(collectionPath: path, fromFirestore: from, toFirestore: to, firestore: fs);

StudentRepository _studentRepo(FakeFirebaseFirestore fs) => StudentRepository(
      service: _service<StudentModel>(fs, 'students', StudentModel.fromFirestore, (s) => s.toFirestore()),
    );

List<Override> _overrides(FakeFirebaseFirestore fs, {String uid = 'admin-1'}) => [
      studentRepositoryProvider.overrideWithValue(_studentRepo(fs)),
      cohortRepositoryProvider.overrideWithValue(
        CohortRepository(
          service: _service<CohortModel>(fs, 'cohorts', CohortModel.fromFirestore, (c) => c.toFirestore()),
        ),
      ),
      trainingRepositoryProvider.overrideWithValue(
        TrainingRepository(
          service: _service<TrainingModel>(fs, 'trainings', TrainingModel.fromFirestore, (t) => t.toFirestore()),
        ),
      ),
      authStateChangesProvider.overrideWith((ref) => Stream.value(MockUser(uid: uid, email: '$uid@t.cm'))),
    ];

Future<void> _seedStore(FakeFirebaseFirestore fs) async {
  for (final (id, title) in [('t-web', 'Frontend Development'), ('t-data', 'Data Analysis')]) {
    await fs.collection('trainings').doc(id).set(
          TrainingModel(id: id, title: title, description: '', durationWeeks: 8, createdAt: DateTime(2022))
              .toFirestore(),
        );
  }
  final students = [
    _alumnus('a-vis', name: 'Vera Visible', consent: true, testimonial: 'Loved every week.'),
    _alumnus('a-hid', name: 'Hugo Hidden', consent: true, hidden: true, tracks: ['t-data']),
    _alumnus('a-no', name: 'Nina Noconsent', tracks: ['t-data'], testimonial: 'Private words.'),
    _alumnus('s-act', name: 'Sam Student', status: EnrollmentStatus.active, consent: true),
  ];
  for (final s in students) {
    await fs.collection('students').doc(s.id).set(s.toFirestore());
  }
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _tapText(WidgetTester tester, String text) async {
  final target = find.text(text).last;
  await tester.ensureVisible(target);
  await tester.pump();
  await tester.tap(target, warnIfMissed: false);
  await _settle(tester);
}

Future<void> _pumpAdmin(WidgetTester tester, FakeFirebaseFirestore fs) async {
  await tester.binding.setSurfaceSize(const Size(360, 1600)); // narrowest phone width
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    ProviderScope(overrides: _overrides(fs), child: const MaterialApp(home: AlumniWallAdminScreen())),
  );
  await _settle(tester);
}

Future<Map<String, dynamic>> _doc(FakeFirebaseFirestore fs, String id) async =>
    (await fs.collection('students').doc(id).get()).data()!;

Future<List<String>> _visibleIds(FakeFirebaseFirestore fs) async =>
    visibleAlumni(await _studentRepo(fs).watchAlumniWall().first).map((s) => s.id).toList();

Finder _badgeIn(String name, String label) => find.descendant(
      of: find.ancestor(of: find.text(name), matching: find.byType(InkWell)).first,
      matching: find.widgetWithText(StatusBadge, label),
    );

// ---------------------------------------------------------------------------

void main() {
  group('visibility rule (pure)', () {
    test('visible only when alumni && showOnAlumniWall && !wallHiddenByAdmin', () {
      expect(_alumnus('a', consent: true).isVisibleOnAlumniWall, isTrue);
      expect(_alumnus('b', consent: true, hidden: true).isVisibleOnAlumniWall, isFalse);
      expect(_alumnus('c').isVisibleOnAlumniWall, isFalse);
      expect(_alumnus('d', hidden: true).isVisibleOnAlumniWall, isFalse);
      expect(_alumnus('e', consent: true, status: EnrollmentStatus.completed).isVisibleOnAlumniWall, isFalse);
      expect(alumniWallStateOf(_alumnus('f', consent: true, hidden: true)), AlumniWallState.hiddenByAdmin);
      expect(alumniWallStateOf(_alumnus('g', hidden: true)), AlumniWallState.notOnWall);
    });

    test('a doc without the new fields means no consent and not hidden', () async {
      final fs = FakeFirebaseFirestore();
      await fs.collection('students').doc('old').set({'name': 'Old', 'status': 'alumni'});
      final s = await _studentRepo(fs).getById('old');
      expect(s!.showOnAlumniWall, isFalse);
      expect(s.wallHiddenByAdmin, isFalse);
      expect(s.testimonial, isNull);
      expect(s.isVisibleOnAlumniWall, isFalse);
    });

    test('entries: alumni only, most recently completed track, "+N more"', () {
      final multi = _alumnus('m', tracks: ['t-web', 't-data']);
      final entries = buildAlumniWallEntries(
        students: [multi, _alumnus('solo', tracks: ['t-data']), _alumnus('x', status: EnrollmentStatus.active)],
        cohorts: [
          _cohort('c-data', 't-data', DateTime(2023, 6), ['m']),
          _cohort('c-web', 't-web', DateTime(2025, 6), ['m']),
          _cohort('c-web-live', 't-web', DateTime(2026, 6), ['m'], status: CohortStatus.active),
        ],
      );
      expect(entries.map((e) => e.student.id), ['m', 'solo']);
      expect(entries.first.trackId, 't-web'); // 2025 completed beats 2023
      expect(entries.first.moreTracks, 1);
      expect(entries.last.trackId, 't-data'); // no cohort → last enrolled track
      expect(entries.last.moreTracks, 0);
    });

    test('filters by state, track and name', () {
      final entries = buildAlumniWallEntries(
        students: [
          _alumnus('v', name: 'Vera', consent: true),
          _alumnus('h', name: 'Hugo', consent: true, hidden: true, tracks: ['t-data']),
          _alumnus('n', name: 'Nina', tracks: ['t-data']),
        ],
        cohorts: const [],
      );
      List<String> ids(List<AlumniWallEntry> e) => e.map((x) => x.student.id).toList();
      expect(ids(filterAlumniWallEntries(entries, filter: AlumniWallFilter.visible)), ['v']);
      expect(ids(filterAlumniWallEntries(entries, filter: AlumniWallFilter.hiddenByAdmin)), ['h']);
      expect(ids(filterAlumniWallEntries(entries, filter: AlumniWallFilter.notOnWall)), ['n']);
      expect(ids(filterAlumniWallEntries(entries, trackId: 't-data')), ['h', 'n']);
      expect(ids(filterAlumniWallEntries(entries, query: ' NI ')), ['n']);
    });
  });

  group('moderation writes', () {
    late FakeFirebaseFirestore fs;
    late AlumniWallModeration moderation;

    setUp(() async {
      fs = FakeFirebaseFirestore();
      await _seedStore(fs);
      moderation = AlumniWallModeration(_studentRepo(fs));
    });

    test('hide removes from the visible set without touching consent; restore brings back', () async {
      expect(await _visibleIds(fs), ['a-vis']);

      await moderation.hide('a-vis');
      expect(await _visibleIds(fs), isEmpty);
      expect((await _doc(fs, 'a-vis'))['showOnAlumniWall'], isTrue);
      expect((await _doc(fs, 'a-vis'))['wallHiddenByAdmin'], isTrue);

      await moderation.restore('a-vis');
      expect(await _visibleIds(fs), ['a-vis']);
      expect((await _doc(fs, 'a-vis'))['showOnAlumniWall'], isTrue);
    });

    test('an admin can never make a non-consenting alumnus visible', () async {
      await moderation.restore('a-no');
      await moderation.editDisplayFields('a-no', testimonial: 'x');
      expect((await _doc(fs, 'a-no'))['showOnAlumniWall'], isFalse);
      expect(await _visibleIds(fs), isNot(contains('a-no')));
    });

    test('editing changes only display fields and stamps who/when', () async {
      final before = await _doc(fs, 'a-vis');
      await moderation.editDisplayFields('a-vis', testimonial: '  Fixed typo.  ', employer: 'Orange', adminUid: 'admin-1');
      final after = await _doc(fs, 'a-vis');
      expect(after['testimonial'], 'Fixed typo.');
      expect(after['employer'], 'Orange');
      expect(after['wallEditedByAdminUid'], 'admin-1');
      expect(after['wallEditedByAdminAt'], isA<Timestamp>());
      for (final key in ['name', 'status', 'enrolledTracks', 'showOnAlumniWall', 'wallHiddenByAdmin']) {
        expect(after[key], before[key], reason: key);
      }
    });
  });

  group('AlumniWallAdminScreen', () {
    late FakeFirebaseFirestore fs;

    setUp(() async {
      fs = FakeFirebaseFirestore();
      await _seedStore(fs);
    });

    testWidgets('grid shows alumni only, with track, job, testimonial and state badges', (tester) async {
      await _pumpAdmin(tester, fs);

      expect(find.text('Alumni Wall'), findsOneWidget);
      expect(find.text('3 alumni · 1 visible'), findsOneWidget);
      expect(find.text('Sam Student'), findsNothing); // active, not alumni
      expect(find.text('“Loved every week.”'), findsOneWidget);
      expect(find.text('Employer a-vis'), findsOneWidget);
      expect(find.text('Frontend Development'), findsWidgets);
      expect(_badgeIn('Vera Visible', 'Visible'), findsOneWidget);
      expect(_badgeIn('Hugo Hidden', 'Hidden'), findsOneWidget);
      expect(_badgeIn('Nina Noconsent', 'Not on wall'), findsOneWidget);
      expect(find.byIcon(Icons.person), findsNWidgets(3)); // photo fallback
    });

    testWidgets('chips and search filter; no results is distinct from empty', (tester) async {
      await _pumpAdmin(tester, fs);

      await _tapText(tester, 'Hidden by admin');
      expect(find.text('Hugo Hidden'), findsOneWidget);
      expect(find.text('Vera Visible'), findsNothing);

      await _tapText(tester, 'Not on wall (no consent)');
      expect(find.text('Nina Noconsent'), findsOneWidget);
      expect(find.text('Hugo Hidden'), findsNothing);

      await _tapText(tester, 'All');
      await tester.enterText(find.byType(TextField).first, 'zzz');
      await _settle(tester);
      expect(find.text('No matching alumni'), findsOneWidget);
      expect(find.text('No alumni yet'), findsNothing);

      await _tapText(tester, 'Clear filters');
      expect(find.text('Vera Visible'), findsOneWidget);
    });

    testWidgets('empty store shows "No alumni yet"', (tester) async {
      await _pumpAdmin(tester, FakeFirebaseFirestore());
      expect(find.text('No alumni yet'), findsOneWidget);
    });

    testWidgets('hide asks for confirmation, keeps consent, and restore brings them back', (tester) async {
      await _pumpAdmin(tester, fs);

      await _tapText(tester, 'Vera Visible');
      await _tapText(tester, 'Hide');
      expect(find.text('Hide Vera Visible?'), findsOneWidget);
      await _tapText(tester, 'Cancel');
      expect((await _doc(fs, 'a-vis'))['wallHiddenByAdmin'], isFalse);

      await _tapText(tester, 'Hide');
      await tester.tap(find.widgetWithText(TextButton, 'Hide'));
      await _settle(tester);
      expect(find.text('Vera Visible is hidden from the alumni wall.'), findsOneWidget);
      expect((await _doc(fs, 'a-vis'))['wallHiddenByAdmin'], isTrue);
      expect((await _doc(fs, 'a-vis'))['showOnAlumniWall'], isTrue);
      expect(find.text('Restore'), findsOneWidget);

      await _tapText(tester, 'Restore');
      expect(find.text('Vera Visible is back on the alumni wall.'), findsOneWidget);
      expect((await _doc(fs, 'a-vis'))['wallHiddenByAdmin'], isFalse);
    });

    testWidgets('a non-consenting alumnus has disabled actions and an explanation', (tester) async {
      await _pumpAdmin(tester, fs);

      await _tapText(tester, 'Nina Noconsent');
      expect(find.textContaining("hasn't opted in to the alumni wall"), findsOneWidget);
      await _tapText(tester, 'Hide');
      await _tapText(tester, 'Edit');
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.text('Save'), findsNothing);
      final doc = await _doc(fs, 'a-no');
      expect(doc['showOnAlumniWall'], isFalse);
      expect(doc['wallHiddenByAdmin'], isFalse);
    });

    testWidgets('editing a testimonial updates the card; name, track and status unchanged', (tester) async {
      await _pumpAdmin(tester, fs);

      await _tapText(tester, 'Vera Visible');
      await _tapText(tester, 'Edit');
      await tester.enterText(find.widgetWithText(TextField, 'Testimonial'), 'Loved every single week.');
      await _settle(tester);
      await _tapText(tester, 'Save');
      expect(find.text('Changes saved.'), findsOneWidget);

      Navigator.of(tester.element(find.text('Changes saved.'))).pop();
      await _settle(tester);
      expect(find.text('“Loved every single week.”'), findsOneWidget);
      expect(find.text('Vera Visible'), findsOneWidget);
      expect(_badgeIn('Vera Visible', 'Visible'), findsOneWidget);

      final doc = await _doc(fs, 'a-vis');
      expect(doc['name'], 'Vera Visible');
      expect(doc['status'], 'alumni');
      expect(doc['enrolledTracks'], ['t-web']);
      expect(doc['wallEditedByAdminUid'], 'admin-1');
    });
  });

  group('Profile (Screen 15) consent controls', () {
    testWidgets('an alumnus opts in and writes a testimonial from Edit Profile', (tester) async {
      await tester.binding.setSurfaceSize(const Size(420, 1800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final fs = FakeFirebaseFirestore();
      await _seedStore(fs);

      await tester.pumpWidget(
        ProviderScope(
          overrides: _overrides(fs, uid: 'a-no'),
          child: const MaterialApp(home: StudentProfileScreen()),
        ),
      );
      await _settle(tester);
      expect(find.textContaining("You're not on the alumni wall"), findsOneWidget);

      await _tapText(tester, 'Edit Profile');
      await _tapText(tester, 'Show me on the alumni wall');
      await tester.enterText(find.widgetWithText(TextFormField, 'Your testimonial'), 'Now public.');
      await _settle(tester);
      await _tapText(tester, 'Save');

      final doc = await _doc(fs, 'a-no');
      expect(doc['showOnAlumniWall'], isTrue);
      expect(doc['testimonial'], 'Now public.');
      expect(doc['wallHiddenByAdmin'], isFalse);
      expect(await _visibleIds(fs), containsAll(['a-vis', 'a-no']));
    });

    testWidgets('a non-alumni student sees no alumni-wall controls', (tester) async {
      await tester.binding.setSurfaceSize(const Size(420, 1800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final fs = FakeFirebaseFirestore();
      await _seedStore(fs);

      await tester.pumpWidget(
        ProviderScope(
          overrides: _overrides(fs, uid: 's-act'),
          child: const MaterialApp(home: StudentProfileScreen()),
        ),
      );
      await _settle(tester);
      await _tapText(tester, 'Edit Profile');
      expect(find.text('Show me on the alumni wall'), findsNothing);
      expect(find.text('Your testimonial'), findsNothing);
    });
  });

  group('seeded MockBackend', () {
    test('7 alumni over 3 tracks; visibleAlumniProvider yields the 3 opted-in, unhidden ones', () async {
      await MockBackend.seedIfNeeded();
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final students = await container.read(studentRepositoryProvider).watchAll().first;
      final alumni = students.where((s) => s.status == EnrollmentStatus.alumni).toList();
      expect(alumni, hasLength(7));
      expect(alumni.expand((s) => s.enrolledTracks).toSet(), hasLength(3));
      expect(alumni.where((s) => alumniWallStateOf(s) == AlumniWallState.hiddenByAdmin), hasLength(1));
      expect(alumni.where((s) => alumniWallStateOf(s) == AlumniWallState.notOnWall), hasLength(3));
      expect(alumni.where((s) => s.testimonial != null), hasLength(4));

      final sub = container.listen(visibleAlumniProvider, (_, _) {});
      addTearDown(sub.close);
      final visible = await container.read(visibleAlumniProvider.future);
      expect(visible, hasLength(3));
      expect(visible.every((s) => s.showOnAlumniWall && !s.wallHiddenByAdmin), isTrue);
    });
  });
}
