const crypto = require('node:crypto');

const {
  FieldValue,
  Timestamp,
} = require('firebase-admin/firestore');

const {
  buildReferenceLockId,
  normalizeReference,
} = require('./payment-submission-service.cjs');

const SUPPORTED_CITY = 'Oroquieta City';

const VALID_METHODS = [
  'cash',
  'gcash',
  'maya',
  'bankTransfer',
];

const VALID_TYPES = [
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

function validText(value, maximum = 500) {
  return (
    typeof value === 'string' &&
    value.trim().length > 0 &&
    value.length <= maximum
  );
}

function buildReceiptId(paymentId) {
  return crypto
    .createHash('sha256')
    .update(JSON.stringify(['receipt', paymentId]))
    .digest('hex');
}

function buildReceiptNumber(paymentId) {
  return `VR-${buildReceiptId(paymentId).toUpperCase()}`;
}

function buildDecisionAuditId(paymentId, requestId) {
  return crypto
    .createHash('sha256')
    .update(
      JSON.stringify([
        paymentId,
        requestId,
        'paymentDecision',
      ])
    )
    .digest('hex');
}

function createPaymentVerificationService(db) {

  async function reviewPayment({
    ownerId,
    paymentId,
    requestId,
    decision,
    rejectionReason = '',
    expectedSubmittedAt,
  }) {

    if (
      !validId(ownerId) ||
      !validId(paymentId) ||
      !validId(requestId)
    ) {
      throw new Error('Invalid payment review request.');
    }

    if (!['verify', 'reject'].includes(decision)) {
      throw new Error('Invalid payment decision.');
    }

    if (!(expectedSubmittedAt instanceof Timestamp)) {
      throw new Error('Submission version is required.');
    }

    if (typeof rejectionReason !== 'string') {
      throw new Error('Invalid rejection reason.');
    }

    const reason = rejectionReason.trim();

    if (
      decision === 'reject' &&
      !validText(reason, 500)
    ) {
      throw new Error('A rejection reason is required.');
    }

    if (decision === 'verify' && reason !== '') {
      throw new Error('Unexpected rejection reason.');
    }

    const ownerRef = db
      .collection('users')
      .doc(ownerId);

    const paymentRef = db
      .collection('payments')
      .doc(paymentId);

    const receiptId = buildReceiptId(paymentId);

    const receiptRef = db
      .collection('receipts')
      .doc(receiptId);

    const auditRef = db
      .collection('payment_audit_logs')
      .doc(
        buildDecisionAuditId(paymentId, requestId)
      );

    return db.runTransaction(async (transaction) => {

      const [
        ownerSnapshot,
        paymentSnapshot,
        receiptSnapshot,
        auditSnapshot,
      ] = await Promise.all([
        transaction.get(ownerRef),
        transaction.get(paymentRef),
        transaction.get(receiptRef),
        transaction.get(auditRef),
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

      if (!paymentSnapshot.exists) {
        throw new Error('Payment record not found.');
      }

      const payment = paymentSnapshot.data();

      if (
        payment.ownerId !== ownerId ||
        !validId(payment.renterId) ||
        !validId(payment.bookingId) ||
        !validId(payment.propertyId) ||
        payment.renterId === ownerId
      ) {
        throw new Error('Payment access denied.');
      }

      // Handle repeated requests safely.

      if (auditSnapshot.exists) {

        const audit = auditSnapshot.data();

        if (
          audit.actorId !== ownerId ||
          audit.paymentId !== paymentId ||
          audit.decision !== decision ||
          audit.rejectionReason !== reason ||
          !(audit.reviewedSubmittedAt instanceof Timestamp) ||
          !audit.reviewedSubmittedAt.isEqual(expectedSubmittedAt)
        ) {
          throw new Error('Conflicting review request.');
        }

        if (
          decision === 'verify' &&
          (
            payment.status !== 'verified' ||
            payment.receiptId !== receiptId ||
            !receiptSnapshot.exists ||
            receiptSnapshot.data().paymentId !== paymentId
          )
        ) {
          throw new Error('Receipt reconciliation required.');
        }

        return {
          success: true,
          alreadyReviewed: true,
          paymentId,
          status: payment.status,
          receiptId: payment.receiptId || '',
        };
      }

      if (payment.status !== 'submitted') {
        throw new Error(
          'Only submitted payments can be reviewed.'
        );
      }

      if (
        !(payment.submittedAt instanceof Timestamp) ||
        !payment.submittedAt.isEqual(expectedSubmittedAt)
      ) {
        throw new Error(
          'Payment submission changed. Refresh before reviewing.'
        );
      }

      if (
        payment.verifiedAt !== null ||
        payment.verifiedBy !== '' ||
        payment.receiptId !== '' ||
        receiptSnapshot.exists
      ) {
        throw new Error(
          'Payment record requires reconciliation.'
        );
      }

      if (
        !Number.isSafeInteger(payment.amountCentavos) ||
        payment.amountCentavos <= 0 ||
        payment.amountCentavos > 100000000 ||
        payment.currency !== 'PHP' ||
        !VALID_TYPES.includes(payment.type) ||
        !VALID_METHODS.includes(payment.method)
      ) {
        throw new Error('Invalid payment record.');
      }

      if (
        typeof payment.billingPeriod !== 'string' ||
        (
          payment.type === 'monthlyRent' &&
          !/^\d{4}-(0[1-9]|1[0-2])$/.test(
            payment.billingPeriod
          )
        )
      ) {
        throw new Error('Invalid billing period.');
      }

      const reference = normalizeReference(
        payment.method,
        payment.referenceNumber
      );

      if (reference !== payment.referenceNumber) {
        throw new Error('Invalid stored payment reference.');
      }

      const renterRef = db
        .collection('users')
        .doc(payment.renterId);

      const bookingRef = db
        .collection('booking_requests')
        .doc(payment.bookingId);

      const propertyRef = db
        .collection('rooms')
        .doc(payment.propertyId);

      const [
        renterSnapshot,
        bookingSnapshot,
        propertySnapshot,
      ] = await Promise.all([
        transaction.get(renterRef),
        transaction.get(bookingRef),
        transaction.get(propertyRef),
      ]);

      if (
        !renterSnapshot.exists ||
        !bookingSnapshot.exists ||
        !propertySnapshot.exists
      ) {
        throw new Error(
          'Associated tenancy information unavailable.'
        );
      }

      const renter = renterSnapshot.data();
      const booking = bookingSnapshot.data();
      const property = propertySnapshot.data();

      if (renter.role !== 'renter') {
        throw new Error('Invalid renter account.');
      }

      if (
        booking.ownerId !== ownerId ||
        booking.renterId !== payment.renterId ||
        booking.roomId !== payment.propertyId ||
        !['active', 'completed'].includes(booking.status)
      ) {
        throw new Error('Invalid tenancy association.');
      }

      if (
        property.ownerId !== ownerId ||
        property.city !== SUPPORTED_CITY ||
        property.isRestricted !== false
      ) {
        throw new Error('Property unavailable.');
      }

      if (
        !validText(payment.ownerName) ||
        !validText(payment.renterName) ||
        !validText(payment.propertyTitle) ||
        !validText(property.location)
      ) {
        throw new Error('Incomplete receipt information.');
      }

      if (payment.method !== 'cash') {

        const lockId = buildReferenceLockId({
          ownerId,
          method: payment.method,
          referenceNumber: reference,
        });

        const lockRef = db
          .collection('payment_reference_locks')
          .doc(lockId);

        const lockSnapshot =
          await transaction.get(lockRef);

        if (!lockSnapshot.exists) {
          throw new Error('Payment reference lock missing.');
        }

        const lock = lockSnapshot.data();

        if (
          lock.paymentId !== paymentId ||
          lock.ownerId !== ownerId ||
          lock.renterId !== payment.renterId ||
          lock.method !== payment.method
        ) {
          throw new Error('Payment reference conflict.');
        }
      }

      // All transaction reads are complete.

      const newStatus =
        decision === 'verify'
          ? 'verified'
          : 'rejected';

      if (decision === 'verify') {

        transaction.create(receiptRef, {

          receiptNumber: buildReceiptNumber(paymentId),

          paymentId,
          bookingId: payment.bookingId,

          propertyId: payment.propertyId,
          propertyTitle: payment.propertyTitle,
          propertyAddress: property.location.trim(),

          city: SUPPORTED_CITY,

          renterId: payment.renterId,
          renterName: payment.renterName,

          ownerId,
          ownerName: payment.ownerName,

          amountCentavos: payment.amountCentavos,
          currency: 'PHP',

          paymentType: payment.type,
          paymentMethod: payment.method,

          billingPeriod: payment.billingPeriod,
          referenceNumber: reference,

          issuedBy: ownerId,

          issuedAt: FieldValue.serverTimestamp(),
        });

        transaction.update(paymentRef, {

          status: 'verified',

          verifiedBy: ownerId,
          verifiedAt: FieldValue.serverTimestamp(),

          receiptId,

          rejectionReason: '',

          updatedAt: FieldValue.serverTimestamp(),
        });

      } else {

        transaction.update(paymentRef, {

          status: 'rejected',

          rejectionReason: reason,

          verifiedBy: '',
          verifiedAt: null,
          receiptId: '',

          updatedAt: FieldValue.serverTimestamp(),
        });
      }

      transaction.create(auditRef, {

        paymentId,
        bookingId: payment.bookingId,
        propertyId: payment.propertyId,

        actorId: ownerId,
        actorRole: 'owner',

        action:
          decision === 'verify'
            ? 'paymentVerified'
            : 'paymentRejected',

        decision,

        previousStatus: 'submitted',
        newStatus,

        reviewedSubmittedAt: expectedSubmittedAt,

        amountCentavos: payment.amountCentavos,
        currency: 'PHP',

        method: payment.method,

        rejectionReason: reason,

        receiptId:
          decision === 'verify' ? receiptId : '',

        createdAt: FieldValue.serverTimestamp(),
      });

      return {
        success: true,
        alreadyReviewed: false,
        paymentId,
        status: newStatus,
        receiptId:
          decision === 'verify' ? receiptId : '',
      };
    });
  }

  return Object.freeze({
    reviewPayment,
  });
}

module.exports = {
  createPaymentVerificationService,
  buildReceiptId,
  buildReceiptNumber,
  buildDecisionAuditId,
};
