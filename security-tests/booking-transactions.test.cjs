const {
  initializeTestEnvironment,
  assertSucceeds,
  assertFails,
} = require('@firebase/rules-unit-testing');

const {
  doc,
  getDoc,
  setDoc,
  updateDoc,
  writeBatch,
  runTransaction,
  serverTimestamp,
  Timestamp,
} = require('firebase/firestore');

const {
  before,
  beforeEach,
  after,
  test,
} = require('node:test');

const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');

// ==========================================
// CONFIGURATION
// ==========================================

const PROJECT_ID = 'demo-vrent-security';

const OWNER = 'test-owner';
const RENTER_A = 'test-renter-a';
const RENTER_B = 'test-renter-b';
const ADMIN = 'test-admin';

const ROOM = 'test-room';

const BOOKING_A = 'AAAAAAAAAAAAAAAAAAAA';
const BOOKING_B = 'BBBBBBBBBBBBBBBBBBBB';
const BOOKING_C = 'CCCCCCCCCCCCCCCCCCCC';

let env;

// ==========================================
// DATABASE HELPERS
// ==========================================

function database(uid, verified = true) {
  return env.authenticatedContext(uid, {
    email: `${uid}@example.com`,
    email_verified: verified,
  }).firestore();
}

function roomRef(db) {
  return doc(db, 'rooms', ROOM);
}

function bookingRef(db, bookingId) {
  return doc(
    db,
    'booking_requests',
    bookingId
  );
}

function lockRef(db, renterId) {
  return doc(
    db,
    'booking_locks',
    ROOM,
    'renters',
    renterId
  );
}

function today(offset = 0) {
  const now = new Date(
    Date.now() + 8 * 60 * 60 * 1000
  );

  return Timestamp.fromDate(
    new Date(Date.UTC(
      now.getUTCFullYear(),
      now.getUTCMonth(),
      now.getUTCDate() + offset
    ))
  );
}

// ==========================================
// TEST FIXTURES
// ==========================================

function profile(uid, role) {
  return {
    uid,
    fullName: uid,
    email: `${uid}@example.com`,
    role,
    isVerified: role !== 'renter',
    isSuspended: false,
    createdAt: Timestamp.now(),
  };
}

function property() {
  return {
    title: 'VRent Test Boarding House',
    type: 'Private Room',
    location: 'Oroquieta City',
    city: 'Oroquieta City',
    barangay: 'Poblacion',
    nearSchool: '',
    landmark: '',
    distanceKm: 0,
    walkingMinutes: 0,
    genderPolicy: 'Mixed',
    utilitiesIncluded: 'Included',
    price: 3500,
    amenities: [],
    tags: [],
    slotsAvailable: 1,
    totalSlots: 1,
    availableFrom: '',
    minimumStayMonths: 1,
    ownerId: OWNER,
    ownerName: OWNER,
    ownerVerified: true,
    description: 'Automated testing property.',
    rules: [],
    imageUrl: '',
    videoUrl: '',
    latitude: 0,
    longitude: 0,
    isPublished: true,
    isBranch: false,
    branchNumber: 1,
    mainPropertyId: ROOM,
    createdAt: Timestamp.now(),
    updatedAt: Timestamp.now(),
  };
}

function bookingData(renterId, overrides = {}) {
  return {
    roomId: ROOM,
    roomTitle: 'VRent Test Boarding House',
    roomType: 'Private Room',
    roomLocation: 'Oroquieta City',
    roomImageUrl: '',

    ownerId: OWNER,
    ownerName: OWNER,

    renterId,
    renterName: renterId,

    monthlyRent: 3500,
    moveInDate: today(),
    durationMonths: 6,

    message: 'Automated booking application.',
    status: 'pending',
    decisionReason: '',

    createdAt: serverTimestamp(),
    updatedAt: serverTimestamp(),

    approvedAt: null,
    activatedAt: null,
    completedAt: null,

    ...overrides,
  };
}

// ==========================================
// INITIALIZE EMULATOR
// ==========================================

before(async () => {
  env = await initializeTestEnvironment({
    projectId: PROJECT_ID,

    firestore: {
      host: '127.0.0.1',
      port: 8086,

      rules: fs.readFileSync(
        path.join(
          __dirname,
          '..',
          'firestore.rules'
        ),
        'utf8'
      ),
    },
  });
});

// Reset only the isolated testing database
// before each individual test.

beforeEach(async () => {
  await env.clearFirestore();

  await env.withSecurityRulesDisabled(
    async (context) => {
      const db = context.firestore();

      const users = [
        profile(OWNER, 'owner'),
        profile(RENTER_A, 'renter'),
        profile(RENTER_B, 'renter'),
        profile(ADMIN, 'admin'),
      ];

      for (const user of users) {
        await setDoc(
          doc(db, 'users', user.uid),
          user
        );
      }

      await setDoc(
        roomRef(db),
        property()
      );
    }
  );
});

