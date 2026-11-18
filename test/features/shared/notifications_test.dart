import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:tnet_track/core/mock/mock_backend.dart';
import 'package:tnet_track/core/routing/app_router.dart';
import 'package:tnet_track/data/models/announcement_model.dart';
import 'package:tnet_track/data/models/application_model.dart';
import 'package:tnet_track/data/models/attendance_model.dart';
import 'package:tnet_track/data/models/certificate_model.dart';
import 'package:tnet_track/data/models/cohort_model.dart';
import 'package:tnet_track/data/models/grade_model.dart';
import 'package:tnet_track/data/models/user_account_model.dart';
import 'package:tnet_track/features/auth/auth_service.dart';
import 'package:tnet_track/features/shared_screens/notifications_builder.dart';
import 'package:tnet_track/features/shared_screens/screens/notifications_screen.dart';
import 'package:tnet_track/features/shared_screens/widgets/notification_bell.dart';
import 'package:tnet_track/features/student/screens/student_home_screen.dart';
import 'package:tnet_track/features/trainer/screens/trainer_home_screen.dart';
import 'package:tnet_track/providers/notifications_provider.dart';
import 'package:tnet_track/shared/models/user_role.dart';

// ---------------------------------------------------------------------------
// Fixture helpers
// ---------------------------------------------------------------------------

AnnouncementModel _ann(String id, DateTime at, {String? cohortId, String? trainingId}) => AnnouncementModel(
      id: id,
      title: 'Ann $id',
      message: 'Message $id',
      postedByStaffId: 'staff',
      postedByName: 'Staff',
      cohortId: cohortId,
      trainingId: trainingId,
      postedAt: at,
    );

CohortModel _cohort(
  String id, {
  String trainingId = 't1',
  List<String> trainers = const ['T'],
  List<String> students = const [],
  CohortStatus status = CohortStatus.active,
  String? schedule,
  required DateTime start,
  required DateTime end,
}) =>
    CohortModel(
      id: id,
      name: id.toUpperCase(),
      trainingId: trainingId,
      trainerIds: trainers,
      studentIds: students,
      startDate: start,
      endDate: end,
      status: status,
      schedule: schedule,
      createdAt: start,
    );

ApplicationModel _app(
  String id, {
  String email = 'x@t.cm',
  ApplicationStatus status = ApplicationStatus.submitted,
  DateTime? reviewedAt,
  required DateTime submittedAt,
}) =>
    ApplicationModel(
      id: id,
      referenceCode: 'REF-$id',
      applicantName: 'Applicant $id',
      email: email,
      phone: '1',
      trainingId: 't1',
      status: status,
      reviewedAt: reviewedAt,
      submittedAt: submittedAt,
    );

List<String> _ids(List<NotificationItem> items) => items.map((i) => i.id).toList();

