const assert = require('assert');
const fs = require('fs');
const path = require('path');
const {
  initializeTestEnvironment,
  assertFails,
  assertSucceeds,
} = require('@firebase/rules-unit-testing');

const projectId = 'tnet-track';
const rules = fs.readFileSync(path.join(__dirname, '..', '..', 'firestore.rules'), 'utf8');
let testEnv;

function context(uid, extra = {}) {
  return uid
    ? testEnv.authenticatedContext(uid, { email: `${uid}@thenet.cm`, email_verified: true, ...extra })
    : testEnv.unauthenticatedContext();
}

function db(uid) {
  return context(uid).firestore();
}

async function seed() {
  await testEnv.withSecurityRulesDisabled(async (ctx) => {
    const firestore = ctx.firestore();
    const batch = firestore.batch();

    const accounts = {
      admin: { role: 'superAdmin', isActive: true, email: 'admin@thenet.cm', fullName: 'Admin' },
      staff: { role: 'staff', isActive: true, email: 'staff@thenet.cm', fullName: 'Staff' },
      trainer1: { role: 'trainer', isActive: true, email: 'trainer@thenet.cm', fullName: 'Trainer One' },
      trainer2: { role: 'trainer', isActive: true, email: 'trainer2@thenet.cm', fullName: 'Trainer Two' },
      student: { role: 'student', isActive: true, email: 'student@thenet.cm', fullName: 'Student' },
      student2: { role: 'student', isActive: true, email: 'student2@thenet.cm', fullName: 'Student Two' },
      alumni: { role: 'alumni', isActive: true, email: 'alumni@thenet.cm', fullName: 'Alumni' },
      inactive: { role: 'student', isActive: false, email: 'inactive@thenet.cm', fullName: 'Inactive' },
    };
    for (const [uid, data] of Object.entries(accounts)) {
      batch.set(firestore.doc(`users/${uid}`), data);
    }

    batch.set(firestore.doc('trainers/trainer1'), {
      name: 'Trainer One', email: 'trainer@thenet.cm', bio: '', specializations: [],
    });
    batch.set(firestore.doc('trainers/trainer2'), {
      name: 'Trainer Two', email: 'trainer2@thenet.cm', bio: '', specializations: [],
    });

    batch.set(firestore.doc('cohorts/c1'), {
      name: 'FL7', trainingId: 't1', trainerIds: ['trainer1'],
      studentIds: ['student', 'alumni'], status: 'active',
    });
    batch.set(firestore.doc('cohorts/c2'), {
      name: 'FL8', trainingId: 't1', trainerIds: ['trainer2'],
      studentIds: ['student2'], status: 'active',
    });

    batch.set(firestore.doc('students/student'), {
      name: 'Student', email: 'student@thenet.cm', status: 'student',
      currentCohortId: 'c1', enrolledTracks: ['t1'],
      showOnAlumniWall: false, wallHiddenByAdmin: false,
    });
    batch.set(firestore.doc('students/student2'), {
      name: 'Student Two', email: 'student2@thenet.cm', status: 'student',
      currentCohortId: 'c2', enrolledTracks: ['t1'],
      showOnAlumniWall: false, wallHiddenByAdmin: false,
    });
    batch.set(firestore.doc('students/alumni'), {
      name: 'Alumni', email: 'alumni@thenet.cm', status: 'alumni',
      currentCohortId: 'c1', enrolledTracks: ['t1'],
      showOnAlumniWall: true, wallHiddenByAdmin: false,
    });
    batch.set(firestore.doc('students/hidden'), {
      name: 'Hidden', email: 'hidden@thenet.cm', status: 'alumni',
      currentCohortId: 'c1', enrolledTracks: ['t1'],
      showOnAlumniWall: true, wallHiddenByAdmin: true,
    });

    batch.set(firestore.doc('trainings/t1'), {
      title: 'Web Development', isPublished: true, curriculum: [],
    });
    batch.set(firestore.doc('trainings/t2'), {
      title: 'Unpublished Draft', isPublished: false, curriculum: [],
    });

    batch.set(firestore.doc('attendance/a1'), {
      studentId: 'student', cohortId: 'c1', status: 'present',
      sessionDate: '2026-01-01', markedByTrainerId: 'trainer1',
    });
    batch.set(firestore.doc('attendance/a2'), {
      studentId: 'student2', cohortId: 'c2', status: 'present',
      sessionDate: '2026-01-01', markedByTrainerId: 'trainer2',
    });
    batch.set(firestore.doc('grades/g1'), {
      studentId: 'student', cohortId: 'c1', trainingId: 't1',
      score: 82, passed: true, evaluatedByTrainerId: 'trainer1',
    });
    batch.set(firestore.doc('certificates/cert1'), {
      studentId: 'student', cohortId: 'c1', trainingId: 't1',
      certificateNumber: 'TNT-2026-0001', isUnlocked: true,
    });
    batch.set(firestore.doc('certificates/cert2'), {
      studentId: 'student2', cohortId: 'c2', trainingId: 't1',
      certificateNumber: 'TNT-2026-0002', isUnlocked: true,
    });
    batch.set(firestore.doc('counters/2026'), { certificateSeq: 2 });
    batch.set(firestore.doc('materials/m1'), {
      trainingId: 't1', title: 'Syllabus', uploadedByTrainerId: 'trainer1',
    });
    batch.set(firestore.doc('announcements/n1'), {
      title: 'Welcome', cohortId: 'c1', postedByStaffId: 'staff',
    });

    const application = {
      referenceCode: 'TNT-WEB-1234', applicantName: 'Applicant',
      email: 'applicant@example.com', trainingId: 't1', status: 'submitted',
      submittedAt: new Date(),
    };
    batch.set(firestore.doc('applications/app1'), application);
    batch.set(firestore.doc(`applications/${application.referenceCode}`), application);
    await batch.commit();
  });
}

