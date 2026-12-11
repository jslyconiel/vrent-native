const crypto = require('node:crypto');

const {
  FieldValue,
} = require('firebase-admin/firestore');

const PAYMENT_METHODS = [
  'cash',
  'gcash',
  'maya',
  'bankTransfer',
];

const SUPPORTED_CITY = 'Oroquieta City';

function validId(value) {
  return (
    typeof value === 'string' &&
    /^[A-Za-z0-9_-]{1,128}$/.test(value)
  );
}

function normalizeReference(method, referenceNumber) {

  if (typeof referenceNumber !== 'string') {
    throw new Error('Invalid payment reference.');
  }

  const reference = referenceNumber
    .trim()
    .toUpperCase();

  if (method === 'cash') {

    if (reference !== '') {
      throw new Error(
        'Cash payments do not require a reference number.'
      );
    }

    return '';
  }

  if (
    reference.length < 4 ||
    reference.length > 150 ||
    !/^[A-Z0-9 -]+$/.test(reference)
  ) {
    throw new Error('Invalid payment reference number.');
  }

  const normalized = reference.replace(/[ -]/g, '');

  if (normalized.length < 4) {
    throw new Error('Invalid payment reference number.');
  }

  return normalized;
}

function buildReferenceLockId({
  ownerId,
  method,
  referenceNumber,
}) {

  if (method === 'cash') {
    return null;
  }

  return crypto
    .createHash('sha256')
    .update(
      JSON.stringify([
        ownerId,
        method,
        normalizeReference(method, referenceNumber),
      ])
    )
    .digest('hex');
}

function buildSubmissionAuditId(paymentId, requestId) {

  return crypto
    .createHash('sha256')
    .update(
      JSON.stringify([
        paymentId,
        requestId,
        'paymentSubmitted',
      ])
    )
    .digest('hex');
}

