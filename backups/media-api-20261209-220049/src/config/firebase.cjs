const {
  initializeApp,
  applicationDefault,
  getApps,
} = require('firebase-admin/app');

const {
  getAuth,
} = require('firebase-admin/auth');

const {
  getFirestore,
} = require('firebase-admin/firestore');

const projectId =
  process.env.FIREBASE_PROJECT_ID;

const useEmulators =
  process.env.USE_FIREBASE_EMULATORS === 'true';

if (!projectId) {
  throw new Error(
    'FIREBASE_PROJECT_ID is required.'
  );
}

if (
  process.env.NODE_ENV === 'production'
  && (
    useEmulators
    || process.env.FIREBASE_AUTH_EMULATOR_HOST
    || process.env.FIRESTORE_EMULATOR_HOST
  )
) {
  throw new Error(
    'Firebase emulators are forbidden in production.'
  );
}

if (useEmulators) {
  if (
    !process.env.FIREBASE_AUTH_EMULATOR_HOST
    || !process.env.FIRESTORE_EMULATOR_HOST
  ) {
    throw new Error(
      'Firebase emulator hosts are missing.'
    );
  }
} else {
  delete process.env.FIREBASE_AUTH_EMULATOR_HOST;
  delete process.env.FIRESTORE_EMULATOR_HOST;
}

const app = getApps().length
  ? getApps()[0]
  : initializeApp(
      useEmulators
        ? { projectId }
        : {
            projectId,
            credential: applicationDefault(),
          }
    );

const auth = getAuth(app);
const db = getFirestore(app);

module.exports = {
  app,
  auth,
  db,
  useEmulators,
};