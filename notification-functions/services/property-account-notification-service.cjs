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

function createPropertyAccountNotificationService(db) {
  const notifications = createNotificationService(db);

  async function handlePropertyChange({
    propertyId,
    before,
    after,
    eventId,
  }) {
    if (!validId(propertyId) || !validId(eventId)) {
      throw new Error('Invalid property event.');
    }

    if (!before || !after) {
      return {
        processed: false,
        reason: 'not_property_update',
      };
    }

    if (
      !validId(after.ownerId) ||
      before.ownerId !== after.ownerId ||
      after.city !== 'Oroquieta City'
    ) {
      return {
        processed: false,
        reason: 'invalid_property_identity',
      };
    }

    const ownerSnapshot = await db
      .collection('users')
      .doc(after.ownerId)
      .get();

    if (
      !ownerSnapshot.exists ||
      ownerSnapshot.data().role !== 'owner' ||
      ownerSnapshot.data().isSuspended !== false
    ) {
      return {
        processed: false,
        reason: 'owner_unavailable',
      };
    }

    const events = [];

    if (
      before.isRestricted === false &&
      after.isRestricted === true
    ) {
      events.push({
        type: 'propertyRestricted',
        title: 'Property restricted',
        body:
          'Your property listing has been restricted. ' +
          'Open your property dashboard for details.',
      });
    }

    if (
      before.isRestricted === true &&
      after.isRestricted === false
    ) {
      events.push({
        type: 'accountUpdate',
        title: 'Property restriction lifted',
        body:
          'The restriction on your property has been lifted. ' +
          'Review your listing before publishing.',
      });
    }

    if (events.length === 0) {
      return {
        processed: false,
        reason: 'no_supported_property_change',
      };
    }

    const results = [];

    for (const event of events) {
      results.push(
        await notifications.createNotification({
          recipientId: after.ownerId,
          senderId: '',
          title: event.title,
          body: event.body,
          type: event.type,
          referenceId: propertyId,
          propertyId,
          eventId: JSON.stringify([
            'property',
            propertyId,
            event.type,
            eventId,
          ]),
        })
      );
    }

    return {
      processed: true,
      results,
    };
  }

  async function handleLocationVerificationChange({
    propertyId,
    before,
    after,
    eventId,
  }) {
    if (!validId(propertyId) || !validId(eventId)) {
      throw new Error('Invalid verification event.');
    }

    if (
      !after ||
      after.status !== 'verified' ||
      after.propertyId !== propertyId ||
      !validId(after.ownerId) ||
      after.city !== 'Oroquieta City'
    ) {
      return {
        processed: false,
        reason: 'invalid_verification',
      };
    }

    if (before?.status === 'verified') {
      return {
        processed: false,
        reason: 'already_verified',
      };
    }

    const propertySnapshot = await db
      .collection('rooms')
      .doc(propertyId)
      .get();

    if (!propertySnapshot.exists) {
      return {
        processed: false,
        reason: 'property_not_found',
      };
    }

    const property = propertySnapshot.data();

    if (
      property.ownerId !== after.ownerId ||
      property.city !== 'Oroquieta City' ||
      property.isRestricted !== false ||
      property.latitude !== after.latitude ||
      property.longitude !== after.longitude ||
      property.barangay !== after.barangay ||
      property.location !== after.location
    ) {
      return {
        processed: false,
        reason: 'verification_property_mismatch',
      };
    }

    const result =
      await notifications.createNotification({
        recipientId: after.ownerId,
        senderId: '',
        title: 'Property location verified',
        body:
          'Your property location verification was successful. ' +
          'Review your listing and publication requirements.',
        type: 'propertyVerified',
        referenceId: propertyId,
        propertyId,
        eventId: JSON.stringify([
          'locationVerification',
          propertyId,
          eventId,
        ]),
      });

    return {
      processed: true,
      result,
    };
  }

  async function handleAccountChange({
    userId,
    before,
    after,
    eventId,
  }) {
    if (!validId(userId) || !validId(eventId)) {
      throw new Error('Invalid account event.');
    }

    if (!before || !after) {
      return {
        processed: false,
        reason: 'not_account_update',
      };
    }

    if (after.isSuspended !== false) {
      return {
        processed: false,
        reason: 'account_suspended',
      };
    }

    const events = [];

    if (
      before.role === 'owner' &&
      after.role === 'owner' &&
      before.isVerified === false &&
      after.isVerified === true
    ) {
      events.push({
        key: 'ownerVerified',
        title: 'Owner account verified',
        body:
          'Your owner account has been verified. ' +
          'You can now access eligible property management features.',
      });
    }

    if (
      before.role === 'owner' &&
      after.role === 'owner' &&
      before.isVerified === true &&
      after.isVerified === false
    ) {
      events.push({
        key: 'ownerVerificationRevoked',
        title: 'Owner verification updated',
        body:
          'Your owner verification status has changed. ' +
          'Please review your account status.',
      });
    }

    if (
      before.isSuspended === true &&
      after.isSuspended === false
    ) {
      events.push({
        key: 'accountRestored',
        title: 'Account access restored',
        body:
          'Your VRent account access has been restored.',
      });
    }

    if (events.length === 0) {
      return {
        processed: false,
        reason: 'no_supported_account_change',
      };
    }

    const results = [];

    for (const event of events) {
      results.push(
        await notifications.createNotification({
          recipientId: userId,
          senderId: '',
          title: event.title,
          body: event.body,
          type: 'accountUpdate',
          referenceId: '',
          propertyId: '',
          eventId: JSON.stringify([
            'account',
            userId,
            event.key,
            eventId,
          ]),
        })
      );
    }

    return {
      processed: true,
      results,
    };
  }

  return Object.freeze({
    handlePropertyChange,
    handleLocationVerificationChange,
    handleAccountChange,
  });
}

module.exports = {
  createPropertyAccountNotificationService,
};
