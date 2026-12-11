const {
  initializeTestEnvironment,
  assertFails,
  assertSucceeds,
} = require('@firebase/rules-unit-testing');

const {
  doc,
  collection,
  getDoc,
  getDocs,
  setDoc,
  updateDoc,
  deleteDoc,
  query,
  where,
  Timestamp,
  serverTimestamp,
} = require('firebase/firestore');

const {
  before,
  after,
  test,
} = require('node:test');

const fs = require('node:fs');
const path = require('node:path');

// ==========================================
// TEST CONFIGURATION
// ==========================================

const PROJECT_ID = 'demo-vrent-security';

let env;

const renterId = 'test-renter';
const ownerId = 'test-owner';
const adminId = 'test-admin';
const superAdminId = 'test-super-admin';

const otherRenterId = 'test-other-renter';
const otherOwnerId = 'test-other-owner';

const suspendedAdminId = 'test-suspended-admin';

const bookingId = 'ABCDEFGHIJKLMNOPQRST';
const roomId = 'test-room';

// ==========================================
// TEST HELPERS
// ==========================================

function database(uid, verified = true) {
  return env.authenticatedContext(uid, {
    email: `${uid}@example.com`,
    email_verified: verified,
  }).firestore();
}

function profile(uid, role, suspended = false) {
  return {
    uid,
    fullName: uid,
    email: `${uid}@example.com`,
    role,
    isVerified: role !== 'renter',
    isSuspended: suspended,
    createdAt: Timestamp.now(),
  };
}

function bookingRef(db) {
  return doc(db, 'booking_requests', bookingId);
}

// ==========================================
// INITIALIZE TEST ENVIRONMENT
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

  await env.clearFirestore();

  await env.withSecurityRulesDisabled(
    async (context) => {
      const db = context.firestore();

      const users = [
        profile(renterId, 'renter'),
        profile(ownerId, 'owner'),
        profile(adminId, 'admin'),
        profile(superAdminId, 'super_admin'),
        profile(otherRenterId, 'renter'),
        profile(otherOwnerId, 'owner'),

        profile(
          suspendedAdminId,
          'admin',
          true
        ),
      ];

      for (const user of users) {
        await setDoc(
          doc(db, 'users', user.uid),
          user
        );
      }

      const now = Timestamp.now();

      const philippinesDate = new Date(
        Date.now() + 8 * 60 * 60 * 1000
      );

      const moveInDate = Timestamp.fromDate(
        new Date(
          Date.UTC(
            philippinesDate.getUTCFullYear(),
            philippinesDate.getUTCMonth(),
            philippinesDate.getUTCDate()
          )
        )
      );

      await setDoc(bookingRef(db), {
        roomId,

        roomTitle:
          'Security Test Boarding House',

        roomType: 'Private Room',

        roomLocation: 'Oroquieta City',

        roomImageUrl: '',

        ownerId,
        ownerName: ownerId,

        renterId,
        renterName: renterId,

        monthlyRent: 3500,

        moveInDate,

        durationMonths: 6,

        message: 'Test rental application.',

        status: 'pending',

        decisionReason: '',

        createdAt: now,

        updatedAt: now,

        approvedAt: null,

        activatedAt: null,

        completedAt: null,
      });
    }
  );
});

// ==========================================
// CLEANUP
// ==========================================

after(async () => {
  if (env) {
    await env.clearFirestore();
    await env.cleanup();
  }
});

// ==========================================
// AUTHORIZED READ ACCESS
// ==========================================

test(
  'Renter can read their own booking',
  async () => {
    await assertSucceeds(
      getDoc(
        bookingRef(database(renterId))
      )
    );
  }
);

test(
  'Owner can read their own applicant',
  async () => {
    await assertSucceeds(
      getDoc(
        bookingRef(database(ownerId))
      )
    );
  }
);

test(
  'Admin can read booking records',
  async () => {
    await assertSucceeds(
      getDoc(
        bookingRef(database(adminId))
      )
    );
  }
);

test(
  'Super Admin can read booking records',
  async () => {
    await assertSucceeds(
      getDoc(
        bookingRef(database(superAdminId))
      )
    );
  }
);

test(
  'Admin can query all bookings',
  async () => {
    await assertSucceeds(
      getDocs(
        collection(
          database(adminId),
          'booking_requests'
        )
      )
    );
  }
);

test(
  'Super Admin can query all bookings',
  async () => {
    await assertSucceeds(
      getDocs(
        collection(
          database(superAdminId),
          'booking_requests'
        )
      )
    );
  }
);

test(
  'Renter can query their own bookings',
  async () => {
    const db = database(renterId);

    await assertSucceeds(
      getDocs(
        query(
          collection(db, 'booking_requests'),
          where('renterId', '==', renterId)
        )
      )
    );
  }
);

