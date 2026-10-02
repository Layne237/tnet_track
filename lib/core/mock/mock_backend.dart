import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';

import '../constants/app_constants.dart';

/// In-memory Firebase stand-ins used whenever no real Firebase project is
/// configured (see `main.dart`'s `Firebase.initializeApp()` guard).
/// [FirestoreService] and [FirebaseAuthService] fall back to these
/// singletons instead of the real SDK, so every screen — sign up, browse,
/// apply, dashboards — is fully clickable end-to-end without a backend.
///
/// Demo logins — one per [UserRole] (see `lib/shared/models/user_role.dart`)
/// so every role can be manually clicked through on a real device, plus a
/// couple of accounts whose whole point is covering states the two
/// original accounts can't show:
/// - [demoStudentEmail] / [demoStudentPassword], seeded with an active
///   cohort and partial progress so the student dashboard has something to
///   show immediately. Signing up fresh instead starts a new, unenrolled
///   student, exercising the "no active training yet" / browse / apply path.
/// - [demoTrainerEmail] / [demoTrainerPassword], seeded as the lead trainer
///   of the same active cohort (FL7), so the Trainer flow has an assigned
///   cohort to show immediately too.
/// - [demoStaffEmail] / [demoStaffPassword], role `staff`. No dedicated
///   profile collection (staff/admin only have a `users/{uid}` doc, unlike
///   students/trainers) — seeded with a few pending `applications` so the
///   (not yet built) applications inbox has something to review once built.
/// - [demoAdminEmail] / [demoAdminPassword], role `superAdmin`. No specific
///   seed data yet beyond what's already here — Admin screens aren't built.
/// - [demoStudent2Email] / [demoStudent2Password], role `student` but
///   deliberately sparse (no `currentCohortId`, no certificate, no
///   attendance) — this account's whole purpose is exercising the Student
///   flow's empty states, which [demoStudentEmail] can't show.
/// - [demoAlumniEmail] / [demoAlumniPassword], role `alumni` — shares the
///   Student flow's screens/providers but with `EnrollmentStatus.alumni`
///   (a distinct `StatusBadge` on Student Profile) and no active cohort
///   (graduated), with an unlocked certificate already on hand.
class MockBackend {
  MockBackend._();

  static const demoStudentEmail = 'student@thenet.cm';
  static const demoStudentPassword = 'password123';
  static const _demoStudentUid = 'demo-student';

  static const demoTrainerEmail = 'trainer@thenet.cm';
  static const demoTrainerPassword = 'password123';
  // Matches the trainer id already assigned as FL7's trainer in `_seed()`
  // below, so this login's cohorts resolve without any extra wiring.
  static const _demoTrainerUid = 'trainer-jp';

  static const demoStaffEmail = 'staff@thenet.cm';
  static const demoStaffPassword = 'password123';
  static const _demoStaffUid = 'demo-staff';

  static const demoAdminEmail = 'admin@thenet.cm';
  static const demoAdminPassword = 'password123';
  static const _demoAdminUid = 'demo-admin';

  static const demoStudent2Email = 'student2@thenet.cm';
  static const demoStudent2Password = 'password123';
  static const _demoStudent2Uid = 'demo-student-2';

  static const demoAlumniEmail = 'alumni@thenet.cm';
  static const demoAlumniPassword = 'password123';
  static const _demoAlumniUid = 'demo-alumni';

  static final FakeFirebaseFirestore firestore = FakeFirebaseFirestore();

