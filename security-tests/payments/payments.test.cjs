const {
  test,
  before,
  beforeEach,
  after,
} = require('node:test');

const fs = require('node:fs');
const path = require('node:path');

const {
  initializeTestEnvironment,
  assertSucceeds,
  assertFails,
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
} = require('firebase/firestore');

const PROJECT_ID = 'demo-vrent-payments';

let environment;

const now = Timestamp.now();

const payment = {
  bookingId: 'booking1',
  propertyId: 'property1',
  propertyTitle: 'Oroquieta Boarding House',
  renterId: 'renter1',
  renterName: 'Test Renter',
  ownerId: 'owner1',
  ownerName: 'Test Owner',
  amountCentavos: 350000,
  currency: 'PHP',
  type: 'monthlyRent',
  method: 'unknown',
  status: 'pending',
  billingPeriod: '2026-12',
  referenceNumber: '',
  rejectionReason: '',
  verifiedBy: '',
  receiptId: '',
  dueAt: Timestamp.fromMillis(
    Date.now() + 86400000
  ),
  createdAt: now,
  updatedAt: now,
  submittedAt: null,
  verifiedAt: null,
};

const receipt = {
  receiptNumber: 'VR-TEST-001',
  paymentId: 'payment2',
  bookingId: 'booking1',
  propertyId: 'property1',
  propertyTitle: 'Oroquieta Boarding House',
  propertyAddress: 'Oroquieta City',
  city: 'Oroquieta City',
  renterId: 'renter1',
  renterName: 'Test Renter',
  ownerId: 'owner1',
  ownerName: 'Test Owner',
  amountCentavos: 350000,
  currency: 'PHP',
  paymentType: 'monthlyRent',
  paymentMethod: 'cash',
  billingPeriod: '2026-11',
  referenceNumber: '',
  issuedBy: 'owner1',
  issuedAt: now,
};

function db(userId) {
  return environment
    .authenticatedContext(userId)
    .firestore();
}

function guest() {
  return environment
    .unauthenticatedContext()
    .firestore();
}

function paymentRef(database, id = 'payment1') {
  return doc(database, 'payments', id);
}

function receiptRef(database, id = 'receipt1') {
  return doc(database, 'receipts', id);
}

before(async () => {

  if (
    process.env.FIRESTORE_EMULATOR_HOST !==
    '127.0.0.1:8187'
  ) {
    throw new Error(
      'Tests must run against the isolated payment emulator.'
    );
  }

  environment = await initializeTestEnvironment({
    projectId: PROJECT_ID,
    firestore: {
      host: '127.0.0.1',
      port: 8187,
      rules: fs.readFileSync(
        path.resolve(
          __dirname,
          '../../config/firebase-tests/rules/firestore.payments.candidate.rules'
        ),
        'utf8'
      ),
    },
  });
});

beforeEach(async () => {

  await environment.clearFirestore();

  await environment.withSecurityRulesDisabled(
    async (context) => {

      const database = context.firestore();

      const users = {
        renter1: {
          role: 'renter',
          isSuspended: false,
        },
        renter2: {
          role: 'renter',
          isSuspended: false,
        },
        owner1: {
          role: 'owner',
          isVerified: true,
          isSuspended: false,
        },
        owner2: {
          role: 'owner',
          isVerified: true,
          isSuspended: false,
        },
        admin1: {
          role: 'admin',
          isSuspended: false,
        },
        super1: {
          role: 'superAdmin',
          isSuspended: false,
        },
        blocked1: {
          role: 'renter',
          isSuspended: true,
        },
        blockedOwner: {
          role: 'owner',
          isSuspended: true,
        },
        blockedSuper: {
          role: 'superAdmin',
          isSuspended: true,
        },
      };

      for (const [id, user] of Object.entries(users)) {
        await setDoc(
          doc(database, 'users', id),
          user
        );
      }

      await setDoc(
        paymentRef(database),
        payment
      );

      await setDoc(
        paymentRef(database, 'payment2'),
        {
          ...payment,
          billingPeriod: '2026-11',
          status: 'verified',
          method: 'cash',
          verifiedBy: 'owner1',
          receiptId: 'receipt1',
          submittedAt: now,
          verifiedAt: now,
        }
      );

      await setDoc(
        paymentRef(database, 'payment3'),
        {
          ...payment,
          renterId: 'renter2',
          ownerId: 'owner2',
        }
      );

      await setDoc(
        paymentRef(database, 'blockedPayment'),
        {
          ...payment,
          renterId: 'blocked1',
          ownerId: 'blockedOwner',
        }
      );

      await setDoc(
        receiptRef(database),
        receipt
      );

      await setDoc(
        receiptRef(database, 'blockedReceipt'),
        {
          ...receipt,
          renterId: 'blocked1',
          ownerId: 'blockedOwner',
        }
      );

      for (const name of [
        'payment_reference_locks',
        'payment_billing_locks',
        'payment_audit_logs',
      ]) {
        await setDoc(
          doc(database, name, 'record1'),
          {
            paymentId: 'payment1',
            ownerId: 'owner1',
            renterId: 'renter1',
            createdAt: now,
          }
        );
      }
    }
  );
});

