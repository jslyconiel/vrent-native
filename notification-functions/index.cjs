const { initializeApp } = require('firebase-admin/app');
const { getFirestore } = require('firebase-admin/firestore');

const {
  onDocumentCreated,
  onDocumentWritten,
} = require('firebase-functions/v2/firestore');

const {
  defineBoolean,
} = require('firebase-functions/params');

const logger = require('firebase-functions/logger');

const {
  createBookingNotificationService,
} = require('./services/booking-notification-service.cjs');

const {
  createMessageNotificationService,
} = require('./services/message-notification-service.cjs');

const {
  createPropertyAccountNotificationService,
} = require('./services/property-account-notification-service.cjs');

initializeApp();

const db = getFirestore();

const enabled = defineBoolean(
  'VRENT_NOTIFICATION_EVENTS_ENABLED',
  { default: false }
);

const bookingService =
  createBookingNotificationService(db);

const messageService =
  createMessageNotificationService(db);

const propertyAccountService =
  createPropertyAccountNotificationService(db);

const options = {
  region: 'asia-southeast1',
  memory: '256MiB',
  timeoutSeconds: 60,
  maxInstances: 5,
  retry: true,
};

function canProcess() {
  return (
    enabled.value() === true &&
    process.env.FUNCTIONS_EMULATOR === 'true' &&
    Boolean(process.env.FIRESTORE_EMULATOR_HOST)
  );
}

function snapshotData(snapshot) {
  return snapshot?.exists
    ? snapshot.data()
    : null;
}

async function processEvent(name, event, handler) {
  if (!canProcess()) {
    logger.info('Notification event processing disabled', {
      handler: name,
    });

    return;
  }

  try {
    const result = await handler();

    logger.info('Notification event processed', {
      handler: name,
      eventId: event.id,
      processed: result?.processed ?? false,
      reason: result?.reason ?? null,
    });
  } catch (error) {
    logger.error('Notification event failed', {
      handler: name,
      eventId: event.id,
      errorCode: error?.code ?? 'unknown',
    });

    throw error;
  }
}

exports.onBookingChanged = onDocumentWritten(
  {
    ...options,
    document: 'booking_requests/{bookingId}',
  },
  async (event) => {
    await processEvent(
      'bookingChanged',
      event,
      () => bookingService.handleBookingChange({
        bookingId: event.params.bookingId,
        before: snapshotData(event.data?.before),
        after: snapshotData(event.data?.after),
        eventId: event.id,
      })
    );
  }
);

exports.onMessageCreated = onDocumentCreated(
  {
    ...options,
    document:
      'conversations/{conversationId}/messages/{messageId}',
  },
  async (event) => {
    await processEvent(
      'messageCreated',
      event,
      () => messageService.handleMessageCreated({
        conversationId: event.params.conversationId,
        messageId: event.params.messageId,
      })
    );
  }
);

exports.onPropertyChanged = onDocumentWritten(
  {
    ...options,
    document: 'rooms/{propertyId}',
  },
  async (event) => {
    await processEvent(
      'propertyChanged',
      event,
      () => propertyAccountService.handlePropertyChange({
        propertyId: event.params.propertyId,
        before: snapshotData(event.data?.before),
        after: snapshotData(event.data?.after),
        eventId: event.id,
      })
    );
  }
);

exports.onAccountChanged = onDocumentWritten(
  {
    ...options,
    document: 'users/{userId}',
  },
  async (event) => {
    await processEvent(
      'accountChanged',
      event,
      () => propertyAccountService.handleAccountChange({
        userId: event.params.userId,
        before: snapshotData(event.data?.before),
        after: snapshotData(event.data?.after),
        eventId: event.id,
      })
    );
  }
);