  static final CredentialCheckingMockAuth auth = CredentialCheckingMockAuth(
    mockUser: MockUser(
      uid: _demoStudentUid,
      email: demoStudentEmail,
      displayName: 'Aïcha Mballa',
    ),
  )
    ..registerPassword(demoStudentEmail, demoStudentPassword)
    ..registerDemoAccount(
      MockUser(uid: _demoTrainerUid, email: demoTrainerEmail, displayName: 'Jean-Paul Ateba'),
      demoTrainerPassword,
    )
    ..registerDemoAccount(
      MockUser(uid: _demoStaffUid, email: demoStaffEmail, displayName: 'Brice Fotso'),
      demoStaffPassword,
    )
    ..registerDemoAccount(
      MockUser(uid: _demoAdminUid, email: demoAdminEmail, displayName: 'Carine Mani'),
      demoAdminPassword,
    )
    ..registerDemoAccount(
      MockUser(uid: _demoStudent2Uid, email: demoStudent2Email, displayName: 'Hervé Nkoulou'),
      demoStudent2Password,
    )
    ..registerDemoAccount(
      MockUser(uid: _demoAlumniUid, email: demoAlumniEmail, displayName: 'Sandrine Eyenga'),
      demoAlumniPassword,
    );

  static bool _seeded = false;

  /// Seeds [firestore] with demo trainings/cohorts/trainers/etc. Safe to
  /// call more than once — only seeds on the first call.
  static Future<void> seedIfNeeded() async {
    if (_seeded) return;
    _seeded = true;
    await _seed();
  }

