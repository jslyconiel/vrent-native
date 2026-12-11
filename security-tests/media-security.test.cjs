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

const {
  before,
  after,
  test,
} = require('node:test');

const fs = require('node:fs');
const path = require('node:path');

const PROJECT_ID = 'demo-vrent-security';

const OWNER = 'media-owner';
const OTHER_OWNER = 'media-other-owner';
const RENTER = 'media-renter';
const ADMIN = 'media-admin';
const SUPER_ADMIN = 'media-super-admin';
const SUSPENDED = 'media-suspended';

const PUBLISHED = 'published-property';
const DRAFT = 'draft-property';
const RESTRICTED = 'restricted-property';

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

function mediaRef(
  db,
  propertyId = PUBLISHED,
  mediaId = 'ready-photo'
) {
  return doc(
    db,
    'rooms',
    propertyId,
    'media',
    mediaId
  );
}

function mediaCollection(
  db,
  propertyId = PUBLISHED
) {
  return collection(
    db,
    'rooms',
    propertyId,
    'media'
  );
}

function profile(
  uid,
  role,
  suspended = false
) {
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

function property(
  published,
  restricted = false
) {
  return {
    ownerId: OWNER,
    title: 'Media Test Property',
    isPublished: published,
    isRestricted: restricted,
  };
}

function media(
  propertyId,
  status = 'ready'
) {
  return {
    propertyId,
    ownerId: OWNER,
    type: 'image',
    status,

    objectKey:
      `properties/${OWNER}/${propertyId}/image/test.jpg`,

    fileName: 'test.jpg',
    contentType: 'image/jpeg',
    fileSize: 102400,
    width: 1920,
    height: 1080,
    isCover: false,
    sortOrder: 0,
    createdAt: Timestamp.now(),
    updatedAt: Timestamp.now(),
  };
}

// ==========================================
// INITIALIZATION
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
    async context => {
      const db = context.firestore();

      const profiles = [
        profile(OWNER, 'owner'),
        profile(OTHER_OWNER, 'owner'),
        profile(RENTER, 'renter'),
        profile(ADMIN, 'admin'),
        profile(SUPER_ADMIN, 'super_admin'),
        profile(SUSPENDED, 'renter', true),
      ];

      for (const user of profiles) {
        await setDoc(
          doc(db, 'users', user.uid),
          user
        );
      }

      await setDoc(
        doc(db, 'rooms', PUBLISHED),
        property(true)
      );

      await setDoc(
        doc(db, 'rooms', DRAFT),
        property(false)
      );

      await setDoc(
        doc(db, 'rooms', RESTRICTED),
        property(false, true)
      );

      for (const propertyId of [
        PUBLISHED,
        DRAFT,
        RESTRICTED,
      ]) {
        await setDoc(
          mediaRef(
            db,
            propertyId,
            'ready-photo'
          ),
          media(propertyId)
        );

        await setDoc(
          mediaRef(
            db,
            propertyId,
            'pending-photo'
          ),
          media(propertyId, 'pending')
        );
      }

      await setDoc(
        doc(
          db,
          'media_upload_sessions',
          'session-001'
        ),
        {
          ownerId: OWNER,
          propertyId: PUBLISHED,
          status: 'pending',
        }
      );

      await setDoc(
        doc(
          db,
          'media_quotas',
          PUBLISHED
        ),
        {
          images: 2,
          videos: 0,
          panoramas: 0,
        }
      );

      await setDoc(
        doc(
          db,
          'media_cleanup_queue',
          'cleanup-001'
        ),
        {
          propertyId: PUBLISHED,
          status: 'pending',
        }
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
// AUTHORIZED READS
// ==========================================

test('Renter can read published ready media', async () => {
  await assertSucceeds(
    getDoc(
      mediaRef(database(RENTER))
    )
  );
});

test('Owner can read own published media', async () => {
  await assertSucceeds(
    getDoc(
      mediaRef(database(OWNER))
    )
  );
});

test('Owner can read own draft media', async () => {
  await assertSucceeds(
    getDoc(
      mediaRef(
        database(OWNER),
        DRAFT
      )
    )
  );
});

test('Owner can read own pending media', async () => {
  await assertSucceeds(
    getDoc(
      mediaRef(
        database(OWNER),
        PUBLISHED,
        'pending-photo'
      )
    )
  );
});

test('Admin can read draft media', async () => {
  await assertSucceeds(
    getDoc(
      mediaRef(
        database(ADMIN),
        DRAFT
      )
    )
  );
});

test('Super admin can read restricted media', async () => {
  await assertSucceeds(
    getDoc(
      mediaRef(
        database(SUPER_ADMIN),
        RESTRICTED
      )
    )
  );
});

test('Other owner can browse published ready media', async () => {
  await assertSucceeds(
    getDoc(
      mediaRef(database(OTHER_OWNER))
    )
  );
});

// ==========================================
// UNAUTHORIZED READS
// ==========================================

test('Anonymous user cannot read media', async () => {
  const db = env
    .unauthenticatedContext()
    .firestore();

  await assertFails(
    getDoc(mediaRef(db))
  );
});

test('Renter cannot read draft media', async () => {
  await assertFails(
    getDoc(
      mediaRef(
        database(RENTER),
        DRAFT
      )
    )
  );
});

test('Renter cannot read restricted media', async () => {
  await assertFails(
    getDoc(
      mediaRef(
        database(RENTER),
        RESTRICTED
      )
    )
  );
});

test('Renter cannot read pending media', async () => {
  await assertFails(
    getDoc(
      mediaRef(
        database(RENTER),
        PUBLISHED,
        'pending-photo'
      )
    )
  );
});

test('Other owner cannot read draft media', async () => {
  await assertFails(
    getDoc(
      mediaRef(
        database(OTHER_OWNER),
        DRAFT
      )
    )
  );
});

test('Suspended user cannot read media', async () => {
  await assertFails(
    getDoc(
      mediaRef(database(SUSPENDED))
    )
  );
});

test('Unverified email cannot read media', async () => {
  await assertFails(
    getDoc(
      mediaRef(
        database(RENTER, false)
      )
    )
  );
});

// ==========================================
// QUERY SECURITY
// ==========================================

test('Renter can query ready published media', async () => {
  const db = database(RENTER);

  const mediaQuery = query(
    mediaCollection(db),
    where('status', '==', 'ready')
  );

  await assertSucceeds(
    getDocs(mediaQuery)
  );
});

test('Renter cannot query all media statuses', async () => {
  await assertFails(
    getDocs(
      mediaCollection(database(RENTER))
    )
  );
});

test('Owner can query all own media statuses', async () => {
  await assertSucceeds(
    getDocs(
      mediaCollection(database(OWNER))
    )
  );
});

test('Admin can query draft media', async () => {
  await assertSucceeds(
    getDocs(
      mediaCollection(
        database(ADMIN),
        DRAFT
      )
    )
  );
});

// ==========================================
// DIRECT WRITE PROTECTION
// ==========================================

test('Owner cannot directly create media', async () => {
  const db = database(OWNER);

  await assertFails(
    setDoc(
      mediaRef(
        db,
        PUBLISHED,
        'forged-photo'
      ),
      media(PUBLISHED)
    )
  );
});

test('Owner cannot directly approve pending media', async () => {
  await assertFails(
    updateDoc(
      mediaRef(
        database(OWNER),
        PUBLISHED,
        'pending-photo'
      ),
      {
        status: 'ready',
      }
    )
  );
});

test('Owner cannot directly change object key', async () => {
  await assertFails(
    updateDoc(
      mediaRef(database(OWNER)),
      {
        objectKey: 'forged/object.jpg',
      }
    )
  );
});

test('Owner cannot directly delete media', async () => {
  await assertFails(
    deleteDoc(
      mediaRef(database(OWNER))
    )
  );
});

test('Renter cannot modify media', async () => {
  await assertFails(
    updateDoc(
      mediaRef(database(RENTER)),
      {
        caption: 'Unauthorized edit',
      }
    )
  );
});

test('Admin cannot directly modify media', async () => {
  await assertFails(
    updateDoc(
      mediaRef(database(ADMIN)),
      {
        status: 'deleted',
      }
    )
  );
});

test('Super admin cannot directly delete media', async () => {
  await assertFails(
    deleteDoc(
      mediaRef(database(SUPER_ADMIN))
    )
  );
});

// ==========================================
// PRIVATE BACKEND COLLECTIONS
// ==========================================

test('Owner cannot read private upload sessions', async () => {
  await assertFails(
    getDoc(
      doc(
        database(OWNER),
        'media_upload_sessions',
        'session-001'
      )
    )
  );
});

test('Owner cannot create private upload sessions', async () => {
  await assertFails(
    setDoc(
      doc(
        database(OWNER),
        'media_upload_sessions',
        'forged-session'
      ),
      {
        ownerId: OWNER,
        status: 'pending',
      }
    )
  );
});

test('Owner cannot read private media quotas', async () => {
  await assertFails(
    getDoc(
      doc(
        database(OWNER),
        'media_quotas',
        PUBLISHED
      )
    )
  );
});

test('Owner cannot reset media quotas', async () => {
  await assertFails(
    updateDoc(
      doc(
        database(OWNER),
        'media_quotas',
        PUBLISHED
      ),
      {
        images: 0,
      }
    )
  );
});

test('Admin cannot read private cleanup queue', async () => {
  await assertFails(
    getDoc(
      doc(
        database(ADMIN),
        'media_cleanup_queue',
        'cleanup-001'
      )
    )
  );
});

test('Super admin cannot modify private cleanup queue', async () => {
  await assertFails(
    updateDoc(
      doc(
        database(SUPER_ADMIN),
        'media_cleanup_queue',
        'cleanup-001'
      ),
      {
        status: 'completed',
      }
    )
  );
});