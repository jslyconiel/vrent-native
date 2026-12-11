const {
  createNotificationService,
} = require('./notification-service.cjs');

const BOOKING_EVENTS = Object.freeze({
  pending: {
    type: 'bookingRequested',
    title: 'New booking application',
    body: 'A renter has submitted a booking application.',
    target: 'owner',
  },

  approved: {
    type: 'bookingApproved',
    title: 'Booking approved',
    body: 'Your booking application has been approved.',
    target: 'renter',
  },

  rejected: {
    type: 'bookingRejected',
    title: 'Booking application update',
    body: 'Your booking application has been declined.',
    target: 'renter',
  },

  cancelled: {
    type: 'bookingCancelled',
    title: 'Booking cancelled',
    body: 'A booking has been cancelled. Open VRent for details.',
    target: 'both',
  },

  active: {
    type: 'bookingActivated',
    title: 'Tenancy activated',
    body: 'Your tenancy is now active.',
    target: 'both',
  },

  completed: {
    type: 'bookingCompleted',
    title: 'Tenancy completed',
    body: 'Your tenancy has been marked as completed.',
    target: 'both',
  },
});

const ALLOWED_TRANSITIONS = Object.freeze({
  pending: ['approved', 'rejected', 'cancelled'],
  approved: ['active', 'cancelled'],
  active: ['completed'],
  rejected: [],
  cancelled: [],
  completed: [],
});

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

function createBookingNotificationService(db) {
  const notifications = createNotificationService(db);

  async function handleBookingChange({
    bookingId,
    before,
    after,
    eventId,
  }) {
    if (!validId(bookingId)) {
      throw new Error('Invalid booking ID.');
    }

    if (!after) {
      return {
        processed: false,
        reason: 'booking_deleted',
      };
    }

    const previousStatus = before?.status ?? null;
    const currentStatus = after.status;

    if (previousStatus === currentStatus) {
      return {
        processed: false,
        reason: 'status_unchanged',
      };
    }

    if (!Object.hasOwn(BOOKING_EVENTS, currentStatus)) {
      return {
        processed: false,
        reason: 'unsupported_status',
      };
    }

    if (before) {
      const allowed =
        ALLOWED_TRANSITIONS[previousStatus] ?? [];

      if (!allowed.includes(currentStatus)) {
        return {
          processed: false,
          reason: 'invalid_transition',
        };
      }

      if (
        before.renterId !== after.renterId ||
        before.ownerId !== after.ownerId ||
        before.roomId !== after.roomId
      ) {
        throw new Error('Booking identity changed.');
      }
    } else if (currentStatus !== 'pending') {
      return {
        processed: false,
        reason: 'invalid_initial_status',
      };
    }

    const renterId = after.renterId;
    const ownerId = after.ownerId;
    const propertyId = after.roomId;

    if (
      !validId(renterId) ||
      !validId(ownerId) ||
      !validId(propertyId) ||
      renterId === ownerId
    ) {
      throw new Error('Invalid booking participants.');
    }

    const [
      propertySnapshot,
      renterSnapshot,
      ownerSnapshot,
    ] = await Promise.all([
      db.collection('rooms').doc(propertyId).get(),
      db.collection('users').doc(renterId).get(),
      db.collection('users').doc(ownerId).get(),
    ]);

    if (
      !propertySnapshot.exists ||
      !renterSnapshot.exists ||
      !ownerSnapshot.exists
    ) {
      return {
        processed: false,
        reason: 'booking_reference_missing',
      };
    }

    const property = propertySnapshot.data();
    const renter = renterSnapshot.data();
    const owner = ownerSnapshot.data();

    if (
      property.ownerId !== ownerId ||
      property.city !== 'Oroquieta City' ||
      renter.role !== 'renter' ||
      owner.role !== 'owner'
    ) {
      return {
        processed: false,
        reason: 'booking_reference_invalid',
      };
    }

    const event = BOOKING_EVENTS[currentStatus];

    const recipients = [];

    if (
      event.target === 'owner' ||
      event.target === 'both'
    ) {
      recipients.push(ownerId);
    }

    if (
      event.target === 'renter' ||
      event.target === 'both'
    ) {
      recipients.push(renterId);
    }

    const results = [];

    for (const recipientId of recipients) {
      const result =
        await notifications.createNotification({
          recipientId,
          senderId: '',
          title: event.title,
          body: event.body,
          type: event.type,
          referenceId: bookingId,
          propertyId,
          eventId:
            `booking:${bookingId}:${currentStatus}`,
        });

      results.push(result);
    }

    return {
      processed: true,
      bookingId,
      previousStatus,
      currentStatus,
      sourceEventId: eventId ?? null,
      created: results.filter(
        (result) => result.created
      ).length,
      results,
    };
  }

  return Object.freeze({
    handleBookingChange,
  });
}

module.exports = {
  createBookingNotificationService,
  BOOKING_EVENTS,
  ALLOWED_TRANSITIONS,
};