after(async () => {
  if (env) {
    await env.clearFirestore();
    await env.cleanup();
  }
});

// ==========================================
// BOOKING OPERATIONS
// ==========================================

async function submitBooking(
  renterId,
  bookingId,
  overrides = {}
) {
  const db = database(renterId);

  const batch = writeBatch(db);

  batch.set(
    bookingRef(db, bookingId),
    bookingData(renterId, overrides)
  );

  batch.set(
    lockRef(db, renterId),
    {
      bookingId,
      roomId: ROOM,
      renterId,
      createdAt: serverTimestamp(),
    }
  );

  return batch.commit();
}

async function approveBooking(bookingId) {
  const db = database(OWNER);

  return runTransaction(db, async (tx) => {
    const booking = await tx.get(
      bookingRef(db, bookingId)
    );

    const room = await tx.get(
      roomRef(db)
    );

    if (!booking.exists()) {
      throw new Error('Booking not found.');
    }

    if (booking.data().status !== 'pending') {
      throw new Error('Booking is not pending.');
    }

    if (room.data().slotsAvailable <= 0) {
      throw new Error('No available slots.');
    }

    tx.update(
      bookingRef(db, bookingId),
      {
        status: 'approved',
        approvedAt: serverTimestamp(),
        updatedAt: serverTimestamp(),
      }
    );

    tx.update(
      roomRef(db),
      {
        slotsAvailable:
          room.data().slotsAvailable - 1,

        lastBookingId: bookingId,
        updatedAt: serverTimestamp(),
      }
    );
  });
}

async function activateBooking(bookingId) {
  const db = database(OWNER);

  return updateDoc(
    bookingRef(db, bookingId),
    {
      status: 'active',
      activatedAt: serverTimestamp(),
      updatedAt: serverTimestamp(),
    }
  );
}

async function completeBooking(
  renterId,
  bookingId
) {
  const db = database(OWNER);

  return runTransaction(db, async (tx) => {
    const booking = await tx.get(
      bookingRef(db, bookingId)
    );

    const room = await tx.get(
      roomRef(db)
    );

    if (booking.data().status !== 'active') {
      throw new Error('Tenancy is not active.');
    }

    tx.update(
      bookingRef(db, bookingId),
      {
        status: 'completed',
        completedAt: serverTimestamp(),
        updatedAt: serverTimestamp(),
      }
    );

    tx.update(
      roomRef(db),
      {
        slotsAvailable:
          room.data().slotsAvailable + 1,

        lastBookingId: bookingId,
        updatedAt: serverTimestamp(),
      }
    );

    tx.delete(
      lockRef(db, renterId)
    );
  });
}

async function cancelBooking(
  renterId,
  bookingId
) {
  const db = database(renterId);

  const batch = writeBatch(db);

  batch.update(
    bookingRef(db, bookingId),
    {
      status: 'cancelled',
      updatedAt: serverTimestamp(),
    }
  );

  batch.delete(
    lockRef(db, renterId)
  );

  return batch.commit();
}

async function rejectBooking(
  renterId,
  bookingId
) {
  const db = database(OWNER);

  const batch = writeBatch(db);

  batch.update(
    bookingRef(db, bookingId),
    {
      status: 'rejected',
      decisionReason:
        'Application requirements not satisfied.',

      updatedAt: serverTimestamp(),
    }
  );

  batch.delete(
    lockRef(db, renterId)
  );

  return batch.commit();
}

// ==========================================
// ASSERTION HELPERS
// ==========================================

async function expectSlots(expected) {
  const db = database(ADMIN);

  const snapshot = await getDoc(
    roomRef(db)
  );

  assert.equal(
    snapshot.data().slotsAvailable,
    expected
  );
}

async function expectStatus(
  bookingId,
  expected
) {
  const db = database(ADMIN);

  const snapshot = await getDoc(
    bookingRef(db, bookingId)
  );

  assert.equal(
    snapshot.data().status,
    expected
  );
}

async function expectLock(
  renterId,
  expected
) {
  const db = database(ADMIN);

  const snapshot = await getDoc(
    lockRef(db, renterId)
  );

  assert.equal(
    snapshot.exists(),
    expected
  );
}

// ==========================================
// TEST 01: VALID APPLICATION
// ==========================================

test('Verified owner can create property draft', async () => {
  const db = database(OWNER);

  await assertSucceeds(
    setDoc(
      doc(db, 'rooms', 'test-draft-room'),
      {
        ...property(),
        isPublished: false,
        isRestricted: false,
        createdAt: serverTimestamp(),
        updatedAt: serverTimestamp(),
      }
    )
  );
});

