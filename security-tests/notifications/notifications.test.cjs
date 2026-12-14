const {
  initializeTestEnvironment,
  assertSucceeds,
  assertFails,
} = require('@firebase/rules-unit-testing');

const {
  doc,
  collection,
  setDoc,
  getDoc,
  getDocs,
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
  beforeEach,
  test,
} = require('node:test');

const fs = require('node:fs');
const path = require('node:path');

let env;

const projectId = 'demo-vrent-notifications';

function db(uid) {
  return env.authenticatedContext(uid).firestore();
}

function guest() {
  return env.unauthenticatedContext().firestore();
}

function notification(uid, id = 'notice1') {
  return doc(db(uid), 'notifications', id);
}

function announcement(uid, id = 'announcement1') {
  return doc(db(uid), 'announcements', id);
}

function ownerDraft(overrides = {}) {
  return {
    authorId: 'owner1',
    authorName: 'Owner One',
    authorRole: 'owner',
    propertyId: 'property1',
    propertyTitle: 'VRent Boarding House',
    title: 'House meeting',
    body: 'Meeting tomorrow afternoon.',
    audience: 'propertyTenants',
    priority: 'normal',
    status: 'draft',
    createdAt: serverTimestamp(),
    updatedAt: serverTimestamp(),
    publishedAt: null,
    expiresAt: null,
    ...overrides,
  };
}

function adminDraft(overrides = {}) {
  return ownerDraft({
    authorId: 'admin1',
    authorName: 'Admin One',
    authorRole: 'admin',
    propertyId: '',
    propertyTitle: '',
    audience: 'allUsers',
    ...overrides,
  });
}

before(async () => {
  env = await initializeTestEnvironment({
    projectId,
    firestore: {
      host: '127.0.0.1',
      port: 8186,
      rules: fs.readFileSync(
        path.resolve(
          __dirname,
          '../../config/firebase-tests/rules/firestore.notifications.candidate.rules'
        ),
        'utf8'
      ),
    },
  });
});

after(async () => {
  if (env) await env.cleanup();
});

beforeEach(async () => {
  await env.clearFirestore();

  await env.withSecurityRulesDisabled(async (context) => {
    const store = context.firestore();

    const users = [
      ['renter1', 'Renter One', 'renter', true, false],
      ['renter2', 'Renter Two', 'renter', true, false],
      ['owner1', 'Owner One', 'owner', true, false],
      ['owner2', 'Owner Two', 'owner', true, false],
      ['admin1', 'Admin One', 'admin', true, false],
      ['super1', 'Super Admin', 'superAdmin', true, false],
      ['blocked1', 'Blocked User', 'renter', true, true],
      ['unverified1', 'Unverified Owner', 'owner', false, false],
    ];

    for (const [uid, fullName, role, isVerified, isSuspended] of users) {
      await setDoc(doc(store, 'users', uid), {
        fullName,
        role,
        isVerified,
        isSuspended,
        email: `${uid}@example.com`,
      });
    }

    await setDoc(doc(store, 'rooms', 'property1'), {
      ownerId: 'owner1',
      title: 'VRent Boarding House',
      city: 'Oroquieta City',
      isPublished: true,
      isRestricted: false,
    });

    const now = Timestamp.fromMillis(Date.now() - 60000);

    await setDoc(doc(store, 'notifications', 'notice1'), {
      recipientId: 'renter1',
      senderId: 'owner1',
      title: 'Booking approved',
      body: 'Your booking has been approved.',
      type: 'bookingApproved',
      referenceId: 'booking1',
      propertyId: 'property1',
      createdAt: now,
      readAt: null,
    });

    await setDoc(doc(store, 'notifications', 'blockedNotice'), {
      recipientId: 'blocked1',
      senderId: '',
      title: 'Account update',
      body: 'Account information.',
      type: 'accountUpdate',
      referenceId: '',
      propertyId: '',
      createdAt: now,
      readAt: null,
    });

    await setDoc(doc(store, 'announcements', 'announcement1'), {
      ...ownerDraft(),
      status: 'published',
      createdAt: now,
      updatedAt: now,
      publishedAt: now,
    });

    await setDoc(
      doc(
        store,
        'announcements',
        'announcement1',
        'recipients',
        'renter1'
      ),
      {
        recipientId: 'renter1',
        announcementId: 'announcement1',
        active: true,
        grantedAt: now,
      }
    );

    await setDoc(doc(store, 'announcements', 'draft1'), {
      ...ownerDraft(),
      createdAt: now,
      updatedAt: now,
    });

    await setDoc(doc(store, 'announcements', 'system1'), {
      ...adminDraft(),
      status: 'published',
      audience: 'allRenters',
      createdAt: now,
      updatedAt: now,
      publishedAt: now,
    });

    await setDoc(doc(store, 'announcements', 'expired1'), {
      ...adminDraft(),
      status: 'published',
      createdAt: now,
      updatedAt: now,
      publishedAt: now,
      expiresAt: Timestamp.fromMillis(Date.now() - 1000),
    });
  });
});

