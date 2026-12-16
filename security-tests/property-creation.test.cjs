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
  serverTimestamp,
} = require('firebase/firestore');

const {
  after,
  before,
  beforeEach,
  test,
} = require('node:test');

const assert = require('node:assert/strict');
const fs = require('node:fs');

const PROJECT_ID = 'demo-vrent-property';
const OWNER = 'verified-owner';
const OTHER_OWNER = 'other-owner';
const RENTER = 'renter';

let env;

function authenticatedDb(uid, emailVerified = true) {
  return env.authenticatedContext(uid, {
    email: `${uid}@example.com`,
    email_verified: emailVerified,
  }).firestore();
}

function profile(uid, role, overrides = {}) {
  return {
    uid,
    fullName: uid,
    email: `${uid}@example.com`,
    role,
    isVerified: role === 'owner',
    isSuspended: false,
    createdAt: serverTimestamp(),
    ...overrides,
  };
}

function draftProperty(propertyId, overrides = {}) {
  return {
    title: 'Test Boarding House',
    type: 'Private Room',
    location: 'Poblacion Test Address',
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
    slotsAvailable: 2,
    totalSlots: 2,
    availableFrom: '',
    minimumStayMonths: 1,
    ownerId: OWNER,
    ownerName: OWNER,
    ownerVerified: true,
    description: 'Targeted property creation draft.',
    rules: [],
    imageUrl: '',
    videoUrl: '',
    latitude: 8.485,
    longitude: 123.805,
    isPublished: false,
    isRestricted: false,
    isBranch: false,
    branchNumber: 1,
    mainPropertyId: propertyId,
    createdAt: serverTimestamp(),
    updatedAt: serverTimestamp(),
    ...overrides,
  };
}

before(async () => {
  env = await initializeTestEnvironment({
    projectId: PROJECT_ID,
    firestore: {
      host: '127.0.0.1',
      port: 8086,
      rules: fs.readFileSync('firestore.rules', 'utf8'),
    },
  });
});

beforeEach(async () => {
  await env.clearFirestore();

  await env.withSecurityRulesDisabled(async (context) => {
    const db = context.firestore();
    await setDoc(doc(db, 'users', OWNER), profile(OWNER, 'owner'));
    await setDoc(doc(db, 'users', OTHER_OWNER), profile(OTHER_OWNER, 'owner'));
    await setDoc(doc(db, 'users', RENTER), profile(RENTER, 'renter'));
    await setDoc(doc(db, 'users', 'test-admin'), {
      ...profile('test-admin', 'admin'),
    });
  });
});

after(async () => {
  await env.cleanup();
});

test('verified owner creates and retrieves a normal draft without media', async () => {
  const db = authenticatedDb(OWNER);
  const propertyRef = doc(db, 'rooms', 'normal-no-media');

  await assertSucceeds(setDoc(propertyRef, draftProperty(propertyRef.id)));

  const snapshot = await assertSucceeds(getDoc(propertyRef));
  assert.equal(snapshot.exists(), true);
  assert.equal(snapshot.data().ownerId, OWNER);
  assert.equal(snapshot.data().isPublished, false);
  assert.equal(snapshot.data().mainPropertyId, propertyRef.id);
});

test('normal draft accepts photo and video media references independently', async () => {
  const db = authenticatedDb(OWNER);
  const photoRef = doc(db, 'rooms', 'normal-with-photo');
  const videoRef = doc(db, 'rooms', 'normal-with-video');

  await assertSucceeds(setDoc(photoRef, draftProperty(photoRef.id, {
    imageUrl: 'https://res.cloudinary.com/demo/image/upload/property-photo.jpg',
  })));

  await assertSucceeds(setDoc(videoRef, draftProperty(videoRef.id, {
    videoUrl: 'https://res.cloudinary.com/demo/video/upload/property-video.mp4',
  })));

  const photo = await assertSucceeds(getDoc(photoRef));
  const video = await assertSucceeds(getDoc(videoRef));

  assert.equal(photo.exists(), true);
  assert.equal(photo.data().imageUrl.includes('cloudinary.com'), true);
  assert.equal(video.exists(), true);
  assert.equal(video.data().videoUrl.includes('cloudinary.com'), true);
});

