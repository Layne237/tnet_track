import 'dart:convert';
import 'dart:io';

import 'package:tnet_track/core/constants/app_constants.dart';

const String projectId = 'tnet-track';
const String webApiKey = 'AIzaSyAxJbaLgt6wdInZCkvQ-xcQdylWIm8-yMo';
final DateTime seedNow = DateTime.utc(2026, 11, 23, 12);

const Map<String, String> demoAccounts = {
  'admin@thenet.cm': 'Carine Mani',
  'staff@thenet.cm': 'Brice Fotso',
  'trainer@thenet.cm': 'Jean-Paul Ateba',
  'student@thenet.cm': 'Aïcha Mballa',
  'student2@thenet.cm': 'Hervé Nkoulou',
  'alumni@thenet.cm': 'Sandrine Eyenga',
};

typedef SeedDoc = ({String path, Map<String, Object?> data});

class ApiException implements Exception {
  ApiException(this.statusCode, this.body);

  final int statusCode;
  final Map<String, dynamic> body;

  String get code => (body['error']?['errors'] as List<dynamic>?)
          ?.map((e) => (e as Map<String, dynamic>)['message']?.toString() ?? '')
          .join(',') ??
      '';

  @override
  String toString() => 'HTTP $statusCode: ${jsonEncode(body)}';
}

Future<Map<String, dynamic>> requestJson(
  String method,
  String url,
  Map<String, Object?> body, {
  String? token,
}) async {
  final uri = Uri.parse(url);
  final client = HttpClient();
  try {
    final request = await client.openUrl(method, uri);
    request.headers.set('content-type', 'application/json; charset=utf-8');
    if (token != null) request.headers.set('authorization', 'Bearer $token');
    request.add(utf8.encode(jsonEncode(body)));
    final response = await request.close();
    final text = await response.transform(utf8.decoder).join();
    final decoded = text.isEmpty ? <String, dynamic>{} : jsonDecode(text) as Map<String, dynamic>;
    if (response.statusCode >= 400) {
      throw ApiException(response.statusCode, decoded);
    }
    return decoded;
  } finally {
    client.close();
  }
}

Future<String> ensureAuthUser(String email, String password) async {
  const base = 'https://identitytoolkit.googleapis.com/v1/accounts:';
  try {
    final created = await requestJson('POST', '${base}signUp?key=$webApiKey', {
      'email': email,
      'password': password,
      'returnSecureToken': true,
    });
    stdout.writeln('  auth created $email');
    return created['localId'] as String;
  } on ApiException catch (error) {
    if (!error.code.contains('EMAIL_EXISTS')) rethrow;
    final signedIn = await requestJson('POST', '${base}signInWithPassword?key=$webApiKey', {
      'email': email,
      'password': password,
      'returnSecureToken': true,
    });
    stdout.writeln('  auth exists $email');
    return signedIn['localId'] as String;
  }
}

Future<Map<String, String>> signIn(String email, String password) async {
  final result = await requestJson(
    'POST',
    'https://identitytoolkit.googleapis.com/v1/accounts:signInWithPassword?key=$webApiKey',
    {'email': email, 'password': password, 'returnSecureToken': true},
  );
  return {'uid': result['localId'] as String, 'token': result['idToken'] as String};
}

Object firestoreValue(Object? value) {
  if (value == null) return {'nullValue': null};
  if (value is String) return {'stringValue': value};
  if (value is bool) return {'booleanValue': value};
  if (value is int) return {'integerValue': value.toString()};
  if (value is double) return {'doubleValue': value};
  if (value is DateTime) return {'timestampValue': value.toUtc().toIso8601String()};
  if (value is List) {
    return {'arrayValue': {'values': value.map(firestoreValue).toList()}};
  }
  if (value is Map) {
    return {
      'mapValue': {
        'fields': value.map((key, item) => MapEntry(key.toString(), firestoreValue(item))),
      }
    };
  }
  throw ArgumentError('Unsupported Firestore value type: ${value.runtimeType}');
}

