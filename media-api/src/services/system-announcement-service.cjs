const {
  FieldValue,
  Timestamp,
} = require('firebase-admin/firestore');

const {
  buildNotificationId,
} = require('./notification-service.cjs');

const MAX_RECIPIENTS = 200;

const VALID_AUDIENCES = [
  'allUsers',
  'allRenters',
  'allOwners',
];

const VALID_PRIORITIES = [
  'normal',
  'important',
  'urgent',
];

function validId(value) {
  return (
    typeof value === 'string' &&
    /^[A-Za-z0-9_-]{1,128}$/.test(value)
  );
}

function audienceRoles(audience) {
  switch (audience) {
    case 'allRenters':
      return ['renter'];

    case 'allOwners':
      return ['owner'];

    case 'allUsers':
      return ['renter', 'owner'];

    default:
      throw new Error('Invalid announcement audience.');
  }
}

function validateAnnouncement(data, adminId, role) {

  if (
    data.authorId !== adminId ||
    data.authorRole !== role
  ) {
    throw new Error('Announcement access denied.');
  }

  if (!VALID_AUDIENCES.includes(data.audience)) {
    throw new Error('Invalid system announcement audience.');
  }

  if (
    data.propertyId !== '' ||
    data.propertyTitle !== ''
  ) {
    throw new Error(
      'System announcements cannot target a property.'
    );
  }

  if (
    typeof data.title !== 'string' ||
    data.title.trim().length === 0 ||
    data.title.length > 150 ||
    typeof data.body !== 'string' ||
    data.body.trim().length === 0 ||
    data.body.length > 5000
  ) {
    throw new Error('Invalid announcement content.');
  }

  if (!VALID_PRIORITIES.includes(data.priority)) {
    throw new Error('Invalid announcement priority.');
  }

  if (
    data.expiresAt !== null &&
    (
      !(data.expiresAt instanceof Timestamp) ||
      data.expiresAt.toMillis() <= Date.now()
    )
  ) {
    throw new Error('Invalid announcement expiration.');
  }
}

function createSystemAnnouncementService(db) {

  async function publishSystemAnnouncement({
    announcementId,
    adminId,
  }) {

    if (
      !validId(announcementId) ||
      !validId(adminId)
    ) {
      throw new Error('Invalid announcement reference.');
    }

    const announcementRef = db
      .collection('announcements')
      .doc(announcementId);

    const adminRef = db
      .collection('users')
      .doc(adminId);

    return db.runTransaction(async (transaction) => {

      const [
        adminSnapshot,
        announcementSnapshot,
      ] = await Promise.all([
        transaction.get(adminRef),
        transaction.get(announcementRef),
      ]);

      if (!adminSnapshot.exists) {
        throw new Error('Administrator account not found.');
      }

      const admin = adminSnapshot.data();

      if (
        !['admin', 'super_admin'].includes(admin.role) ||
        admin.isSuspended !== false
      ) {
        throw new Error('Administrator access denied.');
      }

      if (!announcementSnapshot.exists) {
        throw new Error('Announcement not found.');
      }

      const announcement = announcementSnapshot.data();

      validateAnnouncement(
        announcement,
        adminId,
        admin.role
      );

      if (announcement.status === 'published') {
        return {
          published: true,
          alreadyPublished: true,
          announcementId,
        };
      }

      if (
        announcement.status !== 'draft' ||
        announcement.publishedAt !== null
      ) {
        throw new Error('Only valid drafts can be published.');
      }

      const roles = audienceRoles(
        announcement.audience
      );

      const recipientQuery = db
        .collection('users')
        .where('role', 'in', roles)
        .where('isSuspended', '==', false)
        .limit(MAX_RECIPIENTS + 1);

      const recipientSnapshot =
        await transaction.get(recipientQuery);

      if (recipientSnapshot.size > MAX_RECIPIENTS) {
        throw new Error(
          'Recipient limit exceeded. Batched delivery is required.'
        );
      }

      const recipients = [];

      for (const document of recipientSnapshot.docs) {

        const user = document.data();

        if (
          !validId(document.id) ||
          document.id === adminId ||
          !roles.includes(user.role) ||
          user.isSuspended !== false
        ) {
          continue;
        }

        recipients.push(document.id);
      }

      if (recipients.length === 0) {
        throw new Error('No eligible recipients found.');
      }

      const notificationReferences = recipients.map(
        (recipientId) => {

          const notificationId = buildNotificationId({
            recipientId,
            type: 'systemAnnouncement',
            eventId:
              `announcement:${announcementId}:published`,
          });

          return {
            recipientId,
            reference: db
              .collection('notifications')
              .doc(notificationId),
          };
        }
      );

      const existingNotifications = await Promise.all(
        notificationReferences.map(
          (item) => transaction.get(item.reference)
        )
      );

      let notificationCount = 0;

      for (
        let index = 0;
        index < notificationReferences.length;
        index++
      ) {

        if (existingNotifications[index].exists) {
          continue;
        }

        const item = notificationReferences[index];

        transaction.create(item.reference, {
          recipientId: item.recipientId,
          senderId: adminId,
          title: 'VRent announcement',
          body:
            'A new official announcement is available.',
          type: 'systemAnnouncement',
          referenceId: announcementId,
          propertyId: '',
          createdAt: FieldValue.serverTimestamp(),
          readAt: null,
        });

        notificationCount++;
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
        recipientCount: recipients.length,
        notificationCount,
      };
    });
  }

  return Object.freeze({
    publishSystemAnnouncement,
  });
}

module.exports = {
  createSystemAnnouncementService,
};
