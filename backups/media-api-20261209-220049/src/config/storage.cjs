const {
  S3Client,
} = require('@aws-sdk/client-s3');

const required = [
  'B2_KEY_ID',
  'B2_APPLICATION_KEY',
  'B2_BUCKET_NAME',
  'B2_ENDPOINT',
  'B2_REGION',
];

for (const key of required) {
  const value = process.env[key];

  if (
    !value
    || value.startsWith('YOUR_')
  ) {
    throw new Error(
      `Missing storage configuration: ${key}`
    );
  }
}

const endpoint = new URL(
  process.env.B2_ENDPOINT
);

if (endpoint.protocol !== 'https:') {
  throw new Error(
    'Storage endpoint must use HTTPS.'
  );
}

const bucket =
  process.env.B2_BUCKET_NAME;

const storage = new S3Client({
  region: process.env.B2_REGION,

  endpoint: endpoint.toString(),

  forcePathStyle: true,

  credentials: {
    accessKeyId:
      process.env.B2_KEY_ID,

    secretAccessKey:
      process.env.B2_APPLICATION_KEY,
  },

  requestChecksumCalculation:
    'WHEN_REQUIRED',

  responseChecksumValidation:
    'WHEN_REQUIRED',
});

module.exports = {
  storage,
  bucket,
};