const {
  test,
  beforeEach,
  after,
} = require('node:test');

const assert = require('node:assert/strict');

const {
  initializeApp,
  deleteApp,
} = require('firebase-admin/app');

const {
  getFirestore,
  Timestamp,
} = require('firebase-admin/firestore');

const {
  createNotificationService,
  buildNotificationId,
} = require('../services/notification-service.cjs');

const {
  createBookingNotificationService,
} = require('../services/booking-notification-service.cjs');

const {
  createMessageNotificationService,
} = require('../services/message-notification-service.cjs');

const {
  createPropertyAccountNotificationService,
} = require('../services/property-account-notification-service.cjs');

const projectId = 'demo-vrent-notifications';

if (
  process.env.FIRESTORE_EMULATOR_HOST !==
  '127.0.0.1:8186'
) {
  throw new Error('Tests require the isolated Firestore emulator.');
}

const app = initializeApp({ projectId });
const db = getFirestore(app);

const notifications = createNotificationService(db);
const bookings = createBookingNotificationService(db);
const messages = createMessageNotificationService(db);
const accounts = createPropertyAccountNotificationService(db);

let sequence = 0;

function payload(overrides = {}) {
  return {
    recipientId: 'renter1',
    senderId: 'owner1',
    title: 'Booking approved',
    body: 'Your booking has been approved.',
    type: 'bookingApproved',
    referenceId: 'booking1',
    propertyId: 'property1',
    eventId: 'test-event-1',
    ...overrides,
  };
}

function booking(status, overrides = {}) {
  return {
    renterId: 'renter1',
    ownerId: 'owner1',
    roomId: 'property1',
    status,
    ...overrides,
  };
}

async function getNotifications() {
  const snapshot = await db
    .collection('notifications')
    .get();

  return snapshot.docs.map((doc) => ({
    id: doc.id,
    ...doc.data(),
  }));
}

async function seedMessage(overrides = {}) {
  await db
    .collection('conversations')
    .doc('conversation1')
    .set({
      renterId: 'renter1',
      ownerId: 'owner1',
      propertyId: 'property1',
    });

  await db
    .collection('conversations')
    .doc('conversation1')
    .collection('messages')
    .doc('message1')
    .set({
      conversationId: 'conversation1',
      senderId: 'renter1',
      text: 'Private conversation content.',
      type: 'text',
      createdAt: Timestamp.now(),
      readAt: null,
      ...overrides,
    });
}

beforeEach(async () => {
  const response = await fetch(
    `http://127.0.0.1:8186/emulator/v1/projects/${projectId}/databases/(default)/documents`,
    { method: 'DELETE' }
  );

  if (!response.ok) {
    throw new Error('Unable to reset test database.');
  }

  sequence++;

  await Promise.all([
    db.collection('users').doc('renter1').set({
      role: 'renter',
      isVerified: true,
      isSuspended: false,
    }),

    db.collection('users').doc('owner1').set({
      role: 'owner',
      isVerified: true,
      isSuspended: false,
    }),

    db.collection('users').doc('blocked1').set({
      role: 'renter',
      isVerified: true,
      isSuspended: true,
    }),

    db.collection('rooms').doc('property1').set({
      ownerId: 'owner1',
      title: 'VRent Boarding House',
      city: 'Oroquieta City',
      isPublished: true,
      isRestricted: false,
    }),
  ]);
});

after(async () => {
  await deleteApp(app);
});

// NOTIFICATION SERVICE

test('01 creates a valid notification', async () => {
  const result = await notifications.createNotification(
    payload()
  );

  assert.equal(result.created, true);

  const items = await getNotifications();

  assert.equal(items.length, 1);
  assert.equal(items[0].recipientId, 'renter1');
  assert.equal(items[0].readAt, null);
  assert.ok(items[0].createdAt);
});

test('02 prevents duplicate notifications', async () => {
  await notifications.createNotification(payload());

  const result = await notifications.createNotification(
    payload()
  );

  assert.equal(result.created, false);
  assert.equal(result.reason, 'duplicate');
  assert.equal((await getNotifications()).length, 1);
});

test('03 prevents concurrent duplicate creation', async () => {
  const results = await Promise.all(
    Array.from({ length: 5 }, () =>
      notifications.createNotification(payload())
    )
  );

  assert.equal(
    results.filter((item) => item.created).length,
    1
  );

  assert.equal((await getNotifications()).length, 1);
});