function createPaymentSubmissionService(db) {

  async function submitPayment({
    renterId,
    paymentId,
    requestId,
    method,
    referenceNumber = '',
  }) {

    if (
      !validId(renterId) ||
      !validId(paymentId) ||
      !validId(requestId)
    ) {
      throw new Error('Invalid payment request.');
    }

    if (!PAYMENT_METHODS.includes(method)) {
      throw new Error('Unsupported payment method.');
    }

    const reference = normalizeReference(
      method,
      referenceNumber
    );

    const renterRef = db
      .collection('users')
      .doc(renterId);

    const paymentRef = db
      .collection('payments')
      .doc(paymentId);

    const auditRef = db
      .collection('payment_audit_logs')
      .doc(
        buildSubmissionAuditId(paymentId, requestId)
      );

    return db.runTransaction(async (transaction) => {

      const [
        renterSnapshot,
        paymentSnapshot,
        auditSnapshot,
      ] = await Promise.all([
        transaction.get(renterRef),
        transaction.get(paymentRef),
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
        throw new Error('Renter access denied.');
      }

      if (!paymentSnapshot.exists) {
        throw new Error('Payment record not found.');
      }

      const payment = paymentSnapshot.data();

      if (
        payment.renterId !== renterId ||
        !validId(payment.ownerId) ||
        !validId(payment.bookingId) ||
        !validId(payment.propertyId) ||
        payment.ownerId === renterId
      ) {
        throw new Error('Payment access denied.');
      }

      if (
        !Number.isSafeInteger(payment.amountCentavos) ||
        payment.amountCentavos <= 0 ||
        payment.amountCentavos > 100000000 ||
        payment.currency !== 'PHP'
      ) {
        throw new Error('Invalid payment record.');
      }

      // Handle retries without submitting twice.

      if (auditSnapshot.exists) {

        const audit = auditSnapshot.data();

        if (
          audit.actorId !== renterId ||
          audit.paymentId !== paymentId ||
          audit.method !== method ||
          audit.referenceNumber !== reference ||
          audit.action !== 'paymentSubmitted'
        ) {
          throw new Error('Conflicting submission request.');
        }

        return {
          success: true,
          alreadySubmitted: true,
          paymentId,
          status: payment.status,
        };
      }

      if (
        !['pending', 'rejected'].includes(payment.status)
      ) {
        throw new Error(
          'This payment cannot be submitted.'
        );
      }

      if (
        payment.verifiedAt !== null ||
        payment.verifiedBy !== '' ||
        payment.receiptId !== ''
      ) {
        throw new Error(
          'Payment record requires reconciliation.'
        );
      }

      const ownerRef = db
        .collection('users')
        .doc(payment.ownerId);

      const bookingRef = db
        .collection('booking_requests')
        .doc(payment.bookingId);

      const propertyRef = db
        .collection('rooms')
        .doc(payment.propertyId);

      const [
        ownerSnapshot,
        bookingSnapshot,
        propertySnapshot,
      ] = await Promise.all([
        transaction.get(ownerRef),
        transaction.get(bookingRef),
        transaction.get(propertyRef),
      ]);

      if (
        !ownerSnapshot.exists ||
        !bookingSnapshot.exists ||
        !propertySnapshot.exists
      ) {
        throw new Error(
          'Associated tenancy information unavailable.'
        );
      }

      const owner = ownerSnapshot.data();
      const booking = bookingSnapshot.data();
      const property = propertySnapshot.data();

      if (
        owner.role !== 'owner' ||
        owner.isVerified !== true ||
        owner.isSuspended !== false
      ) {
        throw new Error('Owner account unavailable.');
      }

      if (
        booking.renterId !== renterId ||
        booking.ownerId !== payment.ownerId ||
        booking.roomId !== payment.propertyId ||
        !['active', 'completed'].includes(booking.status)
      ) {
        throw new Error('Invalid tenancy association.');
      }

      if (
        property.ownerId !== payment.ownerId ||
        property.city !== SUPPORTED_CITY ||
        property.isRestricted !== false
      ) {
        throw new Error('Property unavailable.');
      }

      const lockId = buildReferenceLockId({
        ownerId: payment.ownerId,
        method,
        referenceNumber: reference,
      });

      let lockRef = null;
      let lockSnapshot = null;

      if (lockId !== null) {

        lockRef = db
          .collection('payment_reference_locks')
          .doc(lockId);

        lockSnapshot = await transaction.get(lockRef);

        if (lockSnapshot.exists) {

          const lock = lockSnapshot.data();

          if (
            lock.paymentId !== paymentId ||
            lock.renterId !== renterId ||
            lock.ownerId !== payment.ownerId ||
            lock.method !== method
          ) {
            throw new Error(
              'Payment reference has already been used.'
            );
          }
        }
      }

      // All transaction reads are complete.

      if (lockRef && !lockSnapshot.exists) {

        transaction.create(lockRef, {

          paymentId,
          renterId,

          ownerId: payment.ownerId,

          method,

          createdAt: FieldValue.serverTimestamp(),
        });
      }

      transaction.update(paymentRef, {

        method,

        referenceNumber: reference,

        status: 'submitted',

        rejectionReason: '',

        submittedAt: FieldValue.serverTimestamp(),

        updatedAt: FieldValue.serverTimestamp(),
      });

      transaction.create(auditRef, {

        paymentId,

        bookingId: payment.bookingId,

        propertyId: payment.propertyId,

        actorId: renterId,
        actorRole: 'renter',

        action: 'paymentSubmitted',

        previousStatus: payment.status,
        newStatus: 'submitted',

        method,
        referenceNumber: reference,

        amountCentavos: payment.amountCentavos,
        currency: 'PHP',

        createdAt: FieldValue.serverTimestamp(),
      });

      return {
        success: true,
        alreadySubmitted: false,
        paymentId,
        status: 'submitted',
      };
    });
  }

  return Object.freeze({
    submitPayment,
  });
}

module.exports = {
  createPaymentSubmissionService,
  normalizeReference,
  buildReferenceLockId,
  buildSubmissionAuditId,
};