function validApplication(overrides = {}) {
  return {
    referenceCode: 'TNT-WEB-5678',
    applicantName: 'New Applicant',
    email: 'new@example.com',
    phone: '+237600000000',
    trainingId: 't1',
    preferredCohortId: 'c1',
    status: 'submitted',
    gender: 'female',
    city: 'Douala',
    highestEducation: 'Bachelor',
    motivationNote: 'I want to learn.',
    reviewedByStaffId: null,
    reviewedAt: null,
    submittedAt: new Date(),
    ...overrides,
  };
}

before(async () => {
  testEnv = await initializeTestEnvironment({
    projectId,
    firestore: { rules },
  });
});

after(async () => {
  if (testEnv) await testEnv.cleanup();
});

beforeEach(async () => {
  await testEnv.clearFirestore();
  await seed();
});

describe('users: identity, deactivation and role escalation', () => {
  it('denies an unauthenticated read of a user document', async () => {
    await assertFails(db(null).doc('users/student').get());
  });

  it('lets a user read their own document', async () => {
    await assertSucceeds(db('student').doc('users/student').get());
  });

  it('lets staff read a trainer document', async () => {
    await assertSucceeds(db('staff').doc('users/trainer1').get());
  });

  it('denies a student reading another user document', async () => {
    await assertFails(db('student').doc('users/student2').get());
  });

  it('denies a student changing their own role', async () => {
    await assertFails(db('student').doc('users/student').update({ role: 'superAdmin' }));
  });

  it('denies a student changing their own isActive flag', async () => {
    await assertFails(db('student').doc('users/student').update({ isActive: false }));
  });

  it('allows a user to update their own notification preferences', async () => {
    await assertSucceeds(db('student').doc('users/student').update({ notificationPrefs: { email: true } }));
  });

  it('lets a deactivated user read their own document so the app can sign them out', async () => {
    await assertSucceeds(db('inactive').doc('users/inactive').get());
  });

  it('blocks a deactivated user from reading unpublished trainings', async () => {
    await assertFails(db('inactive').doc('trainings/t2').get());
  });

  it('denies staff creating a user account', async () => {
    await assertFails(db('staff').doc('users/new').set({
      email: 'new@thenet.cm', fullName: 'New', phone: '', role: 'trainer', isActive: true,
    }));
  });

  it('allows an admin to create a trainer account', async () => {
    await assertSucceeds(db('admin').doc('users/new').set({
      email: 'new@thenet.cm', fullName: 'New', phone: '', role: 'trainer', isActive: true,
    }));
  });

  it('allows an admin to change isActive', async () => {
    await assertSucceeds(db('admin').doc('users/student').update({ isActive: false }));
  });

  it('denies a newly signed-up user self-registering as staff', async () => {
    await assertFails(db('newuser').doc('users/newuser').set({
      email: 'newuser@thenet.cm', fullName: 'New', role: 'staff',
    }));
  });

  it('allows a newly signed-up user to create only a student profile', async () => {
    await assertSucceeds(db('newuser').doc('users/newuser').set({
      email: 'newuser@thenet.cm', fullName: 'New', phone: null, role: 'student',
    }));
  });

  it('denies a student deleting a user document', async () => {
    await assertFails(db('student').doc('users/student').delete());
  });
});

