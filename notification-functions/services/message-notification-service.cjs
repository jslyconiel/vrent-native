const {
  createNotificationService,
} = require('./notification-service.cjs');

function validId(value) {
  return (
    typeof value === 'string' &&
    value.length > 0 &&
    value.length <= 500 &&
    value === value.trim() &&
    !value.includes('/') &&
    value !== '.' &&
    value !== '..'
  );
}

function createMessageNotificationService(db) {
  const notifications = createNotificationService(db);

  async function handleMessageCreated({
    conversationId,
    messageId,
  }) {
    if (
      !validId(conversationId) ||
      !validId(messageId)
    ) {
      throw new Error('Invalid message reference.');
    }

    const conversationRef = db
      .collection('conversations')
      .doc(conversationId);

    const messageRef = conversationRef
      .collection('messages')
      .doc(messageId);

    const [
      conversationSnapshot,
      messageSnapshot,
    ] = await Promise.all([
      conversationRef.get(),
      messageRef.get(),
    ]);

    if (
      !conversationSnapshot.exists ||
      !messageSnapshot.exists
    ) {
      return {
        processed: false,
        reason: 'message_reference_missing',
      };
    }

    const conversation = conversationSnapshot.data();
    const message = messageSnapshot.data();

    if (
      message.conversationId !== conversationId ||
      message.type !== 'text' ||
      typeof message.text !== 'string' ||
      message.text.trim().length === 0 ||
      message.text.length > 2000 ||
      !message.createdAt ||
      typeof message.createdAt.toMillis !== 'function'
    ) {
      return {
        processed: false,
        reason: 'invalid_message',
      };
    }

    if (message.readAt != null) {
      return {
        processed: false,
        reason: 'message_already_read',
      };
    }

    const renterId = conversation.renterId;
    const ownerId = conversation.ownerId;
    const propertyId = conversation.propertyId;
    const senderId = message.senderId;

    if (
      !validId(renterId) ||
      !validId(ownerId) ||
      !validId(propertyId) ||
      !validId(senderId) ||
      renterId === ownerId
    ) {
      throw new Error('Invalid conversation participants.');
    }

    if (
      senderId !== renterId &&
      senderId !== ownerId
    ) {
      return {
        processed: false,
        reason: 'sender_not_participant',
      };
    }

    const recipientId = senderId === renterId
      ? ownerId
      : renterId;

    const [
      renterSnapshot,
      ownerSnapshot,
      propertySnapshot,
    ] = await Promise.all([
      db.collection('users').doc(renterId).get(),
      db.collection('users').doc(ownerId).get(),
      db.collection('rooms').doc(propertyId).get(),
    ]);

    if (
      !renterSnapshot.exists ||
      !ownerSnapshot.exists ||
      !propertySnapshot.exists
    ) {
      return {
        processed: false,
        reason: 'conversation_reference_missing',
      };
    }

    const renter = renterSnapshot.data();
    const owner = ownerSnapshot.data();
    const property = propertySnapshot.data();

    if (
      renter.role !== 'renter' ||
      renter.isSuspended !== false ||
      owner.role !== 'owner' ||
      owner.isVerified !== true ||
      owner.isSuspended !== false ||
      property.ownerId !== ownerId ||
      property.city !== 'Oroquieta City' ||
      property.isRestricted !== false
    ) {
      return {
        processed: false,
        reason: 'conversation_access_invalid',
      };
    }

    const result =
      await notifications.createNotification({
        recipientId,
        senderId,
        title: 'New message',
        body: senderId === ownerId
          ? 'You have a new message from a property owner.'
          : 'You have a new message from a renter.',
        type: 'newMessage',
        referenceId: conversationId,
        propertyId,
        eventId: JSON.stringify([
          'message',
          conversationId,
          messageId,
        ]),
      });

    return {
      processed: true,
      conversationId,
      messageId,
      notificationId: result.id,
      created: result.created,
      reason: result.reason,
    };
  }

  return Object.freeze({
    handleMessageCreated,
  });
}

module.exports = {
  createMessageNotificationService,
};
