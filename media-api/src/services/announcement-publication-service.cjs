const {
  FieldValue,
  Timestamp,
} = require('firebase-admin/firestore');

const MAX_RECIPIENTS = 200;

function validId(value) {
  return (
    typeof value === 'string' &&
    /^[A-Za-z0-9_-]{1,128}$/.test(value)
  );
}

function createAnnouncementPublicationService(db) {

  async function publishOwnerAnnouncement({
    announcementId,
    ownerId,
  }) {

    if (
      !validId(announcementId) ||
      !validId(ownerId)
    ) {
      throw new Error('Invalid announcement reference.');
    }

    const announcementRef = db
      .collection('announcements')
      .doc(announcementId);

    const ownerRef = db
      .collection('users')
      .doc(ownerId);

    return db.runTransaction(async (transaction) => {

      const [
        announcementSnapshot,
        ownerSnapshot,
      ] = await Promise.all([
        transaction.get(announcementRef),
        transaction.get(ownerRef),
      ]);

      if (!ownerSnapshot.exists) {
        throw new Error('Owner account not found.');
      }

      const owner = ownerSnapshot.data();

      if (
        owner.role !== 'owner' ||
        owner.isVerified !== true ||
        owner.isSuspended !== false
      ) {
        throw new Error('Owner account is not eligible.');
      }

      if (!announcementSnapshot.exists) {
        throw new Error('Announcement not found.');
      }

      const announcement = announcementSnapshot.data();

      if (
        announcement.authorId !== ownerId ||
        announcement.authorRole !== 'owner' ||
        announcement.audience !== 'propertyTenants'
      ) {
        throw new Error('Announcement access denied.');
      }

      if (announcement.status === 'published') {
        return {
          published: true,
          alreadyPublished: true,
          announcementId,
        };
      }

      if (announcement.status !== 'draft') {
        throw new Error('Only drafts can be published.');
      }

      if (
        typeof announcement.title !== 'string' ||
        announcement.title.trim().length === 0 ||
        announcement.title.length > 150 ||
        typeof announcement.body !== 'string' ||
        announcement.body.trim().length === 0 ||
        announcement.body.length > 5000
      ) {
        throw new Error('Invalid announcement content.');
      }

      if (
        !['normal', 'important', 'urgent']
          .includes(announcement.priority)
      ) {
        throw new Error('Invalid announcement priority.');
      }

      if (
        announcement.expiresAt !== null &&
        (
          !(announcement.expiresAt instanceof Timestamp) ||
          announcement.expiresAt.toMillis() <= Date.now()
        )
      ) {
        throw new Error('Invalid announcement expiration.');
      }

      const propertyId = announcement.propertyId;

      if (!validId(propertyId)) {
        throw new Error('Invalid property reference.');
      }

      const propertyRef = db
        .collection('rooms')
        .doc(propertyId);

      const propertySnapshot =
        await transaction.get(propertyRef);

      if (!propertySnapshot.exists) {
        throw new Error('Property not found.');
      }

      const property = propertySnapshot.data();

      if (
        property.ownerId !== ownerId ||
        property.city !== 'Oroquieta City' ||
        property.isRestricted !== false
      ) {
        throw new Error('Property is not eligible.');
      }

      const bookingQuery = db
        .collection('booking_requests')
        .where('ownerId', '==', ownerId)
        .where('roomId', '==', propertyId)
        .where('status', '==', 'active')
        .limit(MAX_RECIPIENTS + 1);

      const bookingSnapshot =
        await transaction.get(bookingQuery);

      if (bookingSnapshot.size > MAX_RECIPIENTS) {
        throw new Error(
          'Recipient limit exceeded. Publication requires batching.'
        );
      }

      const tenants = new Map();

      for (const document of bookingSnapshot.docs) {

        const booking = document.data();

        if (
          booking.ownerId !== ownerId ||
          booking.roomId !== propertyId ||
          booking.status !== 'active' ||
          !validId(booking.renterId) ||
          booking.renterId === ownerId
        ) {
          continue;
        }

        tenants.set(
          booking.renterId,
          document.id
        );
      }

      const eligibleRecipients = [];

      for (const [renterId, bookingId] of tenants) {

        const renterRef = db
          .collection('users')
          .doc(renterId);

        const renterSnapshot =
          await transaction.get(renterRef);

        if (!renterSnapshot.exists) {
          continue;
        }

        const renter = renterSnapshot.data();

        if (
          renter.role !== 'renter' ||
          renter.isSuspended !== false
        ) {
          continue;
        }

        eligibleRecipients.push({
          renterId,
          bookingId,
        });
      }

      if (eligibleRecipients.length === 0) {
        throw new Error(
          'No eligible active tenants were found.'
        );
      }

      const existingRecipients =
        await transaction.get(
          announcementRef.collection('recipients')
        );

      if (!existingRecipients.empty) {
        throw new Error(
          'Unexpected existing announcement recipients.'
        );
      }

      for (const recipient of eligibleRecipients) {

        const recipientRef = announcementRef
          .collection('recipients')
          .doc(recipient.renterId);

        transaction.create(recipientRef, {
          recipientId: recipient.renterId,
          announcementId,
          propertyId,
          bookingId: recipient.bookingId,
          active: true,
          createdAt: FieldValue.serverTimestamp(),
        });
      }

      transaction.update(announcementRef, {
        status: 'published',
        publishedAt: FieldValue.serverTimestamp(),
        updatedAt: FieldValue.serverTimestamp(),
      });

      return {
        published: true,
        alreadyPublished: false,
        announcementId,
        recipientCount: eligibleRecipients.length,
      };
    });
  }

  return Object.freeze({
    publishOwnerAnnouncement,
  });
}

module.exports = {
  createAnnouncementPublicationService,
};
