const jwt = require('jsonwebtoken');
const { HttpsError } = require('firebase-functions/v2/https');

// JaaS tokens last long enough for a consultation plus some delay.
const tokenLifetimeSeconds = 2 * 60 * 60;

// Jitsi normalizes room names to lowercase; the token's room must match.
function roomNameFor(appointmentId) {
  return `medicare-${appointmentId.toLowerCase()}`;
}

function requireAppointmentId(auth, data) {
  if (!auth?.uid) {
    throw new HttpsError('unauthenticated', 'Inicia sesión para entrar a la videollamada.');
  }
  const appointmentId = data?.appointmentId;
  // A "/" would turn the ID into a Firestore path and make .doc() throw.
  if (typeof appointmentId !== 'string' || !appointmentId.trim() || appointmentId.includes('/')) {
    throw new HttpsError('invalid-argument', 'No encontramos la cita. Ábrela de nuevo desde tus citas.');
  }
  return appointmentId;
}

function checkAppointment(appointment, uid) {
  if (!appointment) {
    throw new HttpsError('not-found', 'Esta cita ya no existe.');
  }
  if (uid !== appointment.patientId && uid !== appointment.doctorId) {
    throw new HttpsError('permission-denied', 'Solo el paciente y el médico de esta cita pueden entrar.');
  }
  if (appointment.modality !== 'video_call') {
    throw new HttpsError('failed-precondition', 'Esta cita es presencial y no tiene videollamada.');
  }
  if (appointment.status !== 'scheduled') {
    throw new HttpsError('failed-precondition', 'Esta cita ya no está activa.');
  }
}

function tokenPayload({ appointment, uid, appId, roomName, now }) {
  const isDoctor = uid === appointment.doctorId;
  return {
    aud: 'jitsi',
    iss: 'chat',
    sub: appId,
    room: roomName,
    nbf: now - 10,
    exp: now + tokenLifetimeSeconds,
    context: {
      user: {
        id: uid,
        name: (isDoctor ? appointment.doctorName : appointment.patientName) ?? '',
        moderator: isDoctor,
      },
      features: {
        recording: false,
        livestreaming: false,
        transcription: false,
        'outbound-call': false,
      },
    },
  };
}

// Secrets pasted on one line keep "\n" as two characters; PEM needs real newlines.
function normalizePrivateKey(key) {
  return key.replace(/\\n/g, '\n');
}

/**
 * Validates the request and returns a signed JaaS token for the appointment's room.
 * `loadAppointment(id)` resolves to the appointment data, or undefined if it does not exist.
 */
async function createVideoCallToken({ auth, data, loadAppointment, appId, keyId, privateKey, now }) {
  const appointmentId = requireAppointmentId(auth, data);
  const appointment = await loadAppointment(appointmentId);
  checkAppointment(appointment, auth.uid);

  const roomName = roomNameFor(appointmentId);
  const payload = tokenPayload({ appointment, uid: auth.uid, appId, roomName, now });
  const token = jwt.sign(payload, normalizePrivateKey(privateKey), { algorithm: 'RS256', keyid: keyId });
  return { token, room: `${appId}/${roomName}` };
}

module.exports = { createVideoCallToken, roomNameFor, tokenPayload, tokenLifetimeSeconds };
