
"use strict";

const { randomUUID } = require("node:crypto");

const ALLOWED_EXTENSIONS = new Set([
  "jpg",
  "jpeg",
  "png",
  "webp",
  "mp4",
]);

const FINALIZED_EXTENSIONS = new Set([
  "webp",
  "jpg",
  "mp4",
]);

class StorageKeyError extends Error {
  constructor(message) {
    super(message);

    this.name = "StorageKeyError";
    this.code = "INVALID_STORAGE_KEY";
    this.statusCode = 400;
  }
}

function validateSegment(value, label) {
  if (
    typeof value !== "string" ||
    value.length === 0 ||
    value.length > 128 ||
    !/^[A-Za-z0-9_-]+$/.test(value)
  ) {
    throw new StorageKeyError(
      `Invalid ${label}.`
    );
  }

  return value;
}

function validateExtension(
  value,
  allowed = ALLOWED_EXTENSIONS
) {
  if (typeof value !== "string") {
    throw new StorageKeyError(
      "Invalid file extension."
    );
  }

  const extension = value.toLowerCase();

  if (!allowed.has(extension)) {
    throw new StorageKeyError(
      "Unsupported file extension."
    );
  }

  return extension;
}

function validateUuid(value, label) {
  if (
    typeof value !== "string" ||
    !/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(
      value
    )
  ) {
    throw new StorageKeyError(
      `Invalid ${label}.`
    );
  }

  return value;
}

function createStagingPrefix({
  ownerId,
  propertyId,
  sessionId,
}) {
  const owner = validateSegment(
    ownerId,
    "owner ID"
  );

  const property = validateSegment(
    propertyId,
    "property ID"
  );

  const session = validateUuid(
    sessionId,
    "session ID"
  );

  return `staging/${owner}/${property}/${session}/`;
}

function createStagingKey({
  ownerId,
  propertyId,
  sessionId,
  extension,
}) {
  const prefix = createStagingPrefix({
    ownerId,
    propertyId,
    sessionId,
  });

  const ext = validateExtension(extension);

  return `${prefix}original.${ext}`;
}

function createFinalizedPrefix({
  ownerId,
  propertyId,
  mediaId,
}) {
  const owner = validateSegment(
    ownerId,
    "owner ID"
  );

  const property = validateSegment(
    propertyId,
    "property ID"
  );

  const media = validateSegment(
    mediaId,
    "media ID"
  );

  return (
    `properties/${owner}/${property}/` +
    `finalized/${media}/`
  );
}

function createFinalizedKey({
  ownerId,
  propertyId,
  mediaId,
  extension,
}) {
  const prefix = createFinalizedPrefix({
    ownerId,
    propertyId,
    mediaId,
  });

  const ext = validateExtension(
    extension,
    FINALIZED_EXTENSIONS
  );

  return `${prefix}${randomUUID()}.${ext}`;
}

function isStagingKey(key) {
  if (typeof key !== "string") {
    return false;
  }

  const parts = key.split("/");

  if (
    parts.length !== 5 ||
    parts[0] !== "staging"
  ) {
    return false;
  }

  const match = /^original\.([a-z0-9]+)$/.exec(
    parts[4]
  );

  if (!match) {
    return false;
  }

  try {
    return key === createStagingKey({
      ownerId: parts[1],
      propertyId: parts[2],
      sessionId: parts[3],
      extension: match[1],
    });
  } catch {
    return false;
  }
}

function isFinalizedKey(key) {
  if (typeof key !== "string") {
    return false;
  }

  const parts = key.split("/");

  if (
    parts.length !== 6 ||
    parts[0] !== "properties" ||
    parts[3] !== "finalized"
  ) {
    return false;
  }

  const match =
    /^([0-9a-f-]+)\.([a-z0-9]+)$/i.exec(
      parts[5]
    );

  if (!match) {
    return false;
  }

  try {
    const prefix = createFinalizedPrefix({
      ownerId: parts[1],
      propertyId: parts[2],
      mediaId: parts[4],
    });

    const fileId = validateUuid(
      match[1],
      "file ID"
    );

    const extension = validateExtension(
      match[2],
      FINALIZED_EXTENSIONS
    );

    return key === `${prefix}${fileId}.${extension}`;
  } catch {
    return false;
  }
}

function assertStagingKey(
  key,
  { ownerId, propertyId, sessionId }
) {
  if (!isStagingKey(key)) {
    throw new StorageKeyError(
      "Invalid staging object."
    );
  }

  const prefix = createStagingPrefix({
    ownerId,
    propertyId,
    sessionId,
  });

  if (!key.startsWith(prefix)) {
    throw new StorageKeyError(
      "Staging object ownership mismatch."
    );
  }

  return key;
}

function assertFinalizedKey(
  key,
  { ownerId, propertyId, mediaId }
) {
  if (!isFinalizedKey(key)) {
    throw new StorageKeyError(
      "Invalid finalized object."
    );
  }

  const prefix = createFinalizedPrefix({
    ownerId,
    propertyId,
    mediaId,
  });

  if (!key.startsWith(prefix)) {
    throw new StorageKeyError(
      "Finalized object ownership mismatch."
    );
  }

  return key;
}

module.exports = {
  StorageKeyError,
  createStagingPrefix,
  createStagingKey,
  createFinalizedPrefix,
  createFinalizedKey,
  isStagingKey,
  isFinalizedKey,
  assertStagingKey,
  assertFinalizedKey,
};