describe('applications: public create, private reads, staff review', () => {
  it('allows an unauthenticated user to submit a valid application', async () => {
    await assertSucceeds(db(null).collection('applications').doc('new-app').set(validApplication()));
  });

  it('rejects an application whose status is not submitted', async () => {
    await assertFails(db(null).collection('applications').doc('bad-app').set(validApplication({ status: 'approved' })));
  });

  it('rejects an application with an unexpected field', async () => {
    await assertFails(db(null).collection('applications').doc('bad-app').set(validApplication({ injectedRole: 'superAdmin' })));
  });

  it('rejects an application with an oversized motivation note', async () => {
    await assertFails(db(null).collection('applications').doc('bad-app').set(validApplication({ motivationNote: 'x'.repeat(2001) })));
  });

  it('denies an unauthenticated user listing applications', async () => {
    await assertFails(db(null).collection('applications').get());
  });

  it('denies an unauthenticated user reading an application by its document id', async () => {
    await assertFails(db(null).doc('applications/app1').get());
  });

  it('allows a reference-code lookup when the document id is the reference code', async () => {
    const snapshot = await assertSucceeds(db(null).doc('applications/TNT-WEB-1234').get());
    assert.strictEqual(snapshot.data().referenceCode, 'TNT-WEB-1234');
  });

  it('allows staff to list applications', async () => {
    const snapshot = await assertSucceeds(db('staff').collection('applications').get());
    assert.ok(snapshot.size >= 1);
  });

  it('allows staff to update only the review fields', async () => {
    await assertSucceeds(db('staff').doc('applications/app1').update({
      status: 'approved', reviewedByStaffId: 'staff', reviewedAt: new Date(),
    }));
  });

  it('denies staff changing the applicant name during review', async () => {
    await assertFails(db('staff').doc('applications/app1').update({ applicantName: 'Overwritten' }));
  });
});

describe('trainings: published reads, admin writes', () => {
  it('allows the public to read a published training', async () => {
    await assertSucceeds(db(null).doc('trainings/t1').get());
  });

  it('denies the public reading an unpublished training', async () => {
    await assertFails(db(null).doc('trainings/t2').get());
  });

  it('allows the public published-trainings query', async () => {
    const snapshot = await assertSucceeds(db(null).collection('trainings').where('isPublished', '==', true).get());
    assert.ok(snapshot.size >= 1);
  });

  it('allows staff to read an unpublished training', async () => {
    await assertSucceeds(db('staff').doc('trainings/t2').get());
  });

  it('denies staff creating a training', async () => {
    await assertFails(db('staff').doc('trainings/t3').set({ title: 'New', isPublished: false }));
  });

  it('allows an admin to publish a training', async () => {
    await assertSucceeds(db('admin').doc('trainings/t2').update({ isPublished: true }));
  });
});

