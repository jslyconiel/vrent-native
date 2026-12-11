const express = require('express');

const {
  Timestamp,
} = require('firebase-admin/firestore');

const {
  createBillingService,
} = require('../services/billing-service.cjs');

const {
  createPaymentSubmissionService,
} = require('../services/payment-submission-service.cjs');

const {
  createPaymentVerificationService,
} = require('../services/payment-verification-service.cjs');

const {
  createReceiptService,
} = require('../services/receipt-service.cjs');

function paymentsEnabled() {

  return (
    process.env.PAYMENTS_ENABLED === 'true' &&
    process.env.USE_FIREBASE_EMULATORS === 'true' &&
    process.env.NODE_ENV === 'development' &&
    process.env.FIREBASE_AUTH_EMULATOR_HOST === '127.0.0.1:9095' &&
    process.env.FIRESTORE_EMULATOR_HOST === '127.0.0.1:8085'
  );
}

function validId(value) {

  return (
    typeof value === 'string' &&
    /^[A-Za-z0-9_-]{1,128}$/.test(value)
  );
}

function validBody(body, required, optional = []) {

  if (
    !body ||
    typeof body !== 'object' ||
    Array.isArray(body)
  ) {
    return false;
  }

  const allowed = [...required, ...optional];

  return (
    required.every((key) =>
      Object.prototype.hasOwnProperty.call(body, key)
    ) &&
    Object.keys(body).every((key) =>
      allowed.includes(key)
    )
  );
}

function parseTimestamp(value) {

  if (
    !validBody(value, ['seconds', 'nanoseconds']) ||
    !Number.isSafeInteger(value.seconds) ||
    !Number.isInteger(value.nanoseconds) ||
    value.nanoseconds < 0 ||
    value.nanoseconds > 999999999
  ) {
    throw new Error('Invalid timestamp.');
  }

  return new Timestamp(
    value.seconds,
    value.nanoseconds
  );
}

function parseDueDate(value) {

  if (
    typeof value !== 'string' ||
    !/^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}\.\d{3}Z$/.test(value)
  ) {
    throw new Error('Invalid due date.');
  }

  const date = new Date(value);

  if (
    !Number.isFinite(date.getTime()) ||
    date.toISOString() !== value
  ) {
    throw new Error('Invalid due date.');
  }

  return Timestamp.fromDate(date);
}