  static Future<void> _seed() async {
    final now = DateTime.now();

    const frontendId = 'training-frontend';
    const dataId = 'training-data';
    // Matches the demo trainer login's uid (see [_demoTrainerUid]) so that
    // account's cohorts resolve without any extra wiring here.
    const trainerFrontendId = _demoTrainerUid;
    const trainerDataId = 'trainer-marie';
    const cohortFl7Id = 'cohort-fl7';
    const cohortDa3Id = 'cohort-da3';

    await firestore.collection(AppConstants.trainingsCollection).doc(frontendId).set({
      'title': 'Frontend Development',
      'description':
          'Build modern, responsive websites and web apps from scratch using HTML, CSS, JavaScript, and a component-based framework.',
      'category': 'Web Development',
      'durationWeeks': 12,
      'prerequisites': ['Baccalauréat / A-Level', 'Basic computer literacy'],
      'curriculum': [
        {
          'order': 1,
          'title': 'HTML & CSS Foundations',
          'description': 'Semantic markup, layout, and responsive styling.',
        },
        {
          'order': 2,
          'title': 'JavaScript Essentials',
          'description': 'Core language, DOM manipulation, and async basics.',
        },
        {
          'order': 3,
          'title': 'Responsive & Accessible UI',
          'description': 'Flexbox, grid, and accessibility fundamentals.',
        },
        {
          'order': 4,
          'title': 'State Management with Riverpod',
          'description': 'Component state, providers, and app architecture.',
        },
      ],
      'imageUrl': null,
      'isPublished': true,
      'createdAt': Timestamp.fromDate(now.subtract(const Duration(days: 120))),
    });

    await firestore.collection(AppConstants.trainingsCollection).doc(dataId).set({
      'title': 'Data Analysis',
      'description': 'Learn to clean, query, and visualize real-world data to support business decisions.',
      'category': 'Data',
      'durationWeeks': 10,
      'prerequisites': ['Basic computer literacy'],
      'curriculum': [
        {'order': 1, 'title': 'Spreadsheets & Excel', 'description': 'Formulas, pivot tables, and charting.'},
        {'order': 2, 'title': 'SQL Fundamentals', 'description': 'Querying and joining relational data.'},
        {'order': 3, 'title': 'Data Visualization', 'description': 'Telling stories with dashboards.'},
      ],
      'imageUrl': null,
      'isPublished': true,
      'createdAt': Timestamp.fromDate(now.subtract(const Duration(days: 90))),
    });

    await firestore.collection(AppConstants.trainersCollection).doc(trainerFrontendId).set({
      'name': 'Jean-Paul Ateba',
      'email': 'jp.ateba@thenet.cm',
      'phone': '+237 677 12 34 56',
      'bio': 'Lead frontend trainer with 6 years building for the web.',
      'profilePhotoUrl': null,
      'specializations': ['Frontend', 'UI/UX'],
      'assignedCohortIds': [cohortFl7Id],
      'isLeadTrainer': true,
      'createdAt': Timestamp.fromDate(now.subtract(const Duration(days: 300))),
    });

    await firestore.collection(AppConstants.trainersCollection).doc(trainerDataId).set({
      'name': 'Marie Ngo',
      'email': 'marie.ngo@thenet.cm',
      'phone': '+237 690 22 33 44',
      'bio': 'Data analyst turned trainer.',
      'profilePhotoUrl': null,
      'specializations': ['Data Analysis'],
      'assignedCohortIds': [cohortDa3Id],
      'isLeadTrainer': false,
      'createdAt': Timestamp.fromDate(now.subtract(const Duration(days: 200))),
    });

    await firestore.collection(AppConstants.cohortsCollection).doc(cohortFl7Id).set({
      'name': 'FL7',
      'trainingId': frontendId,
      'trainerIds': [trainerFrontendId],
      'studentIds': [_demoStudentUid],
      'startDate': Timestamp.fromDate(now.subtract(const Duration(days: 42))),
      'endDate': Timestamp.fromDate(now.add(const Duration(days: 42))),
      'status': 'active',
      'maxCapacity': 20,
      'location': 'THE NET Campus, Douala',
      'schedule': 'Mon/Wed/Fri, 6-9pm',
      'createdAt': Timestamp.fromDate(now.subtract(const Duration(days: 50))),
    });

    await firestore.collection(AppConstants.cohortsCollection).doc(cohortDa3Id).set({
      'name': 'DA3',
      'trainingId': dataId,
      'trainerIds': [trainerDataId],
      'studentIds': <String>[],
      'startDate': Timestamp.fromDate(now.add(const Duration(days: 14))),
      'endDate': Timestamp.fromDate(now.add(const Duration(days: 84))),
      'status': 'upcoming',
      'maxCapacity': 15,
      'location': 'THE NET Campus, Douala',
      'schedule': 'Tue/Thu, 9am-12pm',
      'createdAt': Timestamp.fromDate(now.subtract(const Duration(days: 10))),
    });

    await firestore.collection(AppConstants.usersCollection).doc(_demoStudentUid).set({
      'email': demoStudentEmail,
      'fullName': 'Aïcha Mballa',
      'phone': '+237 655 66 77 88',
      'role': 'student',
    });

    await firestore.collection(AppConstants.usersCollection).doc(_demoTrainerUid).set({
      'email': demoTrainerEmail,
      'fullName': 'Jean-Paul Ateba',
      'phone': '+237 677 12 34 56',
      'role': 'trainer',
    });

    await firestore.collection(AppConstants.studentsCollection).doc(_demoStudentUid).set({
      'name': 'Aïcha Mballa',
      'email': demoStudentEmail,
      'phone': '+237 655 66 77 88',
      'enrolledTracks': [frontendId],
      'currentCohortId': cohortFl7Id,
      'profilePhotoUrl': null,
      'status': 'active',
      'gender': 'female',
      'dateOfBirth': null,
      'city': 'Douala',
      'highestEducation': 'Baccalauréat',
      'isEmployed': false,
      'employer': null,
      'createdAt': Timestamp.fromDate(now.subtract(const Duration(days: 45))),
    });

    // Attendance covering curriculum modules 1-2 of Frontend Development,
    // so the dashboard shows partial (not 0% or 100%) progress.
    for (final session in const [(order: 1, daysAgo: 35), (order: 2, daysAgo: 21)]) {
      await firestore.collection(AppConstants.attendanceCollection).add({
        'studentId': _demoStudentUid,
        'cohortId': cohortFl7Id,
        'sessionDate': Timestamp.fromDate(now.subtract(Duration(days: session.daysAgo))),
        'status': 'present',
        'markedByTrainerId': trainerFrontendId,
        'moduleId': '${session.order}',
        'notes': null,
        'createdAt': Timestamp.fromDate(now.subtract(Duration(days: session.daysAgo))),
      });
    }

    // Certificates for the demo student, one of each visual state the My
    // Certificate screen supports. Their cohort enrollment (FL7, still
    // "active") wouldn't realistically have an issued certificate yet —
    // these are purely to demo both card states from a single seeded user,
    // not a claim that FL7 itself is finished.
    await firestore.collection(AppConstants.certificatesCollection).add({
      'studentId': _demoStudentUid,
      'trainingId': frontendId,
      'cohortId': cohortFl7Id,
      'certificateNumber': 'TNT-2026-0114',
      'isUnlocked': true,
      'dateIssued': Timestamp.fromDate(now.subtract(const Duration(days: 5))),
      'pdfUrl': 'https://example.com/certificates/tnt-2026-0114.pdf',
      'qrCodeData': 'https://thenet.cm/verify/TNT-2026-0114',
      'createdAt': Timestamp.fromDate(now.subtract(const Duration(days: 5))),
    });
    await firestore.collection(AppConstants.certificatesCollection).add({
      'studentId': _demoStudentUid,
      'trainingId': dataId,
      'cohortId': cohortDa3Id,
      'certificateNumber': '',
      'isUnlocked': false,
      'dateIssued': null,
      'pdfUrl': null,
      'qrCodeData': null,
      'createdAt': Timestamp.fromDate(now.subtract(const Duration(days: 2))),
    });

    // Materials for Frontend Development, spread over modules 1-3 (module 4
    // is left empty on purpose so the grouped list skips it) plus one for
    // the Data track that the demo student must NOT see.
    const materials = [
      (trainingId: frontendId, order: 1, title: 'HTML & CSS Cheat Sheet', type: 'pdf', daysAgo: 38),
      (trainingId: frontendId, order: 1, title: 'MDN: HTML Basics', type: 'link', daysAgo: 37),
      (trainingId: frontendId, order: 2, title: 'JavaScript Essentials Slides', type: 'doc', daysAgo: 24),
      (trainingId: frontendId, order: 2, title: 'Recording: Async JavaScript', type: 'video', daysAgo: 22),
      (trainingId: frontendId, order: 3, title: 'Accessibility Checklist', type: 'pdf', daysAgo: 10),
      (trainingId: frontendId, order: 3, title: 'Starter project archive', type: 'other', daysAgo: 9),
      (trainingId: dataId, order: 1, title: 'Excel Formulas Reference', type: 'pdf', daysAgo: 3),
    ];
    for (final material in materials) {
      await firestore.collection(AppConstants.materialsCollection).add({
        'trainingId': material.trainingId,
        'moduleOrder': material.order,
        'title': material.title,
        'fileType': material.type,
        'fileUrl': 'https://example.com/materials/${material.title.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '-')}',
        'uploadedByTrainerId': material.trainingId == frontendId ? trainerFrontendId : trainerDataId,
        'uploadedAt': Timestamp.fromDate(now.subtract(Duration(days: material.daysAgo))),
      });
    }

    // Mix of broadcast and targeted announcements. The DA3 one targets a
    // cohort/track the demo student isn't in, so the feed must hide it.
    const announcements = [
      (
        title: 'Welcome to FL7!',
        message: 'Orientation starts Monday at 6pm in the main hall. Bring a valid ID.',
        hoursAgo: 48,
        cohortId: null,
        trainingId: null,
      ),
      (
        title: 'Schedule update',
        message: "This Friday's Frontend session moves to Room B due to maintenance.",
        hoursAgo: 26,
        cohortId: cohortFl7Id,
        trainingId: null,
      ),
      (
        title: 'New cohort: Data Analysis',
        message: 'Applications for DA3 are now open — spots are limited.',
        hoursAgo: 5,
        cohortId: null,
        trainingId: null,
      ),
      (
        title: 'Frontend capstone brief',
        message: 'The capstone project brief for all Frontend Development learners is now available.\n'
            'Teams of 2-3, presentations in the final week.',
        hoursAgo: 3,
        cohortId: null,
        trainingId: frontendId,
      ),
      (
        title: 'DA3 kickoff',
        message: 'DA3 learners: please bring a laptop to the first session.',
        hoursAgo: 1,
        cohortId: cohortDa3Id,
        trainingId: null,
      ),
    ];
    for (final announcement in announcements) {
      await firestore.collection(AppConstants.announcementsCollection).add({
        'title': announcement.title,
        'message': announcement.message,
        // Matches _demoStaffUid below, so the demo staff login "owns" these.
        'postedByStaffId': 'demo-staff',
        'postedByName': 'Staff Team',
        'cohortId': announcement.cohortId,
        'trainingId': announcement.trainingId,
        'postedAt': Timestamp.fromDate(now.subtract(Duration(hours: announcement.hoursAgo))),
      });
    }

    // users/{uid} docs for the remaining demo logins. Staff/admin have no
    // dedicated profile collection (only students/trainers do) — their
    // users doc is all they need.
    await firestore.collection(AppConstants.usersCollection).doc(_demoStaffUid).set({
      'email': demoStaffEmail,
      'fullName': 'Brice Fotso',
      'phone': '+237 651 22 33 44',
      'role': 'staff',
    });
    await firestore.collection(AppConstants.usersCollection).doc(_demoAdminUid).set({
      'email': demoAdminEmail,
      'fullName': 'Carine Mani',
      'phone': '+237 670 99 88 77',
      'role': 'superAdmin',
    });
    await firestore.collection(AppConstants.usersCollection).doc(_demoStudent2Uid).set({
      'email': demoStudent2Email,
      'fullName': 'Hervé Nkoulou',
      'phone': '+237 699 44 55 66',
      'role': 'student',
    });
    await firestore.collection(AppConstants.usersCollection).doc(_demoAlumniUid).set({
      'email': demoAlumniEmail,
      'fullName': 'Sandrine Eyenga',
      'phone': '+237 677 88 99 00',
      'role': 'alumni',
    });

    // Deliberately sparse: no enrolledTracks/currentCohortId/certificate, so
    // this account exercises the Student flow's "no active training yet" /
    // "no certificate" / "no materials" empty states that demoStudentEmail,
    // already mid-course, can't show.
    await firestore.collection(AppConstants.studentsCollection).doc(_demoStudent2Uid).set({
      'name': 'Hervé Nkoulou',
      'email': demoStudent2Email,
      'phone': '+237 699 44 55 66',
      'enrolledTracks': <String>[],
      'currentCohortId': null,
      'profilePhotoUrl': null,
      'status': 'active',
      'gender': 'male',
      'dateOfBirth': null,
      'city': null,
      'highestEducation': null,
      'isEmployed': null,
      'employer': null,
      'createdAt': Timestamp.fromDate(now.subtract(const Duration(days: 3))),
    });

    // Graduated: enrolledTracks has their finished track, no currentCohortId
    // (not in an active cohort anymore), status alumni, certificate issued.
    await firestore.collection(AppConstants.studentsCollection).doc(_demoAlumniUid).set({
      'name': 'Sandrine Eyenga',
      'email': demoAlumniEmail,
      'phone': '+237 677 88 99 00',
      'enrolledTracks': [frontendId],
      'currentCohortId': null,
      'profilePhotoUrl': null,
      'status': 'alumni',
      'gender': 'female',
      'dateOfBirth': null,
      'city': 'Douala',
      'highestEducation': 'Baccalauréat',
      'isEmployed': true,
      'employer': 'Afriland First Bank',
      'createdAt': Timestamp.fromDate(now.subtract(const Duration(days: 400))),
    });
    await firestore.collection(AppConstants.certificatesCollection).add({
      'studentId': _demoAlumniUid,
      'trainingId': frontendId,
      'cohortId': cohortFl7Id,
      'certificateNumber': 'TNT-2025-0067',
      'isUnlocked': true,
      'dateIssued': Timestamp.fromDate(now.subtract(const Duration(days: 180))),
      'pdfUrl': 'https://example.com/certificates/tnt-2025-0067.pdf',
      'qrCodeData': 'https://thenet.cm/verify/TNT-2025-0067',
      'createdAt': Timestamp.fromDate(now.subtract(const Duration(days: 180))),
    });

    // A handful of pending applications across both tracks, for the staff
    // applications inbox (not built yet) to have something to review once
    // it is. Not tied to demoStaffUid — applications are reviewed by
    // whichever staff member picks them up, not pre-assigned.
    const applications = [
      (
        name: 'Fabrice Mbarga',
        email: 'fabrice.mbarga@example.cm',
        trainingId: 'training-frontend',
        cohortId: 'cohort-fl7',
        code: 'TNT-FL7-0051',
        daysAgo: 4,
        note: 'Switched careers from accounting; built a few sites with no-code tools and wants to go deeper.',
      ),
      (
        name: 'Larissa Ebodé',
        email: 'larissa.ebode@example.cm',
        trainingId: 'training-data',
        cohortId: 'cohort-da3',
        code: 'TNT-DA3-0012',
        daysAgo: 2,
        note: 'Works in logistics, wants to move into a data-focused role.',
      ),
      (
        name: 'Steve Talla',
        email: 'steve.talla@example.cm',
        trainingId: 'training-frontend',
        cohortId: null,
        code: 'TNT-FL-0052',
        daysAgo: 1,
        note: 'Recent graduate, no preferred cohort yet.',
      ),
    ];
    for (final application in applications) {
      await firestore.collection(AppConstants.applicationsCollection).add({
        'referenceCode': application.code,
        'applicantName': application.name,
        'email': application.email,
        'phone': '+237 690 00 00 00',
        'trainingId': application.trainingId,
        'preferredCohortId': application.cohortId,
        'status': 'submitted',
        'gender': null,
        'dateOfBirth': null,
        'city': null,
        'highestEducation': null,
        'motivationNote': application.note,
        'reviewedByStaffId': null,
        'reviewedAt': null,
        'submittedAt': Timestamp.fromDate(now.subtract(Duration(days: application.daysAgo))),
      });
    }
  }
}