test('invalid normal property relationship is rejected', async () => {
  const db = authenticatedDb(OWNER);
  const propertyRef = doc(db, 'rooms', 'wrong-main-id');

  await assertFails(setDoc(
    propertyRef,
    draftProperty('different-property-id'),
  ));
});

test('valid branch uses an owned main property', async () => {
  const db = authenticatedDb(OWNER);

  await assertSucceeds(setDoc(
    doc(db, 'rooms', 'main-owned'),
    draftProperty('main-owned'),
  ));

  const branchRef = doc(db, 'rooms', 'valid-branch');

  await assertSucceeds(setDoc(
    branchRef,
    draftProperty(branchRef.id, {
      isBranch: true,
      branchNumber: 2,
      mainPropertyId: 'main-owned',
    }),
  ));

  const snapshot = await assertSucceeds(getDoc(branchRef));
  assert.equal(snapshot.exists(), true);
  assert.equal(snapshot.data().mainPropertyId, 'main-owned');
});

test('branch rejects a missing or invalid parent', async () => {
  const db = authenticatedDb(OWNER);
  const missingRef = doc(db, 'rooms', 'missing-parent');

  await assertFails(setDoc(
    missingRef,
    draftProperty(missingRef.id, {
      isBranch: true,
      branchNumber: 2,
      mainPropertyId: 'missing',
    }),
  ));

  await env.withSecurityRulesDisabled(async (context) => {
    const adminDb = context.firestore();
    await setDoc(
      doc(adminDb, 'rooms', 'other-main'),
      draftProperty('other-main', { ownerId: OTHER_OWNER, ownerName: OTHER_OWNER, ownerVerified: true }),
    );
  });

  const invalidRef = doc(db, 'rooms', 'invalid-parent');

  await assertFails(setDoc(
    invalidRef,
    draftProperty(invalidRef.id, {
      isBranch: true,
      branchNumber: 2,
      mainPropertyId: 'other-main',
    }),
  ));
});

test('unauthorized owner and suspended owner cannot create drafts', async () => {
  const renterDb = authenticatedDb(RENTER);

  await assertFails(setDoc(
    doc(renterDb, 'rooms', 'renter-property'),
    draftProperty('renter-property'),
  ));

  await env.withSecurityRulesDisabled(async (context) => {
    await setDoc(
      doc(context.firestore(), 'users', OWNER),
      profile(OWNER, 'owner', { isSuspended: true }),
    );
  });

  await assertFails(setDoc(
    doc(authenticatedDb(OWNER), 'rooms', 'suspended-property'),
    draftProperty('suspended-property'),
  ));
});

test('unverified email cannot publish a property', async () => {
  const db = authenticatedDb(OWNER);
  const propertyRef = doc(db, 'rooms', 'email-unverified-property');

  await assertSucceeds(setDoc(propertyRef, draftProperty(propertyRef.id)));

  await assertFails(updateDoc(
    doc(authenticatedDb(OWNER, false), 'rooms', 'email-unverified-property'),
    {
      isPublished: true,
      updatedAt: serverTimestamp(),
    },
  ));
});

test('unverified owner cannot publish an owned draft', async () => {
  const db = authenticatedDb(OWNER);
  const propertyRef = doc(db, 'rooms', 'owner-unverified-property');

  await assertSucceeds(setDoc(propertyRef, draftProperty(propertyRef.id)));

  await env.withSecurityRulesDisabled(async (context) => {
    await setDoc(
      doc(context.firestore(), 'users', OWNER),
      profile(OWNER, 'owner', { isVerified: false }),
    );
  });

  await assertFails(updateDoc(propertyRef, {
    isPublished: true,
    updatedAt: serverTimestamp(),
  }));
});

test('existing property owner can edit draft and duplicate id remains one document', async () => {
  const db = authenticatedDb(OWNER);
  const propertyRef = doc(db, 'rooms', 'editable-property');
  const original = draftProperty(propertyRef.id);

  await assertSucceeds(setDoc(propertyRef, original));
  await assertSucceeds(updateDoc(propertyRef, {
    title: 'Updated Boarding House',
    updatedAt: serverTimestamp(),
  }));

  const snapshot = await assertSucceeds(getDoc(propertyRef));
  assert.equal(snapshot.exists(), true);
  assert.equal(snapshot.id, 'editable-property');
});