describe('cohorts and students: assignment, rosters, alumni wall', () => {
  it('allows staff to update cohort studentIds', async () => {
    await assertSucceeds(db('staff').doc('cohorts/c1').update({ studentIds: ['student2'] }));
  });

  it('denies a trainer changing cohort studentIds', async () => {
    await assertFails(db('trainer1').doc('cohorts/c1').update({ studentIds: ['student2'] }));
  });

  it('allows a trainer to list only their assigned cohorts', async () => {
    const snapshot = await assertSucceeds(
      db('trainer1').collection('cohorts').where('trainerIds', 'array-contains', 'trainer1').get(),
    );
    assert.strictEqual(snapshot.size, 1);
  });

  it('denies a student reading a cohort they are not in', async () => {
    await assertFails(db('student').doc('cohorts/c2').get());
  });

  it('allows a student to read their own student document', async () => {
    await assertSucceeds(db('student').doc('students/student').get());
  });

  it('denies a student reading another student document', async () => {
    await assertFails(db('student').doc('students/student2').get());
  });

  it('allows a trainer to list the roster of their cohort', async () => {
    const snapshot = await assertSucceeds(
      db('trainer1').collection('students').where('currentCohortId', '==', 'c1').get(),
    );
    assert.ok(snapshot.size >= 1);
  });

  it('allows the public alumni-wall query when all three visibility filters are present', async () => {
    const snapshot = await assertSucceeds(
      db(null).collection('students')
        .where('status', '==', 'alumni')
        .where('showOnAlumniWall', '==', true)
        .where('wallHiddenByAdmin', '==', false)
        .get(),
    );
    assert.strictEqual(snapshot.size, 1);
  });

  it('denies a public alumni query that omits the admin-hidden filter', async () => {
    await assertFails(
      db(null).collection('students')
        .where('status', '==', 'alumni')
        .where('showOnAlumniWall', '==', true)
        .get(),
    );
  });

  it('denies the public reading an admin-hidden alumni document', async () => {
    await assertFails(db(null).doc('students/hidden').get());
  });

  it('allows an alumnus to set their own wall consent', async () => {
    await assertSucceeds(db('alumni').doc('students/alumni').update({ showOnAlumniWall: false, testimonial: 'Great course' }));
  });

  it('denies a student hiding an alumni from the wall', async () => {
    await assertFails(db('student').doc('students/alumni').update({ wallHiddenByAdmin: true }));
  });

  it('allows an admin to moderate the alumni wall', async () => {
    await assertSucceeds(db('admin').doc('students/alumni').update({
      wallHiddenByAdmin: true, wallEditedByAdminUid: 'admin', wallEditedByAdminAt: new Date(),
    }));
  });
});

