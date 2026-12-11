
"use strict";

const test = require("node:test");
const assert = require("node:assert/strict");

const {
  StorageKeyError,
  createStagingKey,
  createFinalizedKey,
  isStagingKey,
  isFinalizedKey,
  assertStagingKey,
  assertFinalizedKey,
} = require(
  "../src/config/storage-key-policy.cjs"
);

const staging = {
  ownerId: "owner-1",
  propertyId: "property-1",
  sessionId:
    "12345678-1234-4234-8234-123456789abc",
  extension: "jpg",
};

const finalized = {
  ownerId: "owner-1",
  propertyId: "property-1",
  mediaId: "media-1",
  extension: "webp",
};

test("creates valid staging key", () => {
  const key = createStagingKey(staging);

  assert.equal(
    key,
    `staging/owner-1/property-1/${staging.sessionId}/original.jpg`
  );

  assert.equal(isStagingKey(key), true);
});

test("creates valid finalized key", () => {
  const key = createFinalizedKey(finalized);

  assert.equal(isFinalizedKey(key), true);

  assert.ok(
    key.startsWith(
      "properties/owner-1/property-1/finalized/media-1/"
    )
  );

  assert.ok(key.endsWith(".webp"));
});

test("finalized keys are unique", () => {
  const first = createFinalizedKey(finalized);
  const second = createFinalizedKey(finalized);

  assert.notEqual(first, second);
});

test("staging is not finalized media", () => {
  assert.equal(
    isFinalizedKey(createStagingKey(staging)),
    false
  );
});

test("finalized media is not staging", () => {
  assert.equal(
    isStagingKey(createFinalizedKey(finalized)),
    false
  );
});

test("rejects owner path traversal", () => {
  assert.throws(
    () =>
      createStagingKey({
        ...staging,
        ownerId: "../another-owner",
      }),
    StorageKeyError
  );
});

test("rejects property path traversal", () => {
  assert.throws(
    () =>
      createStagingKey({
        ...staging,
        propertyId: "../../property",
      }),
    StorageKeyError
  );
});

test("rejects encoded path traversal", () => {
  assert.throws(
    () =>
      createStagingKey({
        ...staging,
        ownerId: "%2e%2e%2fowner",
      }),
    StorageKeyError
  );
});

test("rejects Windows path separators", () => {
  assert.throws(
    () =>
      createStagingKey({
        ...staging,
        propertyId: "folder\\property",
      }),
    StorageKeyError
  );
});

test("rejects invalid session identifier", () => {
  assert.throws(
    () =>
      createStagingKey({
        ...staging,
        sessionId: "invalid-session",
      }),
    StorageKeyError
  );
});

test("rejects executable extensions", () => {
  assert.throws(
    () =>
      createStagingKey({
        ...staging,
        extension: "exe",
      }),
    StorageKeyError
  );
});

test("rejects HTML extensions", () => {
  assert.throws(
    () =>
      createStagingKey({
        ...staging,
        extension: "html",
      }),
    StorageKeyError
  );
});

test("rejects empty owner identifier", () => {
  assert.throws(
    () =>
      createStagingKey({
        ...staging,
        ownerId: "",
      }),
    StorageKeyError
  );
});

test("rejects oversized identifiers", () => {
  assert.throws(
    () =>
      createStagingKey({
        ...staging,
        ownerId: "a".repeat(129),
      }),
    StorageKeyError
  );
});

test("accepts MP4 staging files", () => {
  const key = createStagingKey({
    ...staging,
    extension: "mp4",
  });

  assert.equal(isStagingKey(key), true);
});

test("accepts finalized MP4 files", () => {
  const key = createFinalizedKey({
    ...finalized,
    extension: "mp4",
  });

  assert.equal(isFinalizedKey(key), true);
});

test("rejects unprocessed PNG finalized output", () => {
  assert.throws(
    () =>
      createFinalizedKey({
        ...finalized,
        extension: "png",
      }),
    StorageKeyError
  );
});

test("accepts correct staging ownership", () => {
  const key = createStagingKey(staging);

  assert.equal(
    assertStagingKey(key, staging),
    key
  );
});

test("rejects different staging owner", () => {
  const key = createStagingKey(staging);

  assert.throws(
    () =>
      assertStagingKey(key, {
        ...staging,
        ownerId: "owner-2",
      }),
    StorageKeyError
  );
});

test("rejects different staging property", () => {
  const key = createStagingKey(staging);

  assert.throws(
    () =>
      assertStagingKey(key, {
        ...staging,
        propertyId: "property-2",
      }),
    StorageKeyError
  );
});

test("rejects different staging session", () => {
  const key = createStagingKey(staging);

  assert.throws(
    () =>
      assertStagingKey(key, {
        ...staging,
        sessionId:
          "87654321-4321-4321-8321-cba987654321",
      }),
    StorageKeyError
  );
});

test("accepts correct finalized ownership", () => {
  const key = createFinalizedKey(finalized);

  assert.equal(
    assertFinalizedKey(key, finalized),
    key
  );
});

test("rejects different finalized owner", () => {
  const key = createFinalizedKey(finalized);

  assert.throws(
    () =>
      assertFinalizedKey(key, {
        ...finalized,
        ownerId: "owner-2",
      }),
    StorageKeyError
  );
});

test("rejects different finalized property", () => {
  const key = createFinalizedKey(finalized);

  assert.throws(
    () =>
      assertFinalizedKey(key, {
        ...finalized,
        propertyId: "property-2",
      }),
    StorageKeyError
  );
});

test("rejects different finalized media ID", () => {
  const key = createFinalizedKey(finalized);

  assert.throws(
    () =>
      assertFinalizedKey(key, {
        ...finalized,
        mediaId: "media-2",
      }),
    StorageKeyError
  );
});

test("rejects staging key for finalized access", () => {
  assert.throws(
    () =>
      assertFinalizedKey(
        createStagingKey(staging),
        finalized
      ),
    StorageKeyError
  );
});

test("rejects finalized key for staging access", () => {
  assert.throws(
    () =>
      assertStagingKey(
        createFinalizedKey(finalized),
        staging
      ),
    StorageKeyError
  );
});

test("rejects arbitrary storage paths", () => {
  assert.equal(
    isStagingKey("uploads/random.jpg"),
    false
  );

  assert.equal(
    isFinalizedKey("uploads/random.jpg"),
    false
  );
});

test("rejects null storage keys", () => {
  assert.equal(isStagingKey(null), false);
  assert.equal(isFinalizedKey(null), false);
});

test("rejects additional path segments", () => {
  const key = createStagingKey(staging);

  assert.equal(
    isStagingKey(`${key}/another-file`),
    false
  );
});