after(async () => {
  if (environment) {
    await environment.cleanup();
  }
});

// PAYMENT READ ACCESS

test('01 renter can read own payment', async () => {
  await assertSucceeds(
    getDoc(paymentRef(db('renter1')))
  );
});

test('02 owner can read own payment', async () => {
  await assertSucceeds(
    getDoc(paymentRef(db('owner1')))
  );
});

test('03 unrelated renter cannot read payment', async () => {
  await assertFails(
    getDoc(paymentRef(db('renter2')))
  );
});

test('04 unrelated owner cannot read payment', async () => {
  await assertFails(
    getDoc(paymentRef(db('owner2')))
  );
});

test('05 unauthenticated user cannot read payment', async () => {
  await assertFails(
    getDoc(paymentRef(guest()))
  );
});

test('06 regular admin cannot read payment', async () => {
  await assertFails(
    getDoc(paymentRef(db('admin1')))
  );
});

test('07 super admin can read payment', async () => {
  await assertSucceeds(
    getDoc(paymentRef(db('super1')))
  );
});

test('08 suspended renter cannot read own payment', async () => {
  await assertFails(
    getDoc(paymentRef(db('blocked1'), 'blockedPayment'))
  );
});

test('09 suspended owner cannot read own payment', async () => {
  await assertFails(
    getDoc(paymentRef(db('blockedOwner'), 'blockedPayment'))
  );
});

test('10 suspended super admin cannot read payment', async () => {
  await assertFails(
    getDoc(paymentRef(db('blockedSuper')))
  );
});

test('11 missing user profile cannot read payment', async () => {
  await assertFails(
    getDoc(paymentRef(db('missingUser')))
  );
});

// PAYMENT QUERY ACCESS

test('12 renter can query own payments', async () => {
  const database = db('renter1');

  await assertSucceeds(
    getDocs(query(
      collection(database, 'payments'),
      where('renterId', '==', 'renter1')
    ))
  );
});

test('13 owner can query own payments', async () => {
  const database = db('owner1');

  await assertSucceeds(
    getDocs(query(
      collection(database, 'payments'),
      where('ownerId', '==', 'owner1')
    ))
  );
});

test('14 renter cannot query all payments', async () => {
  await assertFails(
    getDocs(collection(db('renter1'), 'payments'))
  );
});

test('15 owner cannot query another owner payments', async () => {
  const database = db('owner1');

  await assertFails(
    getDocs(query(
      collection(database, 'payments'),
      where('ownerId', '==', 'owner2')
    ))
  );
});

test('16 super admin can query all payments', async () => {
  await assertSucceeds(
    getDocs(collection(db('super1'), 'payments'))
  );
});

// PAYMENT WRITE PROTECTION

test('17 renter cannot create payment directly', async () => {
  await assertFails(
    setDoc(
      paymentRef(db('renter1'), 'fakePayment'),
      payment
    )
  );
});

test('18 owner cannot create payment directly', async () => {
  await assertFails(
    setDoc(
      paymentRef(db('owner1'), 'fakePayment'),
      payment
    )
  );
});

test('19 renter cannot change payment amount', async () => {
  await assertFails(
    updateDoc(paymentRef(db('renter1')), {
      amountCentavos: 100,
    })
  );
});

test('20 renter cannot verify own payment', async () => {
  await assertFails(
    updateDoc(paymentRef(db('renter1')), {
      status: 'verified',
      verifiedBy: 'owner1',
    })
  );
});