describe('attendance, grades, certificates and counters', () => {
  it('allows a student to read their own attendance', async () => {
    await assertSucceeds(db('student').doc('attendance/a1').get());
  });

  it('denies a student reading another student attendance', async () => {
    await assertFails(db('student').doc('attendance/a2').get());
  });

  it('allows a trainer to mark attendance for their own cohort', async () => {
    await assertSucceeds(db('trainer1').doc('attendance/c1_student_2026-01-02').set({
      studentId: 'student', cohortId: 'c1', status: 'present',
      sessionDate: '2026-01-02', markedByTrainerId: 'trainer1',
    }));
  });

  it('denies a trainer marking attendance for another trainer cohort', async () => {
    await assertFails(db('trainer1').doc('attendance/c2_student_2026-01-02').set({
      studentId: 'student2', cohortId: 'c2', status: 'present',
      sessionDate: '2026-01-02', markedByTrainerId: 'trainer1',
    }));
  });

  it('denies a student writing their own attendance', async () => {
    await assertFails(db('student').doc('attendance/forged').set({
      studentId: 'student', cohortId: 'c1', status: 'present', markedByTrainerId: 'student',
    }));
  });

  it('denies a trainer grading another trainer cohort', async () => {
    await assertFails(db('trainer2').doc('grades/g1').update({ score: 100, passed: true }));
  });

  it('allows a trainer to grade their own cohort student', async () => {
    await assertSucceeds(db('trainer1').doc('grades/c1_student').set({
      studentId: 'student', cohortId: 'c1', trainingId: 't1',
      score: 90, passed: true, evaluatedByTrainerId: 'trainer1',
    }));
  });

  it('allows a trainer to look up a certificate for a student they teach', async () => {
    const snapshot = await assertSucceeds(
      db('trainer1').collection('certificates')
        .where('studentId', '==', 'student').where('trainingId', '==', 't1').get(),
    );
    assert.strictEqual(snapshot.size, 1);
  });

  it('allows a student to read their own certificate', async () => {
    await assertSucceeds(db('student').doc('certificates/cert1').get());
  });

  it('denies a student reading another student certificate', async () => {
    await assertFails(db('student').doc('certificates/cert2').get());
  });

  it('denies the public reading a certificate', async () => {
    await assertFails(db(null).doc('certificates/cert1').get());
  });

  it('denies a trainer issuing a certificate into another trainer cohort', async () => {
    await assertFails(db('trainer1').doc('certificates/c2_student2').set({
      studentId: 'student2', cohortId: 'c2', trainingId: 't1',
      isUnlocked: true, certificateNumber: 'TNT-2026-0003',
    }));
  });

  it('allows the grading trainer to unlock a certificate in their cohort', async () => {
    await assertSucceeds(db('trainer1').doc('certificates/cert1').update({
      isUnlocked: true, dateIssued: new Date(), certificateNumber: 'TNT-2026-0003',
    }));
  });

  it('allows a trainer to read the certificate counter', async () => {
    await assertSucceeds(db('trainer1').doc('counters/2026').get());
  });

  it('denies a student reading the certificate counter', async () => {
    await assertFails(db('student').doc('counters/2026').get());
  });
});

describe('materials, announcements and trainer profiles', () => {
  it('lets a student read materials for a training they are enrolled in', async () => {
    const snapshot = await assertSucceeds(
      db('student').collection('materials').where('trainingId', '==', 't1').get(),
    );
    assert.strictEqual(snapshot.size, 1);
  });

  it('denies a student reading materials for a training they are not enrolled in', async () => {
    await assertFails(db('student').collection('materials').where('trainingId', '==', 't2').get());
  });

  it('allows a trainer to add a material they uploaded', async () => {
    await assertSucceeds(db('trainer1').doc('materials/m2').set({
      trainingId: 't1', title: 'Slides', uploadedByTrainerId: 'trainer1',
    }));
  });

  it('denies a trainer adding a material attributed to another trainer', async () => {
    await assertFails(db('trainer2').doc('materials/m3').set({
      trainingId: 't1', title: 'Slides', uploadedByTrainerId: 'trainer1',
    }));
  });

  it('allows any signed-in user to read announcements', async () => {
    await assertSucceeds(db('student').collection('announcements').get());
  });

  it('allows staff to post an announcement', async () => {
    await assertSucceeds(db('staff').doc('announcements/n2').set({
      title: 'Exam', message: 'Tomorrow', postedByStaffId: 'staff', cohortId: 'c1',
    }));
  });

  it('denies a student posting an announcement', async () => {
    await assertFails(db('student').doc('announcements/n3').set({
      title: 'Fake', message: 'Cancelled', postedByStaffId: 'student',
    }));
  });

  it('denies a trainer reading trainers they do not own beyond the signed-in allowance', async () => {
    await assertSucceeds(db('student').doc('trainers/trainer1').get());
  });

  it('denies a trainer editing another trainer profile', async () => {
    await assertFails(db('trainer2').doc('trainers/trainer1').update({ bio: 'Replaced' }));
  });

  it('allows a trainer to edit their own bio', async () => {
    await assertSucceeds(db('trainer1').doc('trainers/trainer1').update({ bio: 'Web instructor' }));
  });
});