test('04 skips suspended recipients', async () => {
  const result = await notifications.createNotification(
    payload({ recipientId: 'blocked1' })
  );

  assert.equal(result.created, false);
  assert.equal(result.reason, 'recipient_unavailable');
});

test('05 skips nonexistent recipients', async () => {
  const result = await notifications.createNotification(
    payload({ recipientId: 'missing1' })
  );

  assert.equal(result.reason, 'recipient_not_found');
});

test('06 rejects unsupported notification types', async () => {
  await assert.rejects(
    notifications.createNotification(
      payload({ type: 'fakePayment' })
    )
  );
});

test('07 rejects empty notification titles', async () => {
  await assert.rejects(
    notifications.createNotification(
      payload({ title: '   ' })
    )
  );
});

test('08 rejects oversized notification bodies', async () => {
  await assert.rejects(
    notifications.createNotification(
      payload({ body: 'a'.repeat(2001) })
    )
  );
});

test('09 rejects invalid recipient IDs', async () => {
  await assert.rejects(
    notifications.createNotification(
      payload({ recipientId: 'invalid/path' })
    )
  );
});

test('10 notification IDs are deterministic', () => {
  const input = {
    recipientId: 'renter1',
    type: 'bookingApproved',
    eventId: 'event1',
  };

  assert.equal(
    buildNotificationId(input),
    buildNotificationId(input)
  );
});

test('11 different recipients produce different IDs', () => {
  const input = {
    recipientId: 'renter1',
    type: 'bookingApproved',
    eventId: 'event1',
  };

  assert.notEqual(
    buildNotificationId(input),
    buildNotificationId({
      ...input,
      recipientId: 'owner1',
    })
  );
});

test('12 announcement notification uses generic content', async () => {
  await notifications.createAnnouncementNotification({
    recipientId: 'renter1',
    announcementId: 'announcement1',
    authorId: 'owner1',
    propertyId: 'property1',
  });

  const items = await getNotifications();

  assert.equal(items.length, 1);
  assert.equal(items[0].type, 'ownerAnnouncement');
  assert.equal(items[0].referenceId, 'announcement1');
  assert.equal(
    items[0].body,
    'Open VRent to view the latest announcement.'
  );
});

// BOOKING EVENTS

test('13 booking request notifies owner', async () => {
  await bookings.handleBookingChange({
    bookingId: 'booking1',
    before: null,
    after: booking('pending'),
    eventId: 'event1',
  });

  const items = await getNotifications();

  assert.equal(items.length, 1);
  assert.equal(items[0].recipientId, 'owner1');
  assert.equal(items[0].type, 'bookingRequested');
});

test('14 booking approval notifies renter', async () => {
  await bookings.handleBookingChange({
    bookingId: 'booking1',
    before: booking('pending'),
    after: booking('approved'),
    eventId: 'event1',
  });

  const items = await getNotifications();

  assert.equal(items.length, 1);
  assert.equal(items[0].recipientId, 'renter1');
  assert.equal(items[0].type, 'bookingApproved');
});

test('15 booking rejection notifies renter', async () => {
  await bookings.handleBookingChange({
    bookingId: 'booking1',
    before: booking('pending'),
    after: booking('rejected'),
  });

  const items = await getNotifications();

  assert.equal(items[0].type, 'bookingRejected');
  assert.equal(items[0].recipientId, 'renter1');
});

test('16 booking cancellation notifies both parties', async () => {
  await bookings.handleBookingChange({
    bookingId: 'booking1',
    before: booking('approved'),
    after: booking('cancelled'),
  });

  assert.equal((await getNotifications()).length, 2);
});

test('17 tenancy activation notifies both parties', async () => {
  await bookings.handleBookingChange({
    bookingId: 'booking1',
    before: booking('approved'),
    after: booking('active'),
  });

  const items = await getNotifications();

  assert.equal(items.length, 2);
  assert.ok(items.every(
    (item) => item.type === 'bookingActivated'
  ));
});

test('18 tenancy completion notifies both parties', async () => {
  await bookings.handleBookingChange({
    bookingId: 'booking1',
    before: booking('active'),
    after: booking('completed'),
  });

  assert.equal((await getNotifications()).length, 2);
});

test('19 unchanged booking status is ignored', async () => {
  const result = await bookings.handleBookingChange({
    bookingId: 'booking1',
    before: booking('pending'),
    after: booking('pending'),
  });

  assert.equal(result.reason, 'status_unchanged');
  assert.equal((await getNotifications()).length, 0);
});