test('21 owner cannot bypass backend verification', async () => {
  await assertFails(
    updateDoc(paymentRef(db('owner1')), {
      status: 'verified',
      verifiedBy: 'owner1',
      verifiedAt: now,
    })
  );
});

test('22 renter cannot submit payment directly', async () => {
  await assertFails(
    updateDoc(paymentRef(db('renter1')), {
      status: 'submitted',
      method: 'gcash',
      referenceNumber: 'FAKE-REFERENCE',
      submittedAt: now,
    })
  );
});

test('23 owner cannot change renter identity', async () => {
  await assertFails(
    updateDoc(paymentRef(db('owner1')), {
      renterId: 'renter2',
    })
  );
});

test('24 super admin cannot modify payment directly', async () => {
  await assertFails(
    updateDoc(paymentRef(db('super1')), {
      amountCentavos: 100,
    })
  );
});

test('25 owner cannot delete payment', async () => {
  await assertFails(
    deleteDoc(paymentRef(db('owner1')))
  );
});

test('26 renter cannot delete verified payment', async () => {
  await assertFails(
    deleteDoc(paymentRef(db('renter1'), 'payment2'))
  );
});

// RECEIPT SECURITY

test('27 renter can read own receipt', async () => {
  await assertSucceeds(
    getDoc(receiptRef(db('renter1')))
  );
});

test('28 owner can read own receipt', async () => {
  await assertSucceeds(
    getDoc(receiptRef(db('owner1')))
  );
});

test('29 unrelated renter cannot read receipt', async () => {
  await assertFails(
    getDoc(receiptRef(db('renter2')))
  );
});

test('30 unrelated owner cannot read receipt', async () => {
  await assertFails(
    getDoc(receiptRef(db('owner2')))
  );
});

test('31 guest cannot read receipt', async () => {
  await assertFails(
    getDoc(receiptRef(guest()))
  );
});

test('32 regular admin cannot read receipt', async () => {
  await assertFails(
    getDoc(receiptRef(db('admin1')))
  );
});

test('33 super admin can read receipt', async () => {
  await assertSucceeds(
    getDoc(receiptRef(db('super1')))
  );
});

test('34 suspended renter cannot read own receipt', async () => {
  await assertFails(
    getDoc(receiptRef(db('blocked1'), 'blockedReceipt'))
  );
});

test('35 renter cannot generate fake receipt', async () => {
  await assertFails(
    setDoc(
      receiptRef(db('renter1'), 'fakeReceipt'),
      receipt
    )
  );
});

test('36 owner cannot generate receipt directly', async () => {
  await assertFails(
    setDoc(
      receiptRef(db('owner1'), 'fakeReceipt'),
      receipt
    )
  );
});

test('37 owner cannot modify issued receipt', async () => {
  await assertFails(
    updateDoc(receiptRef(db('owner1')), {
      amountCentavos: 999999,
    })
  );
});

test('38 super admin cannot delete receipt', async () => {
  await assertFails(
    deleteDoc(receiptRef(db('super1')))
  );
});

test('39 renter can query own receipts', async () => {
  const database = db('renter1');

  await assertSucceeds(
    getDocs(query(
      collection(database, 'receipts'),
      where('renterId', '==', 'renter1')
    ))
  );
});

test('40 renter cannot query all receipts', async () => {
  await assertFails(
    getDocs(collection(db('renter1'), 'receipts'))
  );
});

// INTERNAL FINANCIAL RECORDS

for (const name of [
  'payment_reference_locks',
  'payment_billing_locks',
  'payment_audit_logs',
]) {

  test(`${name}: renter cannot read`, async () => {
    await assertFails(
      getDoc(doc(db('renter1'), name, 'record1'))
    );
  });

  test(`${name}: owner cannot create`, async () => {
    await assertFails(
      setDoc(
        doc(db('owner1'), name, 'fakeRecord'),
        { paymentId: 'payment1' }
      )
    );
  });

  test(`${name}: super admin cannot modify`, async () => {
    await assertFails(
      updateDoc(
        doc(db('super1'), name, 'record1'),
        { paymentId: 'fakePayment' }
      )
    );
  });

  test(`${name}: super admin cannot delete`, async () => {
    await assertFails(
      deleteDoc(
        doc(db('super1'), name, 'record1')
      )
    );
  });

}