test('administrator can review an owner draft', async () => {
  const ownerDb = authenticatedDb(OWNER);
  const propertyRef = doc(ownerDb, 'rooms', 'admin-review-property');

  await assertSucceeds(setDoc(propertyRef, draftProperty(propertyRef.id)));

  const adminDb = authenticatedDb('test-admin');
  const adminSnapshot = await assertSucceeds(
    getDoc(doc(adminDb, 'rooms', 'admin-review-property')),
  );

  assert.equal(adminSnapshot.exists(), true);
  assert.equal(adminSnapshot.data().ownerId, OWNER);
});

test('publication requires location verification and is rejected as incomplete', async () => {
  const db = authenticatedDb(OWNER);
  const propertyRef = doc(db, 'rooms', 'publication-property');

  await assertSucceeds(setDoc(propertyRef, draftProperty(propertyRef.id)));

  await env.withSecurityRulesDisabled(async (context) => {
    const adminDb = context.firestore();
    await setDoc(doc(adminDb, 'system_config', 'location_verification'), {
      enabled: true,
      city: 'Oroquieta City',
      boundaryVersion: 'test-boundary-v1',
      barangayDirectoryVersion: 'test-barangay-v1',
    });
  });

  await assertFails(updateDoc(propertyRef, {
    isPublished: true,
    updatedAt: serverTimestamp(),
  }));

  await env.withSecurityRulesDisabled(async (context) => {
    const adminDb = context.firestore();
    await setDoc(doc(adminDb, 'system_config', 'location_verification'), {
      enabled: true,
      city: 'Oroquieta City',
      boundaryVersion: 'test-boundary-v1',
      barangayDirectoryVersion: 'test-barangay-v1',
    });
    await setDoc(
      doc(adminDb, 'property_location_verifications', propertyRef.id),
      {
        status: 'verified',
        propertyId: propertyRef.id,
        ownerId: OWNER,
        city: 'Oroquieta City',
        barangay: 'Poblacion',
        location: 'Poblacion Test Address',
        latitude: 8.485,
        longitude: 123.805,
        boundaryVersion: 'test-boundary-v1',
        barangayDirectoryVersion: 'test-barangay-v1',
      },
    );
  });

  await assertSucceeds(updateDoc(propertyRef, {
    isPublished: true,
    updatedAt: serverTimestamp(),
  }));

  const snapshot = await assertSucceeds(getDoc(propertyRef));
  assert.equal(snapshot.data().isPublished, true);
});

test('suspended, restricted, unauthorized, and administrative modifications cannot publish', async () => {
  const ownerDb = authenticatedDb(OWNER);
  const restrictedRef = doc(ownerDb, 'rooms', 'restricted-publication');
  await assertSucceeds(setDoc(
    restrictedRef,
    draftProperty(restrictedRef.id),
  ));

  await env.withSecurityRulesDisabled(async (context) => {
    await updateDoc(
      doc(context.firestore(), 'rooms', 'restricted-publication'),
      { isRestricted: true },
    );
  });

  await assertFails(updateDoc(restrictedRef, {
    isPublished: true,
    updatedAt: serverTimestamp(),
  }));

  await env.withSecurityRulesDisabled(async (context) => {
    await setDoc(
      doc(context.firestore(), 'users', OWNER),
      profile(OWNER, 'owner', { isSuspended: true }),
    );
  });

  const suspendedRef = doc(authenticatedDb(OWNER), 'rooms', 'suspended-publication');
  await assertFails(setDoc(
    suspendedRef,
    draftProperty(suspendedRef.id),
  ));

  await env.withSecurityRulesDisabled(async (context) => {
    await setDoc(
      doc(context.firestore(), 'users', OWNER),
      profile(OWNER, 'owner'),
    );
  });

  const unauthorizedRef = doc(ownerDb, 'rooms', 'unauthorized-publication');
  await assertSucceeds(setDoc(
    unauthorizedRef,
    draftProperty(unauthorizedRef.id),
  ));

  await assertFails(updateDoc(
    doc(authenticatedDb(OTHER_OWNER), 'rooms', 'unauthorized-publication'),
    {
      isPublished: true,
      updatedAt: serverTimestamp(),
    },
  ));

  await assertFails(updateDoc(restrictedRef, {
    isRestricted: true,
    isPublished: true,
    updatedAt: serverTimestamp(),
  }));
});
