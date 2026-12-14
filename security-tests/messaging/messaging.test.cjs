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
  deleteDoc,
  writeBatch,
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

const projectId = 'demo-vrent-messaging';
const conversationId = 'property1__renter1';

const users = {
  renter1: {
    fullName: 'Test Renter',
    role: 'renter',
    isSuspended: false,
    isVerified: true,
  },
  owner1: {
    fullName: 'Test Owner',
    role: 'owner',
    isSuspended: false,
    isVerified: true,
  },
  stranger1: {
    fullName: 'Other Renter',
    role: 'renter',
    isSuspended: false,
    isVerified: true,
  },
};

function db(uid) {
  return env.authenticatedContext(uid).firestore();
}

function conversationRef(database) {
  return doc(
    database,
    'conversations',
    conversationId
  );
}

function messageRef(database, id = 'message1') {
  return doc(
    database,
    'conversations',
    conversationId,
    'messages',
    id
  );
}

function conversationData(overrides = {}) {
  return {
    renterId: 'renter1',
    ownerId: 'owner1',
    propertyId: 'property1',
    propertyTitle: 'Test Boarding House',
    renterName: 'Test Renter',
    ownerName: 'Test Owner',
    participantIds: ['renter1', 'owner1'],
    lastMessage: '',
    lastMessageId: '',
    lastReadMessageId: '',
    lastSenderId: '',
    renterUnreadCount: 0,
    ownerUnreadCount: 0,
    createdAt: serverTimestamp(),
    updatedAt: serverTimestamp(),
    ...overrides,
  };
}

async function seedConversation() {
  await env.withSecurityRulesDisabled(async context => {
    await setDoc(
      conversationRef(context.firestore()),
      conversationData()
    );
  });
}

async function changeUser(uid, changes) {
  await env.withSecurityRulesDisabled(async context => {
    await updateDoc(
      doc(context.firestore(), 'users', uid),
      changes
    );
  });
}

async function changeProperty(changes) {
  await env.withSecurityRulesDisabled(async context => {
    await updateDoc(
      doc(context.firestore(), 'rooms', 'property1'),
      changes
    );
  });
}

function sendMessage(
  uid,
  text = 'Hello!',
  overrides = {},
  messageId = 'message1'
) {
  const database = db(uid);
  const batch = writeBatch(database);

  batch.set(messageRef(database, messageId), {
    conversationId,
    senderId: uid,
    text,
    type: 'text',
    createdAt: serverTimestamp(),
    readAt: null,
    ...overrides,
  });

  batch.update(conversationRef(database), {
    lastMessage: text,
    lastMessageId: messageId,
    lastSenderId: uid,
    renterUnreadCount: uid === 'owner1' ? 1 : 0,
    ownerUnreadCount: uid === 'renter1' ? 1 : 0,
    updatedAt: serverTimestamp(),
  });

  return batch.commit();
}

function markRead(uid, messageId = 'message1') {
  const database = db(uid);
  const batch = writeBatch(database);

  batch.update(messageRef(database, messageId), {
    readAt: serverTimestamp(),
  });

  batch.update(conversationRef(database), {
    lastReadMessageId: messageId,
    renterUnreadCount: 0,
    ownerUnreadCount: 0,
  });

  return batch.commit();
}

