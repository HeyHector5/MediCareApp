const test = require('node:test');
const assert = require('node:assert/strict');
const { generateKeyPairSync } = require('node:crypto');
const jwt = require('jsonwebtoken');
const { createVideoCallToken, roomNameFor, tokenLifetimeSeconds } = require('../video-call-token');

const { privateKey, publicKey } = generateKeyPairSync('rsa', {
  modulusLength: 2048,
  privateKeyEncoding: { type: 'pkcs8', format: 'pem' },
  publicKeyEncoding: { type: 'spki', format: 'pem' },
});
const appId = 'vpaas-magic-cookie-test';
const keyId = `${appId}/key1`;
const now = 1_800_000_000;

function appointment(overrides = {}) {
  return {
    patientId: 'patient1',
    patientName: 'Laura Méndez',
    doctorId: 'doctor1',
    doctorName: 'Dra. María Pérez',
    modality: 'video_call',
    status: 'scheduled',
    ...overrides,
  };
}

// Explicit `undefined` values are kept: `stored: undefined` means the document does not exist.
function request(options = {}) {
  const pick = (key, fallback) => (Object.hasOwn(options, key) ? options[key] : fallback);
  const uid = pick('uid', 'patient1');
  const appointmentId = pick('appointmentId', 'AbC123');
  const stored = pick('stored', appointment());
  return createVideoCallToken({
    auth: uid ? { uid } : undefined,
    data: { appointmentId },
    loadAppointment: async () => stored,
    appId,
    keyId,
    privateKey,
    now,
  });
}

async function rejectsWith(promise, code) {
  await assert.rejects(promise, error => {
    assert.equal(error.code, code);
    assert.ok(error.message.length > 0);
    // The app only shows messages carrying this marker.
    assert.deepEqual(error.details, { source: 'videoCallToken' });
    return true;
  });
}

test('rejects callers who are not signed in', async () => {
  await rejectsWith(request({ uid: null }), 'unauthenticated');
});

test('rejects a missing, empty or malformed appointment ID', async () => {
  for (const appointmentId of [undefined, '', '   ', 42, 'a/b']) {
    await rejectsWith(request({ appointmentId }), 'invalid-argument');
  }
});

test('rejects an appointment that does not exist', async () => {
  await rejectsWith(request({ stored: undefined }), 'not-found');
});

test('rejects users who are not the patient or doctor of the appointment', async () => {
  await rejectsWith(request({ uid: 'stranger' }), 'permission-denied');
});

test('rejects in-person or inactive appointments', async () => {
  for (const stored of [
    appointment({ modality: 'in_person' }),
    appointment({ status: 'cancelled' }),
    appointment({ status: 'completed' }),
  ]) {
    await rejectsWith(request({ stored }), 'failed-precondition');
  }
});

test('room names are lowercase so they match what Jitsi joins', () => {
  assert.equal(roomNameFor('AbC123'), 'medicare-abc123');
});

test('the patient gets a signed token without moderator rights', async () => {
  const { token, room } = await request();
  assert.equal(room, `${appId}/medicare-abc123`);

  const decoded = jwt.verify(token, publicKey, { algorithms: ['RS256'], clockTimestamp: now, complete: true });
  assert.equal(decoded.header.kid, keyId);
  const { payload } = decoded;
  assert.equal(payload.aud, 'jitsi');
  assert.equal(payload.iss, 'chat');
  assert.equal(payload.sub, appId);
  assert.equal(payload.room, 'medicare-abc123');
  assert.equal(payload.nbf, now - 10);
  assert.equal(payload.exp, now + tokenLifetimeSeconds);
  assert.deepEqual(payload.context.user, { id: 'patient1', name: 'Laura Méndez', moderator: false });
  assert.deepEqual(payload.context.features, {
    recording: false, livestreaming: false, transcription: false, 'outbound-call': false,
  });
});

test('the doctor is the moderator and uses the doctor name', async () => {
  const { token } = await request({ uid: 'doctor1' });
  const payload = jwt.verify(token, publicKey, { algorithms: ['RS256'], clockTimestamp: now });
  assert.deepEqual(payload.context.user, { id: 'doctor1', name: 'Dra. María Pérez', moderator: true });
});

test('accepts a private key stored with escaped newlines', async () => {
  const { token } = await createVideoCallToken({
    auth: { uid: 'patient1' },
    data: { appointmentId: 'abc' },
    loadAppointment: async () => appointment(),
    appId,
    keyId,
    privateKey: privateKey.replace(/\n/g, '\\n'),
    now,
  });
  assert.ok(jwt.verify(token, publicKey, { algorithms: ['RS256'], clockTimestamp: now }));
});