// NOTIFICATION PRIVACY

test('01 recipient can read notification', async () => {
  await assertSucceeds(getDoc(notification('renter1')));
});

test('02 another renter cannot read notification', async () => {
  await assertFails(getDoc(notification('renter2')));
});

test('03 owner cannot read renter notification', async () => {
  await assertFails(getDoc(notification('owner1')));
});

test('04 admin cannot read another user notification', async () => {
  await assertFails(getDoc(notification('admin1')));
});

test('05 guest cannot read notification', async () => {
  await assertFails(
    getDoc(doc(guest(), 'notifications', 'notice1'))
  );
});

test('06 suspended recipient cannot read own notification', async () => {
  await assertFails(
    getDoc(notification('blocked1', 'blockedNotice'))
  );
});

test('07 recipient can query own notifications', async () => {
  const store = db('renter1');

  await assertSucceeds(getDocs(query(
    collection(store, 'notifications'),
    where('recipientId', '==', 'renter1')
  )));
});

test('08 unrestricted notification query denied', async () => {
  await assertFails(
    getDocs(collection(db('renter1'), 'notifications'))
  );
});

test('09 recipient can mark notification as read', async () => {
  await assertSucceeds(updateDoc(notification('renter1'), {
    readAt: serverTimestamp(),
  }));
});

test('10 another user cannot mark notification as read', async () => {
  await assertFails(updateDoc(notification('renter2'), {
    readAt: serverTimestamp(),
  }));
});

test('11 recipient cannot modify notification title', async () => {
  await assertFails(updateDoc(notification('renter1'), {
    title: 'Fake payment confirmation',
    readAt: serverTimestamp(),
  }));
});

test('12 recipient cannot change recipientId', async () => {
  await assertFails(updateDoc(notification('renter1'), {
    recipientId: 'renter2',
    readAt: serverTimestamp(),
  }));
});

test('13 notification cannot be marked unread again', async () => {
  const ref = notification('renter1');

  await assertSucceeds(updateDoc(ref, {
    readAt: serverTimestamp(),
  }));

  await assertFails(updateDoc(ref, {
    readAt: null,
  }));
});

test('14 client cannot create notification', async () => {
  await assertFails(setDoc(notification('renter1', 'fake'), {
    recipientId: 'renter1',
    title: 'Fake notification',
  }));
});

test('15 recipient cannot delete notification', async () => {
  await assertFails(deleteDoc(notification('renter1')));
});

// OWNER ANNOUNCEMENTS

test('16 verified owner can create own property draft', async () => {
  await assertSucceeds(setDoc(
    announcement('owner1', 'newDraft'),
    ownerDraft()
  ));
});

test('17 another owner cannot create property draft', async () => {
  await assertFails(setDoc(
    announcement('owner2', 'newDraft'),
    ownerDraft({
      authorId: 'owner2',
      authorName: 'Owner Two',
    })
  ));
});

test('18 renter cannot create owner announcement', async () => {
  await assertFails(setDoc(
    announcement('renter1', 'newDraft'),
    ownerDraft({
      authorId: 'renter1',
      authorName: 'Renter One',
    })
  ));
});

test('19 owner cannot target all users', async () => {
  await assertFails(setDoc(
    announcement('owner1', 'newDraft'),
    ownerDraft({ audience: 'allUsers' })
  ));
});