test(
  'Owner can query their own bookings',
  async () => {
    const db = database(ownerId);

    await assertSucceeds(
      getDocs(
        query(
          collection(db, 'booking_requests'),
          where('ownerId', '==', ownerId)
        )
      )
    );
  }
);

// ==========================================
// UNAUTHORIZED READ ACCESS
// ==========================================

test(
  'Another renter cannot read the booking',
  async () => {
    await assertFails(
      getDoc(
        bookingRef(database(otherRenterId))
      )
    );
  }
);

test(
  'Another owner cannot read the booking',
  async () => {
    await assertFails(
      getDoc(
        bookingRef(database(otherOwnerId))
      )
    );
  }
);

test(
  'Suspended admin cannot read bookings',
  async () => {
    await assertFails(
      getDoc(
        bookingRef(
          database(suspendedAdminId)
        )
      )
    );
  }
);

test(
  'Unverified renter cannot read bookings',
  async () => {
    await assertFails(
      getDoc(
        bookingRef(
          database(renterId, false)
        )
      )
    );
  }
);

test(
  'Unauthenticated visitor cannot read bookings',
  async () => {
    const db = env
      .unauthenticatedContext()
      .firestore();

    await assertFails(
      getDoc(bookingRef(db))
    );
  }
);

test(
  'Renter cannot query all platform bookings',
  async () => {
    await assertFails(
      getDocs(
        collection(
          database(renterId),
          'booking_requests'
        )
      )
    );
  }
);

test(
  'Owner cannot query all platform bookings',
  async () => {
    await assertFails(
      getDocs(
        collection(
          database(ownerId),
          'booking_requests'
        )
      )
    );
  }
);

// ==========================================
// UNAUTHORIZED MODIFICATIONS
// ==========================================

test(
  'Admin cannot approve an application',
  async () => {
    await assertFails(
      updateDoc(
        bookingRef(database(adminId)),
        {
          status: 'approved',
          approvedAt: serverTimestamp(),
          updatedAt: serverTimestamp(),
        }
      )
    );
  }
);

test(
  'Super Admin cannot modify booking status',
  async () => {
    await assertFails(
      updateDoc(
        bookingRef(database(superAdminId)),
        {
          status: 'completed',
          completedAt: serverTimestamp(),
          updatedAt: serverTimestamp(),
        }
      )
    );
  }
);

test(
  'Renter cannot change rental price',
  async () => {
    await assertFails(
      updateDoc(
        bookingRef(database(renterId)),
        {
          monthlyRent: 1,
          updatedAt: serverTimestamp(),
        }
      )
    );
  }
);

test(
  'Owner cannot change agreed rental price',
  async () => {
    await assertFails(
      updateDoc(
        bookingRef(database(ownerId)),
        {
          monthlyRent: 99999,
          updatedAt: serverTimestamp(),
        }
      )
    );
  }
);

test(
  'Renter cannot approve their own booking',
  async () => {
    await assertFails(
      updateDoc(
        bookingRef(database(renterId)),
        {
          status: 'approved',
          approvedAt: serverTimestamp(),
          updatedAt: serverTimestamp(),
        }
      )
    );
  }
);

test(
  'Owner cannot directly activate pending booking',
  async () => {
    await assertFails(
      updateDoc(
        bookingRef(database(ownerId)),
        {
          status: 'active',
          activatedAt: serverTimestamp(),
          updatedAt: serverTimestamp(),
        }
      )
    );
  }
);

test(
  'Owner cannot directly complete pending booking',
  async () => {
    await assertFails(
      updateDoc(
        bookingRef(database(ownerId)),
        {
          status: 'completed',
          completedAt: serverTimestamp(),
          updatedAt: serverTimestamp(),
        }
      )
    );
  }
);

test(
  'Owner cannot approve without atomic transaction',
  async () => {
    await assertFails(
      updateDoc(
        bookingRef(database(ownerId)),
        {
          status: 'approved',
          approvedAt: serverTimestamp(),
          updatedAt: serverTimestamp(),
        }
      )
    );
  }
);

// ==========================================
// BOOKING HISTORY PROTECTION
// ==========================================

test(
  'Renter cannot permanently delete booking',
  async () => {
    await assertFails(
      deleteDoc(
        bookingRef(database(renterId))
      )
    );
  }
);

test(
  'Owner cannot permanently delete booking',
  async () => {
    await assertFails(
      deleteDoc(
        bookingRef(database(ownerId))
      )
    );
  }
);

test(
  'Admin cannot permanently delete booking',
  async () => {
    await assertFails(
      deleteDoc(
        bookingRef(database(adminId))
      )
    );
  }
);

test(
  'Super Admin cannot permanently delete booking',
  async () => {
    await assertFails(
      deleteDoc(
        bookingRef(database(superAdminId))
      )
    );
  }
);