function createPaymentRoutes({ db, auth }) {

  if (!db || !auth) {
    throw new Error(
      'Payment routes require Firebase services.'
    );
  }

  const router = express.Router();

  const billing = createBillingService(db);

  const submission =
    createPaymentSubmissionService(db);

  const verification =
    createPaymentVerificationService(db);

  const receipts =
    createReceiptService(db);

  async function authenticate(req, res, next) {

    res.setHeader(
      'Cache-Control',
      'no-store, private, max-age=0'
    );

    res.setHeader('Pragma', 'no-cache');

    if (!paymentsEnabled()) {

      return res.status(503).json({
        success: false,
        message: 'Payment services are unavailable.',
      });
    }

    const authorization =
      req.get('Authorization') || '';

    const match = authorization.match(
      /^Bearer ([^\s]+)$/
    );

    if (!match || match[1].length > 8192) {

      return res.status(401).json({
        success: false,
        message: 'Authentication required.',
      });
    }

    try {

      const decoded = await auth.verifyIdToken(
        match[1],
        true
      );

      if (!validId(decoded.uid)) {
        throw new Error('Invalid identity.');
      }

      req.paymentUserId = decoded.uid;

      return next();

    } catch {

      return res.status(401).json({
        success: false,
        message: 'Invalid or expired session.',
      });
    }
  }

  function handle(operation) {

    return async (req, res) => {

      try {

        const result = await operation(req);

        return res.status(200).json(result);

      } catch (error) {

        console.warn(
          '[Payments] Request rejected',
          {
            operation: operation.name || 'payment',
            errorCode:
              typeof error.code === 'string'
                ? error.code
                : 'request_rejected',
          }
        );

        return res.status(400).json({
          success: false,
          message:
            'Payment request could not be completed.',
        });
      }
    };
  }

  // Payment service availability.

  router.get(
    '/payments/config',
    authenticate,
    (req, res) => {

      return res.json({

        success: true,

        enabled: true,

        manualPaymentsEnabled: true,

        onlinePaymentsEnabled: false,

        digitalReceiptsEnabled: true,

        currency: 'PHP',

        supportedCity: 'Oroquieta City',

        supportedMethods: [
          'cash',
          'gcash',
          'maya',
          'bankTransfer',
        ],

      });
    }
  );

  // Owner creates a rental bill.

  router.post(
    '/payments/bills',
    authenticate,
    handle(async function createBill(req) {

      const body = req.body;

      if (!validBody(
        body,
        [
          'bookingId',
          'requestId',
          'amountCentavos',
          'type',
          'dueAt',
        ],
        ['billingPeriod']
      )) {
        throw new Error('Invalid billing request.');
      }

      return billing.createBill({

        ownerId: req.paymentUserId,

        bookingId: body.bookingId,

        requestId: body.requestId,

        amountCentavos: body.amountCentavos,

        type: body.type,

        billingPeriod: body.billingPeriod ?? '',

        dueAt: parseDueDate(body.dueAt),

      });
    })
  );

  // Renter submits payment information.

  router.post(
    '/payments/:paymentId/submit',
    authenticate,
    handle(async function submitPayment(req) {

      const body = req.body;

      if (
        !validId(req.params.paymentId) ||
        !validBody(
          body,
          ['requestId', 'method'],
          ['referenceNumber']
        )
      ) {
        throw new Error('Invalid submission request.');
      }

      return submission.submitPayment({

        renterId: req.paymentUserId,

        paymentId: req.params.paymentId,

        requestId: body.requestId,

        method: body.method,

        referenceNumber:
          body.referenceNumber ?? '',

      });
    })
  );

  // Owner verifies a submitted payment.

  router.post(
    '/payments/:paymentId/verify',
    authenticate,
    handle(async function verifyPayment(req) {

      const body = req.body;

      if (
        !validId(req.params.paymentId) ||
        !validBody(
          body,
          ['requestId', 'expectedSubmittedAt']
        )
      ) {
        throw new Error('Invalid verification request.');
      }

      return verification.reviewPayment({

        ownerId: req.paymentUserId,

        paymentId: req.params.paymentId,

        requestId: body.requestId,

        decision: 'verify',

        rejectionReason: '',

        expectedSubmittedAt: parseTimestamp(
          body.expectedSubmittedAt
        ),

      });
    })
  );

  // Owner rejects a submitted payment.

  router.post(
    '/payments/:paymentId/reject',
    authenticate,
    handle(async function rejectPayment(req) {

      const body = req.body;

      if (
        !validId(req.params.paymentId) ||
        !validBody(
          body,
          [
            'requestId',
            'rejectionReason',
            'expectedSubmittedAt',
          ]
        )
      ) {
        throw new Error('Invalid rejection request.');
      }

      return verification.reviewPayment({

        ownerId: req.paymentUserId,

        paymentId: req.params.paymentId,

        requestId: body.requestId,

        decision: 'reject',

        rejectionReason: body.rejectionReason,

        expectedSubmittedAt: parseTimestamp(
          body.expectedSubmittedAt
        ),

      });
    })
  );

  // Retrieve an integrity-validated digital receipt.

  router.get(
    '/receipts/:receiptId',
    authenticate,
    handle(async function getReceipt(req) {

      if (!validId(req.params.receiptId)) {
        throw new Error('Invalid receipt reference.');
      }

      return receipts.getVerifiedReceipt({

        userId: req.paymentUserId,

        receiptId: req.params.receiptId,

      });
    })
  );

  return router;
}

module.exports = {
  createPaymentRoutes,
  paymentsEnabled,
  validBody,
  parseTimestamp,
  parseDueDate,
};
