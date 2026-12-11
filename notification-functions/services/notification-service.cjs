const { createHash } = require('node:crypto');
const { FieldValue } = require('firebase-admin/firestore');

const COLLECTION = 'notifications';

const ALLOWED_TYPES = new Set([
  'bookingRequested',
  'bookingApproved',
  'bookingRejected',
  'bookingCancelled',
  'bookingActivated',
  'bookingCompleted',
  'newMessage',
  'paymentReminder',
  'paymentReceived',
  'receiptAvailable',
  'propertyVerified',
  'propertyRestricted',
  'accountUpdate',
  'ownerAnnouncement',
  'systemAnnouncement',
]);

const ALLOWED_ROLES = new Set([
  'renter',
  'owner',
  'admin',
  'superAdmin',
]);

function validateId(value, label, optional = false) {
  if (optional && value === '') {
    return '';
  }

  if (
    typeof value !== 'string' ||
    value.trim().length === 0 ||
    value !== value.trim() ||
    value.length > 500 ||
    value.includes('/') ||
    value === '.' ||
    value === '..'
  ) {
    throw new Error(`Invalid ${label}.`);
  }

  return value;
}

function validateText(value, label, maxLength) {
  if (typeof value !== 'string') {
    throw new Error(`Invalid ${label}.`);
  }

  const text = value.trim();

  if (
    text.length === 0 ||
    text.length > maxLength
  ) {
    throw new Error(`Invalid ${label} length.`);
  }

  return text;
}

function buildNotificationId({
  recipientId,
  type,
  eventId,
}) {
  return createHash('sha256')
    .update(JSON.stringify([
      recipientId,
      type,
      eventId,
    ]))
    .digest('hex');
}

function createNotificationService(db) {
  if (!db || typeof db.runTransaction !== 'function') {
    throw new Error('Firestore instance required.');
  }

  async function createNotification({
    recipientId,
    senderId = '',
    title,
    body,
    type,
    referenceId = '',
    propertyId = '',
    eventId,
  }) {
    if (!ALLOWED_TYPES.has(type)) {
      throw new Error('Unsupported notification type.');
    }

    const safeRecipientId = validateId(
      recipientId,
      'recipient ID'
    );

    const safeSenderId = validateId(
      senderId,
      'sender ID',
      true
    );

    const safeReferenceId = validateId(
      referenceId,
      'reference ID',
      true
    );

    const safePropertyId = validateId(
      propertyId,
      'property ID',
      true
    );

    const safeEventId = validateText(
      eventId,
      'event ID',
      500
    );

    const safeTitle = validateText(
      title,
      'notification title',
      150
    );

    const safeBody = validateText(
      body,
      'notification body',
      2000
    );

    const notificationId = buildNotificationId({
      recipientId: safeRecipientId,
      type,
      eventId: safeEventId,
    });

    const recipientRef = db
      .collection('users')
      .doc(safeRecipientId);

    const notificationRef = db
      .collection(COLLECTION)
      .doc(notificationId);

    return db.runTransaction(async (transaction) => {
      const recipientSnapshot = await transaction.get(
        recipientRef
      );

      const existingSnapshot = await transaction.get(
        notificationRef
      );

      if (existingSnapshot.exists) {
        return {
          id: notificationId,
          created: false,
          reason: 'duplicate',
        };
      }

      if (!recipientSnapshot.exists) {
        return {
          id: notificationId,
          created: false,
          reason: 'recipient_not_found',
        };
      }

      const recipient = recipientSnapshot.data();

      if (
        recipient.isSuspended !== false ||
        !ALLOWED_ROLES.has(recipient.role)
      ) {
        return {
          id: notificationId,
          created: false,
          reason: 'recipient_unavailable',
        };
      }

      transaction.create(notificationRef, {
        recipientId: safeRecipientId,
        senderId: safeSenderId,
        title: safeTitle,
        body: safeBody,
        type,
        referenceId: safeReferenceId,
        propertyId: safePropertyId,
        createdAt: FieldValue.serverTimestamp(),
        readAt: null,
      });

      return {
        id: notificationId,
        created: true,
        reason: 'created',
      };
    });
  }

  async function createAnnouncementNotification({
    recipientId,
    announcementId,
    authorId,
    propertyId = '',
    isSystemAnnouncement = false,
  }) {
    validateId(
      announcementId,
      'announcement ID'
    );

    return createNotification({
      recipientId,
      senderId: authorId,
      title: isSystemAnnouncement
        ? 'New VRent announcement'
        : 'New boarding house announcement',
      body: 'Open VRent to view the latest announcement.',
      type: isSystemAnnouncement
        ? 'systemAnnouncement'
        : 'ownerAnnouncement',
      referenceId: announcementId,
      propertyId,
      eventId: `announcement:${announcementId}:published`,
    });
  }

  return Object.freeze({
    createNotification,
    createAnnouncementNotification,
  });
}

module.exports = {
  createNotificationService,
  buildNotificationId,
};
