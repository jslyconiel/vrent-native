const {
  test,
} = require('node:test');

const assert = require('node:assert/strict');

const {
  spawnSync,
} = require('node:child_process');

const path = require('node:path');

const policyPath = path.resolve(
  __dirname,
  '../src/config/upload-policy.cjs'
);

function runPolicy(
  enabled,
  seconds
) {
  return spawnSync(
    process.execPath,

    [
      '-e',

      `
        const { UPLOAD_POLICY } =
          require(${JSON.stringify(policyPath)});

        console.log(
          JSON.stringify(UPLOAD_POLICY)
        );
      `,
    ],

    {
      encoding: 'utf8',

      env: {
        ...process.env,

        MEDIA_UPLOAD_ENABLED:
          enabled,

        MEDIA_UPLOAD_URL_SECONDS:
          seconds,
      },
    }
  );
}

test('Uploads disabled by configuration', () => {
  const result =
    runPolicy('false', '300');

  assert.equal(result.status, 0);

  const policy =
    JSON.parse(result.stdout);

  assert.equal(policy.enabled, false);
});

test('Incomplete pipeline blocks uploads', () => {
  const result =
    runPolicy('true', '300');

  assert.equal(result.status, 0);

  const policy =
    JSON.parse(result.stdout);

  assert.equal(
    policy.requestedEnabled,
    true
  );

  assert.equal(
    policy.pipelineReady,
    false
  );

  assert.equal(
    policy.enabled,
    false
  );
});

test('Accepts five-minute URL lifetime', () => {
  const result =
    runPolicy('false', '300');

  assert.equal(result.status, 0);

  const policy =
    JSON.parse(result.stdout);

  assert.equal(
    policy.urlSeconds,
    300
  );
});

test('Rejects excessive URL lifetime', () => {
  const result =
    runPolicy('false', '3600');

  assert.notEqual(
    result.status,
    0
  );
});

test('Rejects negative URL lifetime', () => {
  const result =
    runPolicy('false', '-1');

  assert.notEqual(
    result.status,
    0
  );
});

test('Rejects nonnumeric URL lifetime', () => {
  const result =
    runPolicy('false', 'invalid');

  assert.notEqual(
    result.status,
    0
  );
});

test('Rejects fractional URL lifetime', () => {
  const result =
    runPolicy('false', '300.5');

  assert.notEqual(
    result.status,
    0
  );
});

test('Accepts minimum URL lifetime', () => {
  const result =
    runPolicy('false', '60');

  assert.equal(
    result.status,
    0
  );
});

test('Accepts maximum URL lifetime', () => {
  const result =
    runPolicy('false', '900');

  assert.equal(
    result.status,
    0
  );
});