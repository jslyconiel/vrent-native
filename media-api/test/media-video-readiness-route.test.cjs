const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');

function loadRoutes(videoStatus) {
  const handlers = new Map();
  const router = {};
  for (const method of ['get', 'post']) {
    router[method] = (route, ...functions) => handlers.set(`${method} ${route}`, functions.at(-1));
  }
  let reservations = 0;
  let guardChecks = 0;
  const dependencies = {
    express: { Router: () => router },
    '../middleware/authenticate.cjs': { authenticate() {}, requireVerifiedOwner() {} },
    '../config/firebase.cjs': { db: {} },
    '../config/media.cjs': { MEDIA_LIMITS: {}, MEDIA_CONFIG: {} },
    '../config/upload-policy.cjs': { UPLOAD_POLICY: { enabled: true } },
    '../services/media-validation.cjs': {},
    '../services/upload-session-service.cjs': {
      createUploadSession: async () => { reservations++; return { sessionId: 'test' }; },
    },
    '../services/upload-authorization-service.cjs': {},
    '../services/free-tier-guard-service.cjs': {
      assertUploadAllowed: async () => { guardChecks++; },
      getStatus: async () => ({ checked: true, allowed: true }),
    },
    '../services/video-availability-service.cjs': { videoAvailability: { getStatus: async () => videoStatus } },
    '../services/media-management-service.cjs': {},
  };
  const source = fs.readFileSync(path.join(__dirname, '../src/routes/media.cjs'), 'utf8');
  vm.runInNewContext(source, {
    require: name => {
      if (!(name in dependencies)) throw new Error('Unexpected dependency ' + name);
      return dependencies[name];
    },
    module: { exports: {} },
    console,
  });
  function response() {
    return {
      statusCode: 200,
      status(code) { this.statusCode = code; return this; },
      json(data) { this.body = data; return this; },
    };
  }
  return { handlers, response, counts: () => ({ reservations, guardChecks }) };
}

test('a disabled video is rejected before storage is reserved', async () => {
  const api = loadRoutes({ enabled: false, reason: 'Video disabled for test.' });
  const res = api.response();
  await api.handlers.get('post /sessions')({
    user: { uid: 'owner' }, body: { propertyId: 'p', mediaType: 'video', fileSize: 42 },
  }, res);
  assert.equal(res.statusCode, 503);
  assert.equal(res.body.code, 'VIDEO_DISABLED');
  assert.equal(res.body.message, 'Video disabled for test.');
  assert.deepEqual(api.counts(), { reservations: 0, guardChecks: 0 });
});

test('photo sessions still use the existing guard when video is disabled', async () => {
  const api = loadRoutes({ enabled: false, reason: 'Video disabled for test.' });
  const res = api.response();
  await api.handlers.get('post /sessions')({
    user: { uid: 'owner' }, body: { propertyId: 'p', mediaType: 'image', fileSize: 42 },
  }, res);
  assert.equal(res.statusCode, 201);
  assert.deepEqual(api.counts(), { reservations: 1, guardChecks: 1 });
});

test('enabled video sessions still use the free-tier guard', async () => {
  const api = loadRoutes({ enabled: true, reason: null });
  const res = api.response();
  await api.handlers.get('post /sessions')({
    user: { uid: 'owner' }, body: { propertyId: 'p', mediaType: 'video', fileSize: 42 },
  }, res);
  assert.equal(res.statusCode, 201);
  assert.deepEqual(api.counts(), { reservations: 1, guardChecks: 1 });
});

test('configuration reports video disabled without disabling photos', async () => {
  const api = loadRoutes({ enabled: false, reason: 'FFmpeg unavailable.' });
  const res = api.response();
  await api.handlers.get('get /config')({ user: { uid: 'owner' } }, res);
  assert.equal(res.body.uploadEnabled, true);
  assert.equal(res.body.videoEnabled, false);
  assert.equal(res.body.videoDisabledReason, 'FFmpeg unavailable.');
});