Future<Map<String, int>> commitDocs(String token, List<SeedDoc> docs) async {
  final counts = <String, int>{};
  const chunkSize = 400;
  for (var offset = 0; offset < docs.length; offset += chunkSize) {
    final chunk = docs.skip(offset).take(chunkSize).toList();
    final writes = chunk
        .map(
          (doc) => {
            'update': {
              'name': 'projects/$projectId/databases/(default)/documents/${doc.path}',
              'fields': doc.data.map((key, value) => MapEntry(key, firestoreValue(value))),
            }
          },
        )
        .toList();
    await requestJson(
      'POST',
      'https://firestore.googleapis.com/v1/projects/$projectId/databases/(default)/documents:commit',
      {'writes': writes},
      token: token,
    );
    for (final doc in chunk) {
      final collection = doc.path.split('/').first;
      counts[collection] = (counts[collection] ?? 0) + 1;
    }
  }
  return counts;
}

DateTime daysAgo(int days) => seedNow.subtract(Duration(days: days));
DateTime hoursAgo(int hours) => seedNow.subtract(Duration(hours: hours));

void main() async {
  final password = Platform.environment['TNET_ADMIN_PASSWORD'];
  if (password == null || password.isEmpty) {
    stderr.writeln('Set TNET_ADMIN_PASSWORD to the demo accounts password before running.');
    exit(2);
  }

  stdout.writeln('Ensuring Auth users...');
  final uids = <String, String>{};
  for (final email in demoAccounts.keys) {
    uids[email] = await ensureAuthUser(email, password);
  }
  uids.forEach((email, uid) => stdout.writeln('  $email = $uid'));

  final admin = await signIn('admin@thenet.cm', password);
  stdout.writeln('Signed in as admin (${admin['uid']}) for Firestore writes.');

  final staffUid = uids['staff@thenet.cm']!;
  final trainerUid = uids['trainer@thenet.cm']!;
  final studentUid = uids['student@thenet.cm']!;
  final student2Uid = uids['student2@thenet.cm']!;
  final alumniUid = uids['alumni@thenet.cm']!;

  const frontendId = 'training-frontend';
  const dataId = 'training-data';
  const marketingId = 'training-marketing';
  const cohortFl7Id = 'cohort-fl7';
  const cohortDa3Id = 'cohort-da3';
  const trainerDataId = 'trainer-marie';
  const histFrontendTrainerId = 'hist-trainer-fl';
  const histDataTrainerId = 'hist-trainer-da';
  const histMarketingTrainerId = 'hist-trainer-mk';

  final docs = <SeedDoc>[];

  void add(String collection, String id, Map<String, Object?> data) {
    docs.add((path: '$collection/$id', data: data));
  }

  void user(String uid, String email, String name, String role) {
    add(AppConstants.usersCollection, uid, {
      'email': email,
      'fullName': name,
      'phone': '+237 655 00 00 00',
      'role': role,
      'isActive': true,
      'createdAt': daysAgo(365),
    });
  }

  demoAccounts.forEach((email, name) {
    final role = email.startsWith('admin')
        ? 'superAdmin'
        : email.startsWith('staff')
            ? 'staff'
            : email.startsWith('trainer')
                ? 'trainer'
                : email.startsWith('alumni')
                    ? 'alumni'
                    : 'student';
    user(uids[email]!, email, name, role);
  });

  user(trainerDataId, 'marie.ngo@thenet.cm', 'Marie Ngo', 'trainer');
  user(histFrontendTrainerId, '$histFrontendTrainerId@thenet.cm', 'Didier Mengue', 'trainer');
  user(histDataTrainerId, '$histDataTrainerId@thenet.cm', 'Léa Fouda', 'trainer');
  user(histMarketingTrainerId, '$histMarketingTrainerId@thenet.cm', 'Paul Ngoh', 'trainer');

  add(AppConstants.trainersCollection, trainerUid, {
    'name': 'Jean-Paul Ateba',
    'email': 'jp.ateba@thenet.cm',
    'phone': '+237 677 12 34 56',
    'bio': 'Lead frontend trainer with 6 years building for the web.',
    'profilePhotoUrl': null,
    'specializations': ['Frontend', 'UI/UX'],
    'assignedCohortIds': [cohortFl7Id],
    'isLeadTrainer': true,
    'createdAt': daysAgo(300),
  });
  add(AppConstants.trainersCollection, trainerDataId, {
    'name': 'Marie Ngo',
    'email': 'marie.ngo@thenet.cm',
    'phone': '+237 690 22 33 44',
    'bio': 'Data analyst turned trainer.',
    'profilePhotoUrl': null,
    'specializations': ['Data Analysis'],
    'assignedCohortIds': [cohortDa3Id],
    'isLeadTrainer': false,
    'createdAt': daysAgo(200),
  });

  add(AppConstants.trainingsCollection, frontendId, {
    'title': 'Frontend Development',
    'description':
        'Build modern, responsive websites and web apps from scratch using HTML, CSS, JavaScript, and a component-based framework.',
    'category': 'Web Development',
    'durationWeeks': 12,
    'prerequisites': ['Baccalauréat / A-Level', 'Basic computer literacy'],
    'curriculum': [
      {'order': 1, 'title': 'HTML & CSS Foundations', 'description': 'Semantic markup, layout, and responsive styling.'},
      {'order': 2, 'title': 'JavaScript Essentials', 'description': 'Core language, DOM manipulation, and async basics.'},
      {'order': 3, 'title': 'Responsive & Accessible UI', 'description': 'Flexbox, grid, and accessibility fundamentals.'},
      {'order': 4, 'title': 'State Management with Riverpod', 'description': 'Component state, providers, and app architecture.'},
    ],
    'imageUrl': null,
    'isPublished': true,
    'createdAt': daysAgo(120),
  });
  add(AppConstants.trainingsCollection, dataId, {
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
    'createdAt': daysAgo(90),
  });
  add(AppConstants.trainingsCollection, marketingId, {
    'title': 'Digital Marketing',
    'description': 'Plan and run social, search, and content campaigns for a small business or brand.',
    'category': 'Marketing',
    'durationWeeks': 8,
    'prerequisites': ['Basic computer literacy'],
    'curriculum': [
      {'order': 1, 'title': 'Marketing Fundamentals', 'description': 'Audience, positioning, and channels.'},
      {'order': 2, 'title': 'Social & Content', 'description': 'Content calendars and organic growth.'},
      {'order': 3, 'title': 'Paid & Analytics', 'description': 'Ad campaigns and measuring results.'},
    ],
    'imageUrl': null,
    'isPublished': true,
    'createdAt': daysAgo(500),
  });

  add(AppConstants.cohortsCollection, cohortFl7Id, {
    'name': 'FL7',
    'trainingId': frontendId,
    'trainerIds': [trainerUid],
    'studentIds': [studentUid],
    'startDate': daysAgo(42),
    'endDate': seedNow.add(const Duration(days: 42)),
    'status': 'active',
    'maxCapacity': 20,
    'location': 'THE NET Campus, Douala',
    'schedule': 'Mon/Wed/Fri, 6-9pm',
    'createdAt': daysAgo(50),
  });
  add(AppConstants.cohortsCollection, cohortDa3Id, {
    'name': 'DA3',
    'trainingId': dataId,
    'trainerIds': [trainerDataId],
    'studentIds': <String>[],
    'startDate': seedNow.add(const Duration(days: 14)),
    'endDate': seedNow.add(const Duration(days: 84)),
    'status': 'upcoming',
    'maxCapacity': 15,
    'location': 'THE NET Campus, Douala',
    'schedule': 'Tue/Thu, 9am-12pm',
    'createdAt': daysAgo(10),
  });

  add(AppConstants.studentsCollection, studentUid, {
    'name': 'Aïcha Mballa',
    'email': 'student@thenet.cm',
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
    'createdAt': daysAgo(45),
  });
  add(AppConstants.studentsCollection, student2Uid, {
    'name': 'Hervé Nkoulou',
    'email': 'student2@thenet.cm',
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
    'createdAt': daysAgo(3),
  });
  add(AppConstants.studentsCollection, alumniUid, {
    'name': 'Sandrine Eyenga',
    'email': 'alumni@thenet.cm',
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
    'testimonial': null,
    'showOnAlumniWall': false,
    'wallHiddenByAdmin': false,
    'createdAt': daysAgo(400),
  });

  for (final session in [(1, 35), (2, 21)]) {
    add(AppConstants.attendanceCollection, '${cohortFl7Id}_${studentUid}_${session.$1}', {
      'studentId': studentUid,
      'cohortId': cohortFl7Id,
      'sessionDate': daysAgo(session.$2),
      'status': 'present',
      'markedByTrainerId': trainerUid,
      'moduleId': '${session.$1}',
      'notes': null,
      'createdAt': daysAgo(session.$2),
    });
  }

  add(AppConstants.gradesCollection, '${cohortFl7Id}_$studentUid', {
    'studentId': studentUid,
    'cohortId': cohortFl7Id,
    'trainingId': frontendId,
    'score': 86,
    'passed': true,
    'notes': null,
    'evaluatedByTrainerId': trainerUid,
    'evaluatedAt': daysAgo(6),
  });

  add(AppConstants.certificatesCollection, '${frontendId}_$studentUid', {
    'studentId': studentUid,
    'trainingId': frontendId,
    'cohortId': cohortFl7Id,
    'certificateNumber': 'TNT-2026-0115',
    'isUnlocked': true,
    'dateIssued': daysAgo(5),
    'pdfUrl': 'https://example.com/certificates/tnt-2026-0115.pdf',
    'qrCodeData': 'https://thenet.cm/verify/TNT-2026-0115',
    'createdAt': daysAgo(5),
  });
  add(AppConstants.certificatesCollection, '${frontendId}_$alumniUid', {
    'studentId': alumniUid,
    'trainingId': frontendId,
    'cohortId': cohortFl7Id,
    'certificateNumber': 'TNT-2025-0067',
    'isUnlocked': true,
    'dateIssued': daysAgo(180),
    'pdfUrl': 'https://example.com/certificates/tnt-2025-0067.pdf',
    'qrCodeData': 'https://thenet.cm/verify/TNT-2025-0067',
    'createdAt': daysAgo(180),
  });
  add(AppConstants.countersCollection, '2026', {'certificateSeq': 115});
  add(AppConstants.countersCollection, '2025', {'certificateSeq': 67});

  final materials = [
    (frontendId, 1, 'HTML & CSS Cheat Sheet', 'pdf', 38, trainerUid),
    (frontendId, 1, 'MDN: HTML Basics', 'link', 37, trainerUid),
    (frontendId, 2, 'JavaScript Essentials Slides', 'doc', 24, trainerUid),
    (frontendId, 2, 'Recording: Async JavaScript', 'video', 22, trainerUid),
    (frontendId, 3, 'Accessibility Checklist', 'pdf', 10, trainerUid),
    (frontendId, 3, 'Starter project archive', 'other', 9, trainerUid),
    (dataId, 1, 'Excel Formulas Reference', 'pdf', 3, trainerDataId),
  ];
  for (var i = 0; i < materials.length; i++) {
    final m = materials[i];
    add(AppConstants.materialsCollection, 'material-${i + 1}', {
      'trainingId': m.$1,
      'moduleOrder': m.$2,
      'title': m.$3,
      'fileType': m.$4,
      'fileUrl': 'https://example.com/materials/${m.$3.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '-')}',
      'uploadedByTrainerId': m.$6,
      'uploadedAt': daysAgo(m.$5),
    });
  }

  final announcements = [
    ('Welcome to FL7!', 'Orientation starts Monday at 6pm in the main hall. Bring a valid ID.', 48, null, null),
    ('Schedule update', "This Friday's Frontend session moves to Room B due to maintenance.", 26, cohortFl7Id, null),
    ('New cohort: Data Analysis', 'Applications for DA3 are now open — spots are limited.', 5, null, null),
    ('Frontend capstone brief', 'The capstone project brief for all Frontend Development learners is now available.', 3, null, frontendId),
    ('DA3 kickoff', 'DA3 learners: please bring a laptop to the first session.', 1, cohortDa3Id, null),
  ];
  for (var i = 0; i < announcements.length; i++) {
    final a = announcements[i];
    add(AppConstants.announcementsCollection, 'announcement-${i + 1}', {
      'title': a.$1,
      'message': a.$2,
      'postedByStaffId': staffUid,
      'postedByName': 'Staff Team',
      'cohortId': a.$4,
      'trainingId': a.$5,
      'postedAt': hoursAgo(a.$3),
    });
  }

  final applications = [
    ('TNT-FL7-0051', 'Fabrice Mbarga', frontendId, cohortFl7Id, 'submitted', 4),
    ('TNT-DA3-0012', 'Larissa Ebodé', dataId, cohortDa3Id, 'approved', 2),
    ('TNT-FL-0052', 'Steve Talla', frontendId, null, 'rejected', 1),
  ];
  for (final a in applications) {
    add(AppConstants.applicationsCollection, a.$1, {
      'referenceCode': a.$1,
      'applicantName': a.$2,
      'email': '${a.$1.toLowerCase()}@example.cm',
      'phone': '+237 690 00 00 00',
      'trainingId': a.$3,
      'preferredCohortId': a.$4,
      'status': a.$5,
      'gender': null,
      'dateOfBirth': null,
      'city': null,
      'highestEducation': null,
      'motivationNote': 'Demo application in ${a.$5} state.',
      'reviewedByStaffId': a.$5 == 'submitted' ? null : staffUid,
      'reviewedAt': a.$5 == 'submitted' ? null : daysAgo(1),
      'submittedAt': daysAgo(a.$6),
    });
  }

  final historicalTrainers = [
    (histFrontendTrainerId, 'Didier Mengue', 'Frontend'),
    (histDataTrainerId, 'Léa Fouda', 'Data Analysis'),
    (histMarketingTrainerId, 'Paul Ngoh', 'Digital Marketing'),
  ];
  for (var i = 0; i < historicalTrainers.length; i++) {
    final t = historicalTrainers[i];
    add(AppConstants.trainersCollection, t.$1, {
      'name': t.$2,
      'email': '${t.$1}@thenet.cm',
      'phone': '+237 6${90000000 + i}',
      'bio': null,
      'profilePhotoUrl': null,
      'specializations': [t.$3],
      'assignedCohortIds': <String>[],
      'isLeadTrainer': false,
      'createdAt': daysAgo(900),
    });
  }

  final historicalCohorts = [
    ('cohort-fl-2023', 'FL3', frontendId, histFrontendTrainerId, 2023, 4, 2),
    ('cohort-da-2023', 'DA1', dataId, histDataTrainerId, 2023, 3, 2),
    ('cohort-fl-2024', 'FL5', frontendId, histFrontendTrainerId, 2024, 3, 2),
    ('cohort-mk-2024', 'MK1', marketingId, histMarketingTrainerId, 2024, 1, 4),
    ('cohort-da-2025', 'DA2', dataId, histDataTrainerId, 2025, 5, 1),
    ('cohort-mk-2025', 'MK2', marketingId, histMarketingTrainerId, 2025, 4, 1),
  ];
  const firstNames = [
    'Paul', 'Sylvie', 'Armand', 'Clarisse', 'Junior', 'Ingrid', 'Florence',
    'Yannick', 'Patricia', 'Désiré', 'Chantal', 'Rodrigue', 'Nadège', 'Blaise', 'Odile', 'Serge',
  ];
  const lastNames = [
    'Biya', 'Fotso', 'Talla', 'Ebodé', 'Mbarga', 'Kamga', 'Owona',
    'Essomba', 'Njoya', 'Abena', 'Zang', 'Tchoupo',
  ];
  const wallStates = <int, Map<String, Object?>>{
    0: {
      'showOnAlumniWall': true,
      'wallHiddenByAdmin': false,
      'isEmployed': true,
      'employer': 'Orange Cameroun',
      'testimonial': 'THE NET took me from zero code to shipping a real product.',
    },
    11: {
      'showOnAlumniWall': false,
      'wallHiddenByAdmin': false,
      'isEmployed': true,
      'employer': 'Freelance web developer',
      'testimonial': 'Great trainers and a real community.',
    },
    6: {
      'showOnAlumniWall': true,
      'wallHiddenByAdmin': true,
      'isEmployed': true,
      'employer': 'MTN Cameroon',
      'testimonial': 'The SQL and dashboards module is exactly what I use every day.',
    },
    21: {
      'showOnAlumniWall': false,
      'wallHiddenByAdmin': false,
      'isEmployed': false,
      'employer': null,
      'testimonial': null,
    },
    16: {
      'showOnAlumniWall': true,
      'wallHiddenByAdmin': false,
      'isEmployed': true,
      'employer': 'Jumia',
      'testimonial': null,
    },
    27: {
      'showOnAlumniWall': true,
      'wallHiddenByAdmin': false,
      'isEmployed': true,
      'employer': 'Agence Kwatt Digital',
      'testimonial': 'I learned to run campaigns with real budgets, not just theory.',
    },
  };

  var seq = 0;
  for (final cohort in historicalCohorts) {
    final total = cohort.$6 + cohort.$7;
    final startDate = DateTime.utc(cohort.$5, 6, 1);
    final endDate = DateTime.utc(cohort.$5, 11, 30);
    final studentIds = <String>[];
    for (var i = 0; i < total; i++) {
      final index = seq++;
      final studentId = 'hist-student-$index';
      studentIds.add(studentId);
      final passed = i < cohort.$6;
      final name = '${firstNames[index % firstNames.length]} ${lastNames[index % lastNames.length]}';
      add(AppConstants.studentsCollection, studentId, {
        'name': name,
        'email': '$studentId@alumni.thenet.cm',
        'phone': '+237 6${10000000 + index}',
        'enrolledTracks': [cohort.$3],
        'currentCohortId': null,
        'profilePhotoUrl': null,
        'status': passed ? 'alumni' : 'droppedOut',
        'gender': null,
        'dateOfBirth': null,
        'city': null,
        'highestEducation': null,
        'isEmployed': null,
        'employer': null,
        'showOnAlumniWall': wallStates[index]?['showOnAlumniWall'] ?? false,
        'wallHiddenByAdmin': wallStates[index]?['wallHiddenByAdmin'] ?? false,
        'testimonial': wallStates[index]?['testimonial'],
        'createdAt': startDate,
      });
      add(AppConstants.gradesCollection, '${cohort.$1}_$studentId', {
        'studentId': studentId,
        'cohortId': cohort.$1,
        'trainingId': cohort.$3,
        'score': null,
        'passed': passed,
        'notes': null,
        'evaluatedByTrainerId': cohort.$4,
        'evaluatedAt': endDate,
      });
    }
    add(AppConstants.cohortsCollection, cohort.$1, {
      'name': cohort.$2,
      'trainingId': cohort.$3,
      'trainerIds': [cohort.$4],
      'studentIds': studentIds,
      'startDate': startDate,
      'endDate': endDate,
      'status': 'completed',
      'maxCapacity': total,
      'location': 'THE NET Campus, Douala',
      'schedule': null,
      'createdAt': startDate,
    });
  }

  stdout.writeln('Writing ${docs.length} documents with deterministic ids...');
  final counts = await commitDocs(admin['token']!, docs);
  final sorted = counts.keys.toList()..sort();
  for (final collection in sorted) {
    stdout.writeln('  $collection: ${counts[collection]}');
  }
  stdout.writeln('Seed complete. Re-running is safe: every document uses a fixed id.');
}