test('20 owner cannot impersonate another author', async () => {
  await assertFails(setDoc(
    announcement('owner1', 'newDraft'),
    ownerDraft({ authorName: 'Admin One' })
  ));
});

test('21 owner cannot publish directly', async () => {
  await assertFails(setDoc(
    announcement('owner1', 'newDraft'),
    ownerDraft({
      status: 'published',
      publishedAt: serverTimestamp(),
    })
  ));
});

test('22 owner can edit own draft', async () => {
  await assertSucceeds(updateDoc(
    announcement('owner1', 'draft1'),
    {
      title: 'Updated house meeting',
      updatedAt: serverTimestamp(),
    }
  ));
});

test('23 owner cannot modify published content', async () => {
  await assertFails(updateDoc(
    announcement('owner1'),
    {
      body: 'Changed content',
      updatedAt: serverTimestamp(),
    }
  ));
});

test('24 owner can archive own announcement', async () => {
  await assertSucceeds(updateDoc(
    announcement('owner1'),
    {
      status: 'archived',
      updatedAt: serverTimestamp(),
    }
  ));
});

test('25 owner cannot delete announcement', async () => {
  await assertFails(deleteDoc(announcement('owner1')));
});

// AUDIENCE SECURITY

test('26 authorized tenant can read announcement', async () => {
  await assertSucceeds(getDoc(announcement('renter1')));
});

test('27 unrelated renter cannot read announcement', async () => {
  await assertFails(getDoc(announcement('renter2')));
});

test('28 renter cannot read unpublished draft', async () => {
  await assertFails(getDoc(announcement('renter1', 'draft1')));
});

test('29 renter can read renter-wide announcement', async () => {
  await assertSucceeds(getDoc(announcement('renter1', 'system1')));
});

test('30 owner cannot read renter-only announcement', async () => {
  await assertFails(getDoc(announcement('owner1', 'system1')));
});

test('31 expired announcement cannot be read by recipient', async () => {
  await assertFails(getDoc(announcement('renter1', 'expired1')));
});

test('32 renter cannot grant themselves recipient access', async () => {
  await assertFails(setDoc(
    doc(
      db('renter2'),
      'announcements',
      'announcement1',
      'recipients',
      'renter2'
    ),
    {
      recipientId: 'renter2',
      announcementId: 'announcement1',
      active: true,
    }
  ));
});

test('33 recipient records cannot be read directly', async () => {
  await assertFails(getDoc(
    doc(
      db('renter1'),
      'announcements',
      'announcement1',
      'recipients',
      'renter1'
    )
  ));
});

test('34 renter cannot list all announcements', async () => {
  await assertFails(
    getDocs(collection(db('renter1'), 'announcements'))
  );
});

// ADMINISTRATOR SECURITY

test('35 admin can create system draft', async () => {
  await assertSucceeds(setDoc(
    announcement('admin1', 'adminDraft'),
    adminDraft()
  ));
});

test('36 admin cannot create property tenant announcement', async () => {
  await assertFails(setDoc(
    announcement('admin1', 'adminDraft'),
    adminDraft({
      audience: 'propertyTenants',
      propertyId: 'property1',
    })
  ));
});

test('37 owner cannot impersonate administrator', async () => {
  await assertFails(setDoc(
    announcement('owner1', 'adminDraft'),
    adminDraft({
      authorId: 'owner1',
      authorName: 'Owner One',
    })
  ));
});

test('38 admin cannot archive another author announcement', async () => {
  await assertFails(updateDoc(
    announcement('admin1'),
    {
      status: 'archived',
      updatedAt: serverTimestamp(),
    }
  ));
});

test('39 super admin can archive another author announcement', async () => {
  await assertSucceeds(updateDoc(
    announcement('super1'),
    {
      status: 'archived',
      updatedAt: serverTimestamp(),
    }
  ));
});

test('40 archived announcement becomes inaccessible to tenant', async () => {
  await assertSucceeds(updateDoc(
    announcement('owner1'),
    {
      status: 'archived',
      updatedAt: serverTimestamp(),
    }
  ));

  await assertFails(getDoc(announcement('renter1')));
});