Future<void> _settle(WidgetTester tester, [int steps = 15]) async {
  for (var i = 0; i < steps; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Finder _unreadDots() =>
    find.byWidgetPredicate((w) => w.key is ValueKey<String> && (w.key as ValueKey<String>).value.startsWith('unread-'));

Widget _testApp(Widget home) {
  final router = GoRouter(
    initialLocation: '/home',
    routes: [
      GoRoute(path: '/home', builder: (_, _) => home),
      GoRoute(path: AppRoutes.notificationsPath, builder: (_, _) => const NotificationsScreen()),
      GoRoute(
        path: AppRoutes.studentAnnouncementsPath,
        builder: (_, _) => const Scaffold(body: Text('ANNOUNCEMENTS PAGE')),
      ),
      GoRoute(
        path: AppRoutes.myCertificatePath,
        builder: (_, _) => const Scaffold(body: Text('CERTIFICATE PAGE')),
      ),
      GoRoute(
        path: '/trainer/cohorts/:cohortId/attendance',
        builder: (_, state) => Scaffold(body: Text('ATTENDANCE ${state.pathParameters['cohortId']}')),
      ),
      GoRoute(path: '/:rest(.*)', builder: (_, state) => Scaffold(body: Text('OTHER ${state.uri}'))),
    ],
  );
  return ProviderScope(child: MaterialApp.router(routerConfig: router));
}

// ---------------------------------------------------------------------------

void main() {
  // Wednesday 18 Nov 2026, 10:00 (local).
  final now = DateTime(2026, 11, 18, 10);

  group('parseScheduleWeekdays', () {
    test('reads English and French day names from free text', () {
      expect(parseScheduleWeekdays('Mon/Wed/Fri, 6-9pm'), {1, 3, 5});
      expect(parseScheduleWeekdays('Tuesdays and Thursdays'), {2, 4});
      expect(parseScheduleWeekdays('Lun & Jeu 18h'), {1, 4});
      expect(parseScheduleWeekdays('Evenings, flexible'), isEmpty);
      expect(parseScheduleWeekdays(null), isEmpty);
    });
  });

  group('buildStudentNotifications', () {
    final cohort = _cohort('c1', start: DateTime(2026, 9), end: DateTime(2026, 12, 20));

    test('targeted announcements, unlocked dated certificates, linked application changes', () {
      final items = buildStudentNotifications(
        studentId: 's1',
        studentEmail: 'Me@T.cm',
        currentCohort: cohort,
        announcements: [
          _ann('broadcast', now.subtract(const Duration(hours: 1))),
          _ann('mycohort', now.subtract(const Duration(hours: 2)), cohortId: 'c1'),
          _ann('mytrack', now.subtract(const Duration(hours: 3)), trainingId: 't1'),
          _ann('othercohort', now.subtract(const Duration(hours: 4)), cohortId: 'c9'),
          _ann('othertrack', now.subtract(const Duration(hours: 5)), trainingId: 't9'),
        ],
        certificates: [
          CertificateModel(id: 'ok', studentId: 's1', trainingId: 't1', cohortId: 'c1', certificateNumber: 'N', isUnlocked: true, dateIssued: DateTime(2026, 11, 10), createdAt: DateTime(2026, 11, 10)),
          CertificateModel(id: 'locked', studentId: 's1', trainingId: 't1', cohortId: 'c1', certificateNumber: '', createdAt: DateTime(2026, 11, 1)),
          CertificateModel(id: 'undated', studentId: 's1', trainingId: 't1', cohortId: 'c1', certificateNumber: 'N', isUnlocked: true, createdAt: DateTime(2026, 11, 1)),
          CertificateModel(id: 'notmine', studentId: 's2', trainingId: 't1', cohortId: 'c1', certificateNumber: 'N', isUnlocked: true, dateIssued: DateTime(2026, 11, 12), createdAt: DateTime(2026, 11, 12)),
        ],
        applications: [
          _app('approved', email: 'me@t.cm', status: ApplicationStatus.approved, reviewedAt: DateTime(2026, 8, 20), submittedAt: DateTime(2026, 8, 1)),
          _app('pending-unreviewed', email: 'me@t.cm', submittedAt: DateTime(2026, 8, 2)),
          _app('someone-else', email: 'other@t.cm', status: ApplicationStatus.approved, reviewedAt: DateTime(2026, 8, 21), submittedAt: DateTime(2026, 8, 1)),
        ],
        trainingTitles: {'t1': 'Frontend Development'},
      );

      expect(_ids(items), [
        'announcement:broadcast',
        'announcement:mycohort',
        'announcement:mytrack',
        'certificate:ok',
        'application:approved:approved',
      ]);
      expect(items[3].body, contains('Frontend Development'));
      expect(items[3].route, AppRoutes.myCertificatePath);
      expect(items[0].route, AppRoutes.studentAnnouncementsPath);
    });

    test('a student outside the target cohort/track only gets broadcasts', () {
      final items = buildStudentNotifications(
        studentId: 's1',
        studentEmail: null,
        currentCohort: null,
        announcements: [
          _ann('broadcast', now),
          _ann('c1', now, cohortId: 'c1'),
          _ann('t1', now, trainingId: 't1'),
        ],
        certificates: const [],
        applications: const [],
      );
      expect(_ids(items), ['announcement:broadcast']);
    });
  });

  group('buildTrainerNotifications', () {
    test('announcements for my cohorts, attendance reminders this week, grading pending', () {
      expect(now.weekday, DateTime.wednesday);
      final mwf = _cohort('fl', schedule: 'Mon/Wed/Fri, 6-9pm', start: DateTime(2026, 10, 1), end: DateTime(2026, 12, 31));
      final tt = _cohort('tt', trainingId: 't2', schedule: 'Tue/Thu', start: DateTime(2026, 11, 17), end: DateTime(2026, 12, 31));
      final items = buildTrainerNotifications(
        trainerId: 'T',
        now: now,
        cohorts: [
          mwf,
          tt,
          _cohort('nosched', start: DateTime(2026, 10, 1), end: DateTime(2026, 12, 31)),
          _cohort('notmine', trainers: ['X'], schedule: 'Mon/Wed', start: DateTime(2026, 10, 1), end: DateTime(2026, 12, 31)),
          _cohort('future', status: CohortStatus.upcoming, schedule: 'Mon/Wed', start: DateTime(2026, 12, 1), end: DateTime(2027, 2, 1)),
          _cohort('ended', status: CohortStatus.completed, students: ['s1', 's2'], start: DateTime(2026, 6, 1), end: DateTime(2026, 11, 10)),
          _cohort('oldend', status: CohortStatus.completed, students: ['s1'], start: DateTime(2026, 3, 1), end: DateTime(2026, 9, 1)),
        ],
        announcements: [
          _ann('broadcast', DateTime(2026, 11, 18, 8)),
          _ann('fl', DateTime(2026, 11, 17, 8), cohortId: 'fl'),
          _ann('t2', DateTime(2026, 11, 16, 12), trainingId: 't2'),
          _ann('notmine', DateTime(2026, 11, 18, 9), cohortId: 'notmine'),
        ],
        attendance: [
          // Monday's FL session was marked; Wednesday's (today) wasn't.
          AttendanceModel(id: 'a1', studentId: 's', cohortId: 'fl', sessionDate: DateTime(2026, 11, 16, 18), status: AttendanceStatus.present, markedByTrainerId: 'T', createdAt: DateTime(2026, 11, 16)),
        ],
        grades: [
          GradeModel(id: 'g1', studentId: 's1', cohortId: 'ended', trainingId: 't1', passed: true, evaluatedByTrainerId: 'T', evaluatedAt: DateTime(2026, 11, 11)),
        ],
      );

      expect(_ids(items), [
        'announcement:broadcast', // Wed 08:00
        'attendance:fl:2026-11-18', // Wed (today), 00:00
        'announcement:fl', // Tue 08:00
        'attendance:tt:2026-11-17', // Tue — cohort started that day, nothing marked
        'announcement:t2', // Mon 12:00 (track of my TT cohort)
        'grading:ended', // ended 10 Nov, 1 of 2 graded
      ]);
      final reminder = items.firstWhere((i) => i.id == 'attendance:fl:2026-11-18');
      expect(reminder.title, 'Mark attendance for FL today');
      expect(reminder.route, AppRoutes.attendanceMarkingPath('fl'));
      expect(items.firstWhere((i) => i.id == 'grading:ended').body, '1 student still to evaluate.');
    });
  });

  group('staff and admin builders', () {
    test('staff: submitted applications to the inbox, plus announcements', () {
      final items = buildStaffNotifications(
        applications: [
          _app('new', submittedAt: DateTime(2026, 11, 18, 9)),
          _app('done', status: ApplicationStatus.approved, submittedAt: DateTime(2026, 11, 18, 9, 30)),
        ],
        announcements: [_ann('a', DateTime(2026, 11, 17))],
      );
      expect(_ids(items), ['application:new:submitted', 'announcement:a']);
      expect(items.first.route, AppRoutes.applicationsInboxPath);
      expect(items.first.title, 'New application from Applicant new');
    });

    test('admin: new applications, recently created accounts, announcements', () {
      final items = buildAdminNotifications(
        now: now,
        applications: [_app('new', submittedAt: DateTime(2026, 11, 18, 9))],
        announcements: [_ann('a', DateTime(2026, 11, 1))],
        accounts: [
          UserAccountModel(uid: 'recent', email: 'r@t.cm', fullName: 'Rita', phone: '1', role: UserRole.trainer, createdAt: DateTime(2026, 11, 10)),
          UserAccountModel(uid: 'old', email: 'o@t.cm', fullName: 'Olga', phone: '1', role: UserRole.staff, createdAt: DateTime(2026, 10, 1)),
          const UserAccountModel(uid: 'undated', email: 'u@t.cm', fullName: 'Ugo', phone: '1', role: UserRole.staff),
        ],
      );
      expect(_ids(items), ['application:new:submitted', 'account:recent', 'announcement:a']);
      expect(items.first.route, isNull); // admins can't open /staff/*
      expect(items[1].route, AppRoutes.trainerStaffManagementPath);
    });

    test('every role is empty with no data', () {
      expect(
        buildStudentNotifications(studentId: 's', studentEmail: 'e', currentCohort: null, announcements: const [], certificates: const [], applications: const []),
        isEmpty,
      );
      expect(buildTrainerNotifications(trainerId: 'T', cohorts: const [], announcements: const [], attendance: const [], grades: const [], now: now), isEmpty);
      expect(buildStaffNotifications(applications: const [], announcements: const []), isEmpty);
      expect(buildAdminNotifications(applications: const [], announcements: const [], accounts: const [], now: now), isEmpty);
    });
  });

  group('read state (per device, per user)', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    NotificationItem item(String id, DateTime at) =>
        NotificationItem(id: id, type: NotificationType.announcement, title: id, body: '', timestamp: at);

    test('markRead persists per uid; markAllRead covers everything up to now', () async {
      final a = NotificationReadController('u1');
      await Future<void>.delayed(Duration.zero);
      final old = item('old', DateTime(2020));
      final other = item('other', DateTime(2020));
      expect(a.state.isUnread(old), isTrue);

      await a.markRead('old');
      final reloaded = NotificationReadController('u1');
      await Future<void>.delayed(Duration.zero);
      expect(reloaded.state.isUnread(old), isFalse);
      expect(reloaded.state.isUnread(other), isTrue);

      final otherUser = NotificationReadController('u2');
      await Future<void>.delayed(Duration.zero);
      expect(otherUser.state.isUnread(old), isTrue);

      await reloaded.markAllRead();
      expect(reloaded.state.isUnread(other), isFalse);
      expect(reloaded.state.isUnread(item('future', DateTime.now().add(const Duration(minutes: 5)))), isTrue);
    });
  });

  group('Notifications on the seeded MockBackend', () {
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      await MockBackend.seedIfNeeded();
    });
    tearDown(() => MockBackend.auth.signOut());

    testWidgets('demo student: grouped feed, tap marks read and navigates, mark-all clears the bell', (tester) async {
      await tester.binding.setSurfaceSize(const Size(360, 1400));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await AuthService().signIn(email: MockBackend.demoStudentEmail, password: MockBackend.demoStudentPassword);

      await tester.pumpWidget(_testApp(const StudentHomeScreen()));
      await _settle(tester, 25);

      // 4 announcements that target FL7/Frontend + 1 unlocked certificate.
      expect(find.byType(NotificationBell), findsOneWidget);
      expect(find.byKey(const ValueKey('notification-badge')), findsOneWidget);
      expect(tester.widget<Text>(find.byKey(const ValueKey('notification-badge'))).data, '5');

      await tester.tap(find.byKey(const ValueKey('notification-bell')));
      await _settle(tester);

      expect(find.text('Notifications'), findsOneWidget);
      expect(find.text('Earlier'), findsOneWidget); // "Welcome to FL7!" is 48 h old
      if (DateTime.now().hour >= 6) {
        expect(find.text('Today'), findsOneWidget); // announcements 3 h and 5 h old
      }
      expect(find.text('Welcome to FL7!'), findsOneWidget);
      expect(find.text('Your certificate is ready'), findsOneWidget);
      expect(find.text('DA3 kickoff'), findsNothing); // other cohort
      expect(_unreadDots(), findsNWidgets(5));

      await tester.tap(find.text('Welcome to FL7!'));
      await _settle(tester);
      expect(find.text('ANNOUNCEMENTS PAGE'), findsOneWidget);

      tester.state<NavigatorState>(find.byType(Navigator).first).pop();
      await _settle(tester);
      expect(_unreadDots(), findsNWidgets(4));

      await tester.tap(find.byTooltip('Mark all as read'));
      await _settle(tester);
      expect(_unreadDots(), findsNothing);

      tester.state<NavigatorState>(find.byType(Navigator).first).pop();
      await _settle(tester);
      expect(find.byType(StudentHomeScreen), findsOneWidget);
      expect(find.byKey(const ValueKey('notification-badge')), findsNothing);
    });

    testWidgets('demo trainer: attendance reminder for FL7 opens Attendance Marking', (tester) async {
      await tester.binding.setSurfaceSize(const Size(360, 1400));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await AuthService().signIn(email: MockBackend.demoTrainerEmail, password: MockBackend.demoTrainerPassword);

      await tester.pumpWidget(_testApp(const TrainerHomeScreen()));
      await _settle(tester, 25);
      expect(find.byKey(const ValueKey('notification-badge')), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('notification-bell')));
      await _settle(tester);

      // FL7 runs Mon/Wed/Fri and has no attendance this week, so Monday (at
      // least) is always flagged.
      final reminder = find.textContaining(RegExp(r'^(Mark attendance for FL7 today|Attendance not marked for FL7)$'));
      expect(reminder, findsWidgets);
      expect(find.text('Schedule update'), findsOneWidget); // FL7-targeted
      expect(find.text('Frontend capstone brief'), findsOneWidget); // FL7's track
      expect(find.text('DA3 kickoff'), findsNothing); // Marie's cohort
      expect(find.text('Earlier').evaluate().isNotEmpty || find.text('Today').evaluate().isNotEmpty, isTrue);

      await tester.tap(reminder.first);
      await _settle(tester);
      expect(find.text('ATTENDANCE cohort-fl7'), findsOneWidget);
    });
  });
}