before(async () => {
  env = await initializeTestEnvironment({
    projectId,
    firestore: {
      host: '127.0.0.1',
      port: 8185,
      rules: fs.readFileSync(
        path.resolve(
          __dirname,
          '../../config/firebase-tests/rules/firestore.messaging.candidate.rules'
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

  await env.withSecurityRulesDisabled(async context => {
    const database = context.firestore();

    for (const [uid, data] of Object.entries(users)) {
      await setDoc(doc(database, 'users', uid), data);
    }

    await setDoc(
      doc(database, 'rooms', 'property1'),
      {
        ownerId: 'owner1',
        title: 'Test Boarding House',
        city: 'Oroquieta City',
        isPublished: true,
        isRestricted: false,
      }
    );
  });
});

// CONVERSATION CREATION

test('Renter can create valid conversation', async () => {
  await assertSucceeds(
    setDoc(conversationRef(db('renter1')), conversationData())
  );
});

test('Unauthenticated creation is denied', async () => {
  const database = env.unauthenticatedContext().firestore();

  await assertFails(
    setDoc(conversationRef(database), conversationData())
  );
});

test('Owner cannot impersonate renter', async () => {
  await assertFails(
    setDoc(conversationRef(db('owner1')), conversationData())
  );
});

test('Stranger cannot impersonate renter', async () => {
  await assertFails(
    setDoc(conversationRef(db('stranger1')), conversationData())
  );
});

test('Suspended renter cannot create conversation', async () => {
  await changeUser('renter1', { isSuspended: true });

  await assertFails(
    setDoc(conversationRef(db('renter1')), conversationData())
  );
});

test('Unverified owner cannot receive new conversation', async () => {
  await changeUser('owner1', { isVerified: false });

  await assertFails(
    setDoc(conversationRef(db('renter1')), conversationData())
  );
});

test('Unpublished property is rejected', async () => {
  await changeProperty({ isPublished: false });

  await assertFails(
    setDoc(conversationRef(db('renter1')), conversationData())
  );
});

test('Restricted property is rejected', async () => {
  await changeProperty({ isRestricted: true });

  await assertFails(
    setDoc(conversationRef(db('renter1')), conversationData())
  );
});

test('Property outside Oroquieta City is rejected', async () => {
  await changeProperty({ city: 'Other City' });

  await assertFails(
    setDoc(conversationRef(db('renter1')), conversationData())
  );
});

test('Fake property title is rejected', async () => {
  await assertFails(
    setDoc(
      conversationRef(db('renter1')),
      conversationData({ propertyTitle: 'Fake Property' })
    )
  );
});

test('Fake renter name is rejected', async () => {
  await assertFails(
    setDoc(
      conversationRef(db('renter1')),
      conversationData({ renterName: 'Fake Name' })
    )
  );
});

test('Manipulated initial unread count is rejected', async () => {
  await assertFails(
    setDoc(
      conversationRef(db('renter1')),
      conversationData({ ownerUnreadCount: 99 })
    )
  );
});

// CONVERSATION PRIVACY

test('Renter can read own conversation', async () => {
  await seedConversation();

  await assertSucceeds(
    getDoc(conversationRef(db('renter1')))
  );
});

test('Owner can read own conversation', async () => {
  await seedConversation();

  await assertSucceeds(
    getDoc(conversationRef(db('owner1')))
  );
});

test('Stranger cannot read conversation', async () => {
  await seedConversation();

  await assertFails(
    getDoc(conversationRef(db('stranger1')))
  );
});

test('Suspended participant cannot read conversation', async () => {
  await seedConversation();
  await changeUser('renter1', { isSuspended: true });

  await assertFails(
    getDoc(conversationRef(db('renter1')))
  );
});

test('Participant cannot delete conversation', async () => {
  await seedConversation();

  await assertFails(
    deleteDoc(conversationRef(db('renter1')))
  );
});

test('Participant identities cannot be changed', async () => {
  await seedConversation();

  await assertFails(
    updateDoc(conversationRef(db('renter1')), {
      ownerId: 'stranger1',
    })
  );
});

// ATOMIC MESSAGING

test('Renter can send atomic message', async () => {
  await seedConversation();

  await assertSucceeds(sendMessage('renter1'));
});

test('Owner can send atomic message', async () => {
  await seedConversation();

  await assertSucceeds(sendMessage('owner1'));
});

test('Stranger cannot send message', async () => {
  await seedConversation();

  await assertFails(sendMessage('stranger1'));
});

test('Suspended sender cannot send message', async () => {
  await seedConversation();
  await changeUser('renter1', { isSuspended: true });

  await assertFails(sendMessage('renter1'));
});

test('Cannot send to suspended recipient', async () => {
  await seedConversation();
  await changeUser('owner1', { isSuspended: true });

  await assertFails(sendMessage('renter1'));
});

test('Empty message is rejected', async () => {
  await seedConversation();

  await assertFails(sendMessage('renter1', ''));
});

test('Whitespace-only message is rejected', async () => {
  await seedConversation();

  await assertFails(sendMessage('renter1', '   '));
});

test('Oversized message is rejected', async () => {
  await seedConversation();

  await assertFails(
    sendMessage('renter1', 'a'.repeat(2001))
  );
});

test('Fake sender identity is rejected', async () => {
  await seedConversation();

  await assertFails(
    sendMessage('renter1', 'Hello', {
      senderId: 'owner1',
    })
  );
});

test('Fake system message is rejected', async () => {
  await seedConversation();

  await assertFails(
    sendMessage('renter1', 'Fake system message', {
      type: 'system',
    })
  );
});

test('Standalone message creation is denied', async () => {
  await seedConversation();

  await assertFails(
    setDoc(messageRef(db('renter1')), {
      conversationId,
      senderId: 'renter1',
      text: 'Hello',
      type: 'text',
      createdAt: serverTimestamp(),
      readAt: null,
    })
  );
});

test('Standalone preview manipulation is denied', async () => {
  await seedConversation();

  await assertFails(
    updateDoc(conversationRef(db('renter1')), {
      lastMessage: 'Fake preview',
    })
  );
});

test('Standalone unread increment is denied', async () => {
  await seedConversation();

  await assertFails(
    updateDoc(conversationRef(db('renter1')), {
      ownerUnreadCount: 100,
    })
  );
});

// MESSAGE PRIVACY AND READ RECEIPTS

test('Recipient can read message', async () => {
  await seedConversation();
  await assertSucceeds(sendMessage('renter1'));

  await assertSucceeds(
    getDoc(messageRef(db('owner1')))
  );
});

test('Stranger cannot read message', async () => {
  await seedConversation();
  await assertSucceeds(sendMessage('renter1'));

  await assertFails(
    getDoc(messageRef(db('stranger1')))
  );
});

test('Recipient can mark message read atomically', async () => {
  await seedConversation();
  await assertSucceeds(sendMessage('renter1'));

  await assertSucceeds(markRead('owner1'));
});

test('Sender cannot mark own message read', async () => {
  await seedConversation();
  await assertSucceeds(sendMessage('renter1'));

  await assertFails(markRead('renter1'));
});

test('Message cannot be marked read twice', async () => {
  await seedConversation();
  await assertSucceeds(sendMessage('renter1'));
  await assertSucceeds(markRead('owner1'));

  await assertFails(markRead('owner1'));
});

test('Standalone read receipt is denied', async () => {
  await seedConversation();
  await assertSucceeds(sendMessage('renter1'));

  await assertFails(
    updateDoc(messageRef(db('owner1')), {
      readAt: serverTimestamp(),
    })
  );
});

test('Standalone unread reset is denied', async () => {
  await seedConversation();
  await assertSucceeds(sendMessage('renter1'));

  await assertFails(
    updateDoc(conversationRef(db('owner1')), {
      ownerUnreadCount: 0,
    })
  );
});

test('Message text cannot be edited', async () => {
  await seedConversation();
  await assertSucceeds(sendMessage('renter1'));

  await assertFails(
    updateDoc(messageRef(db('renter1')), {
      text: 'Edited message',
    })
  );
});

test('Message cannot be deleted', async () => {
  await seedConversation();
  await assertSucceeds(sendMessage('renter1'));

  await assertFails(
    deleteDoc(messageRef(db('renter1')))
  );
});
