const crypto = require('node:crypto');

const {
  FieldValue,
  Timestamp,
} = require('firebase-admin/firestore');

const SUPPORTED_CITY = 'Oroquieta City';

const MAX_AMOUNT_CENTAVOS = 100000000;

const PAYMENT_TYPES = [
  'monthlyRent',
  'securityDeposit',
  'advanceRent',
  'utilities',
  'other',
];

function validId(value) {
  return (
    typeof value === 'string' &&
    /^[A-Za-z0-9_-]{1,128}$/.test(value)
  );
}

function validText(value, maximum = 200) {
  return (
    typeof value === 'string' &&
    value.trim().length > 0 &&
    value.length <= maximum
  );
}

function validBillingPeriod(value) {
  return (
    typeof value === 'string' &&
    /^\d{4}-(0[1-9]|1[0-2])$/.test(value)
  );
}

function buildBillingId({
  bookingId,
  type,
  billingPeriod,
  requestId,
}) {

  const identity =
    type === 'monthlyRent'
      ? [bookingId, type, billingPeriod]
      : [bookingId, type, requestId];

  return crypto
    .createHash('sha256')
    .update(JSON.stringify(identity))
    .digest('hex');
}

function createBillingService(db) {

  async function createBill({
    ownerId,
    bookingId,
    requestId,
    amountCentavos,
    type,
    billingPeriod = '',
    dueAt,
  }) {

    if (
      !validId(ownerId) ||
      !validId(bookingId) ||
      !validId(requestId)
    ) {
      throw new Error('Invalid billing reference.');
    }

    if (
      !Number.isSafeInteger(amountCentavos) ||
      amountCentavos <= 0 ||
      amountCentavos > MAX_AMOUNT_CENTAVOS
    ) {
      throw new Error('Invalid billing amount.');
    }

    if (!PAYMENT_TYPES.includes(type)) {
      throw new Error('Invalid payment type.');
    }

    if (
      type === 'monthlyRent' &&
      !validBillingPeriod(billingPeriod)
    ) {
      throw new Error('Monthly billing period is required.');
    }

    if (
      billingPeriod !== '' &&
      !validBillingPeriod(billingPeriod)
    ) {
      throw new Error('Invalid billing period.');
    }

    if (!(dueAt instanceof Timestamp)) {
      throw new Error('Invalid payment due date.');
    }

    const billingId = buildBillingId({
      bookingId,
      type,
      billingPeriod,
      requestId,
    });

    const paymentRef = db
      .collection('payments')
      .doc(billingId);

    const billingLockRef = db
      .collection('payment_billing_locks')
      .doc(billingId);

    const ownerRef = db
      .collection('users')
      .doc(ownerId);

    const bookingRef = db
      .collection('booking_requests')
      .doc(bookingId);

    const auditRef = db
      .collection('payment_audit_logs')
      .doc(`${billingId}_created`);

    return db.runTransaction(async (transaction) => {

      const [
        ownerSnapshot,
        bookingSnapshot,
        paymentSnapshot,
        lockSnapshot,
      ] = await Promise.all([
        transaction.get(ownerRef),
        transaction.get(bookingRef),
        transaction.get(paymentRef),
        transaction.get(billingLockRef),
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
        throw new Error('Verified owner access required.');
      }

      if (!bookingSnapshot.exists) {
        throw new Error('Tenancy record not found.');
      }

      const booking = bookingSnapshot.data();

      if (
        booking.ownerId !== ownerId ||
        !validId(booking.renterId) ||
        !validId(booking.roomId) ||
        booking.renterId === ownerId
      ) {
        throw new Error('Tenancy access denied.');
      }

      if (paymentSnapshot.exists || lockSnapshot.exists) {

        if (
          !paymentSnapshot.exists ||
          !lockSnapshot.exists
        ) {
          throw new Error(
            'Billing records require reconciliation.'
          );
        }

        const existing = paymentSnapshot.data();
        const lock = lockSnapshot.data();

        if (
          existing.ownerId !== ownerId ||
          existing.bookingId !== bookingId ||
          existing.renterId !== booking.renterId ||
          existing.propertyId !== booking.roomId ||
          existing.amountCentavos !== amountCentavos ||
          existing.type !== type ||
          existing.billingPeriod !== billingPeriod ||
          !(existing.dueAt instanceof Timestamp) ||
          !existing.dueAt.isEqual(dueAt) ||
          lock.paymentId !== billingId ||
          lock.ownerId !== ownerId ||
          lock.bookingId !== bookingId
        ) {
          throw new Error(
            'A conflicting billing record already exists.'
          );
        }

        return {
          success: true,
          alreadyCreated: true,
          paymentId: billingId,
          status: existing.status,
        };
      }

      if (booking.status !== 'active') {
        throw new Error('An active tenancy is required.');
      }

      const now = Date.now();

      const maximumDueDate =
        now + 366 * 24 * 60 * 60 * 1000;

      if (
        dueAt.toMillis() <= now ||
        dueAt.toMillis() > maximumDueDate
      ) {
        throw new Error(
          'Due date must be within the next year.'
        );
      }

      const renterRef = db
        .collection('users')
        .doc(booking.renterId);

      const propertyRef = db
        .collection('rooms')
        .doc(booking.roomId);

      const [
        renterSnapshot,
        propertySnapshot,
        auditSnapshot,
      ] = await Promise.all([
        transaction.get(renterRef),
        transaction.get(propertyRef),
        transaction.get(auditRef),
      ]);

      if (!renterSnapshot.exists) {
        throw new Error('Renter account not found.');
      }

      const renter = renterSnapshot.data();

      if (
        renter.role !== 'renter' ||
        renter.isSuspended !== false
      ) {
        throw new Error('Renter account unavailable.');
      }

      if (!propertySnapshot.exists) {
        throw new Error('Property not found.');
      }

      const property = propertySnapshot.data();

      if (
        property.ownerId !== ownerId ||
        property.city !== SUPPORTED_CITY ||
        property.isRestricted !== false
      ) {
        throw new Error('Property unavailable for billing.');
      }

      if (
        !validText(owner.fullName) ||
        !validText(renter.fullName) ||
        !validText(property.title)
      ) {
        throw new Error('Incomplete billing information.');
      }

      if (auditSnapshot.exists) {
        throw new Error(
          'Billing audit record requires reconciliation.'
        );
      }

      transaction.create(paymentRef, {

        bookingId,

        propertyId: booking.roomId,
        propertyTitle: property.title.trim(),

        renterId: booking.renterId,
        renterName: renter.fullName.trim(),

        ownerId,
        ownerName: owner.fullName.trim(),

        amountCentavos,
        currency: 'PHP',

        type,
        method: 'unknown',
        status: 'pending',

        billingPeriod,

        referenceNumber: '',
        rejectionReason: '',
        verifiedBy: '',
        receiptId: '',

        dueAt,

        createdAt: FieldValue.serverTimestamp(),
        updatedAt: FieldValue.serverTimestamp(),

        submittedAt: null,
        verifiedAt: null,
      });

      transaction.create(billingLockRef, {

        paymentId: billingId,

        bookingId,
        ownerId,

        renterId: booking.renterId,
        propertyId: booking.roomId,

        type,
        billingPeriod,
        requestId,

        createdAt: FieldValue.serverTimestamp(),
      });

      transaction.create(auditRef, {

        paymentId: billingId,
        bookingId,

        propertyId: booking.roomId,

        actorId: ownerId,
        actorRole: 'owner',

        action: 'billCreated',

        previousStatus: null,
        newStatus: 'pending',

        amountCentavos,
        currency: 'PHP',

        createdAt: FieldValue.serverTimestamp(),
      });

      return {
        success: true,
        alreadyCreated: false,
        paymentId: billingId,
        status: 'pending',
      };
    });
  }

  return Object.freeze({
    createBill,
  });
}

module.exports = {
  createBillingService,
  buildBillingId,
};