/// Adds real multi-account email/password behavior on top of
/// [MockFirebaseAuth], which only ever signs in as its single configured
/// mock user regardless of the credentials given — fine for a one-user
/// smoke test, but wrong once more than one account exists (e.g. the
/// seeded demo student plus whoever signs up through the app): logging in
/// with a different email would otherwise silently sign in as whichever
/// account last authenticated instead of the one asked for.
class CredentialCheckingMockAuth extends MockFirebaseAuth {
  CredentialCheckingMockAuth({required MockUser mockUser}) : super(mockUser: mockUser) {
    _usersByEmail[mockUser.email!] = mockUser;
  }

  final Map<String, String> _passwords = {};
  final Map<String, MockUser> _usersByEmail = {};

  void registerPassword(String email, String password) {
    _passwords[email] = password;
  }

  /// Registers an additional demo account beyond the constructor's initial
  /// `mockUser`, so signing in with its email resolves to its own identity
  /// (see [signInWithEmailAndPassword]) instead of silently staying signed
  /// in as whichever account authenticated last — [registerPassword] alone
  /// isn't enough for a second account, since it doesn't add to
  /// [_usersByEmail].
  void registerDemoAccount(MockUser user, String password) {
    _usersByEmail[user.email!] = user;
    _passwords[user.email!] = password;
  }

  @override
  Future<UserCredential> signInWithEmailAndPassword({
    required String email,
    required String password,
  }) async {
    if (_passwords[email] != password) {
      throw FirebaseAuthException(code: 'invalid-credential', message: 'Invalid email or password.');
    }
    final user = _usersByEmail[email];
    if (user != null) {
      mockUser = user;
    }
    return super.signInWithEmailAndPassword(email: email, password: password);
  }

  @override
  Future<UserCredential> createUserWithEmailAndPassword({
    required String email,
    required String password,
  }) async {
    if (_passwords.containsKey(email)) {
      throw FirebaseAuthException(code: 'email-already-in-use', message: 'An account already exists for that email.');
    }
    final newUser = MockUser(uid: 'mock-${DateTime.now().microsecondsSinceEpoch}', email: email);
    _passwords[email] = password;
    _usersByEmail[email] = newUser;
    mockUser = newUser;
    // Route through the public sign-in surface (rather than super's own
    // create-user path, which would mint yet another MockUser with a
    // different uid) so the identity actually signed in is `newUser`.
    return signInWithCredential(null);
  }
}