test('Valid booking creates application and lock', async () => {
  await assertSucceeds(
    submitBooking(RENTER_A, BOOKING_A)
  );

  await expectStatus(BOOKING_A, 'pending');
  await expectLock(RENTER_A, true);
  await expectSlots(1);
});

// ==========================================
// TEST 02: DUPLICATE APPLICATION
// ==========================================

test('Duplicate open application is blocked', async () => {
  await assertSucceeds(
    submitBooking(RENTER_A, BOOKING_A)
  );

  await assertFails(
    submitBooking(RENTER_A, BOOKING_B)
  );

  await expectSlots(1);
});

// ==========================================
// TEST 03: MISSING BOOKING LOCK
// ==========================================

test('Booking without lock is blocked', async () => {
  const db = database(RENTER_A);

  await assertFails(
    setDoc(
      bookingRef(db, BOOKING_A),
      bookingData(RENTER_A)
    )
  );
});

// ==========================================
// TEST 04: FORGED RENTAL PRICE
// ==========================================

test('Forged rental price is blocked', async () => {
  await assertFails(
    submitBooking(
      RENTER_A,
      BOOKING_A,
      {
        monthlyRent: 1,
      }
    )
  );
});

// ==========================================
// TEST 05: FORGED OWNER
// ==========================================

test('Forged owner identity is blocked', async () => {
  await assertFails(
    submitBooking(
      RENTER_A,
      BOOKING_A,
      {
        ownerId: RENTER_B,
      }
    )
  );
});

// ==========================================
// TEST 06: INVALID MOVE-IN DATE
// ==========================================

test('Past move-in date is blocked', async () => {
  await assertFails(
    submitBooking(
      RENTER_A,
      BOOKING_A,
      {
        moveInDate: today(-1),
      }
    )
  );
});

// ==========================================
// TEST 07: INVALID DURATION
// ==========================================

test('Invalid rental duration is blocked', async () => {
  await assertFails(
    submitBooking(
      RENTER_A,
      BOOKING_A,
      {
        durationMonths: 0,
      }
    )
  );
});

// ==========================================
// TEST 08: APPROVAL
// ==========================================

test('Approval reserves exactly one slot', async () => {
  await submitBooking(
    RENTER_A,
    BOOKING_A
  );

  await assertSucceeds(
    approveBooking(BOOKING_A)
  );

  await expectStatus(BOOKING_A, 'approved');
  await expectSlots(0);
  await expectLock(RENTER_A, true);
});

// ==========================================
// TEST 09: CANCELLATION
// ==========================================

test('Cancellation releases booking lock', async () => {
  await submitBooking(
    RENTER_A,
    BOOKING_A
  );

  await assertSucceeds(
    cancelBooking(RENTER_A, BOOKING_A)
  );

  await expectStatus(BOOKING_A, 'cancelled');
  await expectLock(RENTER_A, false);
  await expectSlots(1);
});

// ==========================================
// TEST 10: REJECTION
// ==========================================

test('Rejection releases booking lock', async () => {
  await submitBooking(
    RENTER_A,
    BOOKING_A
  );

  await assertSucceeds(
    rejectBooking(RENTER_A, BOOKING_A)
  );

  await expectStatus(BOOKING_A, 'rejected');
  await expectLock(RENTER_A, false);
  await expectSlots(1);
});

// ==========================================
// TEST 11: REAPPLICATION
// ==========================================

test('Renter can reapply after cancellation', async () => {
  await submitBooking(
    RENTER_A,
    BOOKING_A
  );

  await cancelBooking(
    RENTER_A,
    BOOKING_A
  );

  await assertSucceeds(
    submitBooking(
      RENTER_A,
      BOOKING_C
    )
  );

  await expectStatus(BOOKING_C, 'pending');
  await expectLock(RENTER_A, true);
});

// ==========================================
// TEST 12: ACTIVATION
// ==========================================

test('Move-in activation does not deduct another slot', async () => {
  await submitBooking(
    RENTER_A,
    BOOKING_A
  );

  await approveBooking(BOOKING_A);

  await assertSucceeds(
    activateBooking(BOOKING_A)
  );

  await expectStatus(BOOKING_A, 'active');
  await expectSlots(0);
  await expectLock(RENTER_A, true);
});

// ==========================================
// TEST 13: EARLY ACTIVATION
// ==========================================

