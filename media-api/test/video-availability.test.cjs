const test = require('node:test');
const assert = require('node:assert/strict');
const { createVideoAvailabilityService } = require('../src/services/video-availability-service.cjs');

test('disabled video never calls the processing tools', async () => {
  let probes = 0;
  const service = createVideoAvailabilityService({
    policy: { enabled: false },
    checkDependencies: async () => { probes++; },
  });
  const result = await service.getStatus();
  assert.equal(result.enabled, false);
  assert.equal(result.checked, false);
  assert.equal(probes, 0);
});

test('missing tools disable video and explain what is needed', async () => {
  const service = createVideoAvailabilityService({
    policy: { enabled: true },
    checkDependencies: async () => { throw new Error('private path'); },
  });
  const result = await service.getStatus();
  assert.equal(result.enabled, false);
  assert.equal(result.checked, true);
  assert.match(result.reason, /FFmpeg and ffprobe/);
  assert.doesNotMatch(result.reason, /private path/);
});

test('parallel checks share a probe and refresh after cache expiry', async () => {
  let probes = 0;
  let time = 1000;
  const service = createVideoAvailabilityService({
    policy: { enabled: true },
    now: () => time,
    checkDependencies: async () => { probes++; await Promise.resolve(); },
  });
  const [first, second] = await Promise.all([service.getStatus(), service.getStatus()]);
  assert.equal(first.enabled, true);
  assert.deepEqual(first, second);
  assert.equal(probes, 1);
  await service.getStatus();
  assert.equal(probes, 1);
  time += 30001;
  await service.getStatus();
  assert.equal(probes, 2);
});
