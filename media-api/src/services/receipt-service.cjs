const {
  Timestamp,
} = require('firebase-admin/firestore');

const {
  buildReceiptId,
  buildReceiptNumber,
} = require('./payment-verification-service.cjs');

const SUPPORTED_CITY = 'Oroquieta City';

const VALID_TYPES = [
  'monthlyRent',
  'securityDeposit',
  'advanceRent',
  'utilities',
  'other',
];

const VALID_METHODS = [
  'cash',
  'gcash',
  'maya',
  'bankTransfer',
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

function canAccessReceipt({
  userId,
  user,
  receipt,
}) {

  if (!user || user.isSuspended !== false) {
    return false;
  }

  if (user.role === 'superAdmin') {
    return true;
  }

  if (user.role === 'renter') {
    return receipt.renterId === userId;
  }

  if (user.role === 'owner') {
    return receipt.ownerId === userId;
  }

  return false;
}

function validateReceiptIntegrity({
  receiptId,
  receipt,
  payment,
}) {

  if (!receipt || !payment) {
    throw new Error('Receipt information unavailable.');
  }

  if (
    !validId(receipt.paymentId) ||
    !validId(receipt.bookingId) ||
    !validId(receipt.propertyId) ||
    !validId(receipt.renterId) ||
    !validId(receipt.ownerId) ||
    receipt.renterId === receipt.ownerId
  ) {
    throw new Error('Invalid receipt references.');
  }

  if (
    receiptId !== buildReceiptId(receipt.paymentId) ||
    receipt.receiptNumber !==
      buildReceiptNumber(receipt.paymentId)
  ) {
    throw new Error('Invalid receipt identity.');
  }

  if (
    payment.status !== 'verified' ||
    payment.receiptId !== receiptId ||
    payment.verifiedBy !== receipt.ownerId ||
    receipt.issuedBy !== receipt.ownerId
  ) {
    throw new Error('Payment verification mismatch.');
  }

  if (
    receipt.bookingId !== payment.bookingId ||
    receipt.propertyId !== payment.propertyId ||
    receipt.propertyTitle !== payment.propertyTitle ||
    receipt.renterId !== payment.renterId ||
    receipt.renterName !== payment.renterName ||
    receipt.ownerId !== payment.ownerId ||
    receipt.ownerName !== payment.ownerName
  ) {
    throw new Error('Receipt participant mismatch.');
  }

  if (
    !Number.isSafeInteger(receipt.amountCentavos) ||
    receipt.amountCentavos <= 0 ||
    receipt.amountCentavos > 100000000 ||
    receipt.amountCentavos !== payment.amountCentavos ||
    receipt.currency !== 'PHP' ||
    payment.currency !== 'PHP'
  ) {
    throw new Error('Receipt amount mismatch.');
  }

  if (
    !VALID_TYPES.includes(receipt.paymentType) ||
    !VALID_METHODS.includes(receipt.paymentMethod) ||
    receipt.paymentType !== payment.type ||
    receipt.paymentMethod !== payment.method ||
    receipt.billingPeriod !== payment.billingPeriod ||
    receipt.referenceNumber !== payment.referenceNumber
  ) {
    throw new Error('Receipt payment details mismatch.');
  }

  if (
    typeof receipt.billingPeriod !== 'string' ||
    (
      receipt.billingPeriod !== '' &&
      !/^\d{4}-(0[1-9]|1[0-2])$/.test(
        receipt.billingPeriod
      )
    ) ||
    (
      receipt.paymentType === 'monthlyRent' &&
      receipt.billingPeriod === ''
    )
  ) {
    throw new Error('Invalid receipt billing period.');
  }

  if (
    typeof receipt.referenceNumber !== 'string' ||
    receipt.referenceNumber.length > 150
  ) {
    throw new Error('Invalid payment reference.');
  }

  if (receipt.paymentMethod === 'cash') {

    if (receipt.referenceNumber !== '') {
      throw new Error('Unexpected cash payment reference.');
    }

  } else if (
    !/^[A-Z0-9]{4,150}$/.test(receipt.referenceNumber)
  ) {
    throw new Error('Invalid electronic payment reference.');
  }

  if (
    receipt.city !== SUPPORTED_CITY ||
    !validText(receipt.propertyTitle) ||
    !validText(receipt.propertyAddress) ||
    !validText(receipt.renterName) ||
    !validText(receipt.ownerName)
  ) {
    throw new Error('Invalid receipt information.');
  }

  if (
    !(receipt.issuedAt instanceof Timestamp) ||
    !(payment.verifiedAt instanceof Timestamp) ||
    !(payment.submittedAt instanceof Timestamp) ||
    !(payment.createdAt instanceof Timestamp) ||
    !(payment.updatedAt instanceof Timestamp)
  ) {
    throw new Error('Invalid receipt timestamps.');
  }

  if (
    !receipt.issuedAt.isEqual(payment.verifiedAt) ||
    receipt.issuedAt.toMillis() <
      payment.submittedAt.toMillis() ||
    payment.submittedAt.toMillis() <
      payment.createdAt.toMillis() ||
    payment.verifiedAt.toMillis() >
      payment.updatedAt.toMillis()
  ) {
    throw new Error('Receipt timestamp mismatch.');
  }

  return true;
}

function serializeReceipt(receiptId, receipt) {

  return {
    id: receiptId,

    receiptNumber: receipt.receiptNumber,

    paymentId: receipt.paymentId,
    bookingId: receipt.bookingId,

    propertyId: receipt.propertyId,
    propertyTitle: receipt.propertyTitle,
    propertyAddress: receipt.propertyAddress,
    city: receipt.city,

    renterId: receipt.renterId,
    renterName: receipt.renterName,

    ownerId: receipt.ownerId,
    ownerName: receipt.ownerName,

    amountCentavos: receipt.amountCentavos,
    currency: receipt.currency,

    paymentType: receipt.paymentType,
    paymentMethod: receipt.paymentMethod,

    billingPeriod: receipt.billingPeriod,
    referenceNumber: receipt.referenceNumber,

    issuedBy: receipt.issuedBy,

    issuedAt: receipt.issuedAt
      .toDate()
      .toISOString(),

    documentType: 'paymentAcknowledgment',
  };
}

function createReceiptService(db) {

  async function getVerifiedReceipt({
    userId,
    receiptId,
  }) {

    if (!validId(userId) || !validId(receiptId)) {
      throw new Error('Invalid receipt request.');
    }

    const userRef = db
      .collection('users')
      .doc(userId);

    const receiptRef = db
      .collection('receipts')
      .doc(receiptId);

    return db.runTransaction(async (transaction) => {

      const [
        userSnapshot,
        receiptSnapshot,
      ] = await Promise.all([
        transaction.get(userRef),
        transaction.get(receiptRef),
      ]);

      if (
        !userSnapshot.exists ||
        !receiptSnapshot.exists
      ) {
        throw new Error('Receipt unavailable.');
      }

      const user = userSnapshot.data();
      const receipt = receiptSnapshot.data();

      if (!canAccessReceipt({
        userId,
        user,
        receipt,
      })) {
        throw new Error('Receipt unavailable.');
      }

      if (!validId(receipt.paymentId)) {
        throw new Error('Invalid receipt reference.');
      }

      const paymentRef = db
        .collection('payments')
        .doc(receipt.paymentId);

      const paymentSnapshot =
        await transaction.get(paymentRef);

      if (!paymentSnapshot.exists) {
        throw new Error('Associated payment unavailable.');
      }

      const payment = paymentSnapshot.data();

      validateReceiptIntegrity({
        receiptId,
        receipt,
        payment,
      });

      return {
        success: true,
        integrityVerified: true,
        receipt: serializeReceipt(
          receiptId,
          receipt
        ),
      };

    }, {
      readOnly: true,
    });
  }

  return Object.freeze({
    getVerifiedReceipt,
  });
}

module.exports = {
  createReceiptService,
  canAccessReceipt,
  validateReceiptIntegrity,
  serializeReceipt,
};