test('20 invalid booking transition is ignored', async () => {
  const result = await bookings.handleBookingChange({
    bookingId: 'booking1',
    before: booking('pending'),
    after: booking('completed'),
  });

  assert.equal(result.reason, 'invalid_transition');
});

test('21 changed booking identity is rejected', async () => {
  await assert.rejects(
    bookings.handleBookingChange({
      bookingId: 'booking1',
      before: booking('pending'),
      after: booking('approved', {
        renterId: 'anotherRenter',
      }),
    })
  );
});

test('22 property outside service area is rejected', async () => {
  await db.collection('rooms').doc('property1').update({
    city: 'Outside service area',
  });

  const result = await bookings.handleBookingChange({
    bookingId: 'booking1',
    before: null,
    after: booking('pending'),
  });

  assert.equal(result.reason, 'booking_reference_invalid');
  assert.equal((await getNotifications()).length, 0);
});

// MESSAGE EVENTS

test('23 renter message notifies owner', async () => {
  await seedMessage();

  await messages.handleMessageCreated({
    conversationId: 'conversation1',
    messageId: 'message1',
  });

  const items = await getNotifications();

  assert.equal(items.length, 1);
  assert.equal(items[0].recipientId, 'owner1');
  assert.equal(items[0].type, 'newMessage');
});

test('24 owner message notifies renter', async () => {
  await seedMessage({ senderId: 'owner1' });

  await messages.handleMessageCreated({
    conversationId: 'conversation1',
    messageId: 'message1',
  });

  const items = await getNotifications();

  assert.equal(items[0].recipientId, 'renter1');
});

test('25 private message content is not exposed', async () => {
  await seedMessage();

  await messages.handleMessageCreated({
    conversationId: 'conversation1',
    messageId: 'message1',
  });

  const items = await getNotifications();

  assert.ok(
    !JSON.stringify(items).includes(
      'Private conversation content.'
    )
  );
});

test('26 already read message is ignored', async () => {
  await seedMessage({ readAt: Timestamp.now() });

  const result = await messages.handleMessageCreated({
    conversationId: 'conversation1',
    messageId: 'message1',
  });

  assert.equal(result.reason, 'message_already_read');
});

test('27 unrelated sender is rejected', async () => {
  await seedMessage({ senderId: 'stranger1' });

  const result = await messages.handleMessageCreated({
    conversationId: 'conversation1',
    messageId: 'message1',
  });

  assert.equal(result.reason, 'sender_not_participant');
});

test('28 suspended participant is rejected', async () => {
  await seedMessage();

  await db.collection('users').doc('owner1').update({
    isSuspended: true,
  });

  const result = await messages.handleMessageCreated({
    conversationId: 'conversation1',
    messageId: 'message1',
  });

  assert.equal(result.reason, 'conversation_access_invalid');
});

test('29 duplicate message event creates one notification', async () => {
  await seedMessage();

  const input = {
    conversationId: 'conversation1',
    messageId: 'message1',
  };

  await messages.handleMessageCreated(input);
  await messages.handleMessageCreated(input);

  assert.equal((await getNotifications()).length, 1);
});

// PROPERTY AND ACCOUNT EVENTS

test('30 property restriction notifies owner', async () => {
  const before = {
    ownerId: 'owner1',
    city: 'Oroquieta City',
    isRestricted: false,
  };

  await accounts.handlePropertyChange({
    propertyId: 'property1',
    before,
    after: {
      ...before,
      isRestricted: true,
    },
    eventId: `property-event-${sequence}`,
  });

  const items = await getNotifications();

  assert.equal(items.length, 1);
  assert.equal(items[0].type, 'propertyRestricted');
  assert.equal(items[0].recipientId, 'owner1');
});

test('31 owner verification creates account notification', async () => {
  await accounts.handleAccountChange({
    userId: 'owner1',
    before: {
      role: 'owner',
      isVerified: false,
      isSuspended: false,
    },
    after: {
      role: 'owner',
      isVerified: true,
      isSuspended: false,
    },
    eventId: `account-event-${sequence}`,
  });

  const items = await getNotifications();

  assert.equal(items.length, 1);
  assert.equal(items[0].type, 'accountUpdate');
});

test('32 suspended account receives no in-app notification', async () => {
  const result = await accounts.handleAccountChange({
    userId: 'owner1',
    before: {
      role: 'owner',
      isSuspended: false,
    },
    after: {
      role: 'owner',
      isSuspended: true,
    },
    eventId: `suspension-event-${sequence}`,
  });

  assert.equal(result.reason, 'account_suspended');
  assert.equal((await getNotifications()).length, 0);
});