test('Activation before move-in date is blocked', async () => {
  await submitBooking(
    RENTER_A,
    BOOKING_A,
    {
      moveInDate: today(5),
    }
  );

  await approveBooking(BOOKING_A);

  await assertFails(
    activateBooking(BOOKING_A)
  );

  await expectStatus(BOOKING_A, 'approved');
  await expectSlots(0);
});

// ==========================================
// TEST 14: COMPLETION
// ==========================================

test('Completion restores exactly one slot', async () => {
  await submitBooking(
    RENTER_A,
    BOOKING_A
  );

  await approveBooking(BOOKING_A);

  await activateBooking(BOOKING_A);

  await assertSucceeds(
    completeBooking(
      RENTER_A,
      BOOKING_A
    )
  );

  await expectStatus(BOOKING_A, 'completed');
  await expectSlots(1);
  await expectLock(RENTER_A, false);
});

// ==========================================
// TEST 15: REPEATED COMPLETION
// ==========================================

test('Repeated completion cannot restore extra slots', async () => {
  await submitBooking(
    RENTER_A,
    BOOKING_A
  );

  await approveBooking(BOOKING_A);

  await activateBooking(BOOKING_A);

  await completeBooking(
    RENTER_A,
    BOOKING_A
  );

  await assert.rejects(
    completeBooking(
      RENTER_A,
      BOOKING_A
    ),
    /Tenancy is not active/
  );

  await expectSlots(1);
});

// ==========================================
// TEST 16: DIRECT CAPACITY MODIFICATION
// ==========================================

test('Owner cannot directly modify available slots', async () => {
  const db = database(OWNER);

  await assertFails(
    updateDoc(
      roomRef(db),
      {
        slotsAvailable: 0,
        updatedAt: serverTimestamp(),
      }
    )
  );

  await expectSlots(1);
});

// ==========================================
// TEST 17: DIRECT TOTAL CAPACITY MODIFICATION
// ==========================================

test('Owner cannot directly modify total capacity', async () => {
  const db = database(OWNER);

  await assertFails(
    updateDoc(
      roomRef(db),
      {
        totalSlots: 999,
        updatedAt: serverTimestamp(),
      }
    )
  );
});

// ==========================================
// TEST 18: NON-ATOMIC APPROVAL
// ==========================================

test('Approval without slot reservation is blocked', async () => {
  await submitBooking(
    RENTER_A,
    BOOKING_A
  );

  const db = database(OWNER);

  await assertFails(
    updateDoc(
      bookingRef(db, BOOKING_A),
      {
        status: 'approved',
        approvedAt: serverTimestamp(),
        updatedAt: serverTimestamp(),
      }
    )
  );

  await expectStatus(BOOKING_A, 'pending');
  await expectSlots(1);
});

// ==========================================
// TEST 19: CONCURRENT OVERBOOKING
// ==========================================

test('Concurrent approvals cannot overbook one slot', async () => {
  await submitBooking(
    RENTER_A,
    BOOKING_A
  );

  await submitBooking(
    RENTER_B,
    BOOKING_B
  );

  const results = await Promise.allSettled([
    approveBooking(BOOKING_A),
    approveBooking(BOOKING_B),
  ]);

  const successful = results.filter(
    result => result.status === 'fulfilled'
  );

  const unsuccessful = results.filter(
    result => result.status === 'rejected'
  );

  assert.equal(successful.length, 1);
  assert.equal(unsuccessful.length, 1);

  await expectSlots(0);

  const db = database(ADMIN);

  const first = await getDoc(
    bookingRef(db, BOOKING_A)
  );

  const second = await getDoc(
    bookingRef(db, BOOKING_B)
  );

  const statuses = [
    first.data().status,
    second.data().status,
  ];

  assert.equal(
    statuses.filter(
      status => status === 'approved'
    ).length,
    1
  );

  assert.equal(
    statuses.filter(
      status => status === 'pending'
    ).length,
    1
  );
});

// ==========================================
// TEST 20: SERVER-SIDE OVERBOOKING PROTECTION
// ==========================================

test('Firestore rejects forced overbooking', async () => {
  await submitBooking(
    RENTER_A,
    BOOKING_A
  );

  await submitBooking(
    RENTER_B,
    BOOKING_B
  );

  await approveBooking(BOOKING_A);

  const db = database(OWNER);

  const batch = writeBatch(db);

  batch.update(
    bookingRef(db, BOOKING_B),
    {
      status: 'approved',
      approvedAt: serverTimestamp(),
      updatedAt: serverTimestamp(),
    }
  );

  batch.update(
    roomRef(db),
    {
      slotsAvailable: -1,
      lastBookingId: BOOKING_B,
      updatedAt: serverTimestamp(),
    }
  );

  await assertFails(batch.commit());

  await expectSlots(0);
  await expectStatus(BOOKING_B, 'pending');
});