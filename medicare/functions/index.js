const { initializeApp } = require('firebase-admin/app');
const { getFirestore, Timestamp, FieldValue } = require('firebase-admin/firestore');
const { getMessaging } = require('firebase-admin/messaging');
const { onDocumentWritten, onDocumentCreated } = require('firebase-functions/v2/firestore');
const { onSchedule } = require('firebase-functions/v2/scheduler');
const { onCall } = require('firebase-functions/v2/https');
const { defineSecret, defineString } = require('firebase-functions/params');
const { transition, reminderDue, reminderWindow, noticeId, noticeData, recipients } = require('./appointment-notices');
const { createVideoCallToken } = require('./video-call-token');
const { chatNotice, chatPush } = require('./chat-notices');
const { logger } = require('firebase-functions');

initializeApp();
const db = getFirestore();
const region = 'us-east1';

const jaasPrivateKey = defineSecret('JAAS_PRIVATE_KEY');
const jaasAppId = defineString('JAAS_APP_ID');
const jaasKeyId = defineString('JAAS_KEY_ID');

function inbox(uid, id) {
  return db.collection('users').doc(uid).collection('notifications').doc(id);
}

async function writeNotices(transaction, appointment, appointmentId, type, id, createdAt) {
  const targets = recipients(appointment, type);
  if (!targets.length) return;
  // Firestore requires all reads before the first write in a transaction.
  const existing = await transaction.getAll(...targets.map(({ uid }) => inbox(uid, id)));
  existing.forEach((snapshot, index) => {
    if (!snapshot.exists) {
      transaction.create(snapshot.ref, noticeData(type, appointmentId, createdAt, targets[index].role));
    }
  });
}

exports.appointmentChanged = onDocumentWritten(
  { document: 'appointments/{appointmentId}', region, retry: true },
  async event => {
    const { before, after } = event.data;
    const next = after.data();
    const type = transition(before.data(), next);
    if (!type) return;
    const id = noticeId(after.id, type, event.id);
    await db.runTransaction(async tx => {
      const current = (await tx.get(after.ref)).data();
      // Events can arrive out of order. Don't announce a booking already cancelled.
      if (current?.patientId !== next.patientId || current.status !== next.status) return;
      await writeNotices(tx, current, after.id, type, id, after.updateTime);
    });
  },
);

exports.appointmentReminders = onSchedule(
  { schedule: 'every 1 minutes', region, timeZone: 'Etc/UTC', retryCount: 3 },
  async () => {
    const now = Date.now();
    const query = db.collection('appointments').where('status', '==', 'scheduled')
      .where('startAt', '>', Timestamp.fromMillis(now))
      .where('startAt', '<=', Timestamp.fromMillis(now + reminderWindow))
      .orderBy('startAt');
    let cursor;
    do {
      const page = await (cursor ? query.startAfter(cursor) : query).limit(100).get();
      for (const candidate of page.docs) {
        await db.runTransaction(async tx => {
          const appointment = (await tx.get(candidate.ref)).data();
          if (!appointment?.patientId || !reminderDue(appointment, Date.now())) return;
          const id = noticeId(candidate.id, 'reminder', appointment.startAt.toMillis());
          await writeNotices(tx, appointment, candidate.id, 'reminder', id, FieldValue.serverTimestamp());
        });
      }
      cursor = page.size === 100 ? page.docs[page.docs.length - 1] : undefined;
    } while (cursor);
  },
);

exports.deliverAppointmentNotice = onDocumentCreated(
  { document: 'users/{uid}/notifications/{noticeId}', region, retry: true },
  async event => {
    const { uid, noticeId: id } = event.params;
    if (!id.startsWith('appt-')) return;
    const notice = event.data.data();
    const visit = (await db.collection('appointments').doc(notice.appointmentId).get()).data();
    if (!recipients(visit, notice.type).some(target => target.uid === uid)) return;
    if (notice.type === 'reminder' && (!reminderDue(visit, Date.now()) ||
        id !== noticeId(notice.appointmentId, 'reminder', visit.startAt.toMillis()))) return;
    if (notice.type === 'appointment_booked' && visit.status !== 'scheduled') return;
    if (notice.type === 'appointment_cancelled' && visit.status !== 'cancelled') return;
    const devices = await db.collection('notificationDevices').where('uid', '==', uid).get();
    const ttl = Math.max(0, Math.min(24 * 3600000, (visit.startAt?.toMillis() ?? Date.now()) - Date.now()));
    for (const device of devices.docs) {
      const receipt = event.data.ref.collection('deliveries').doc(device.id);
      if ((await receipt.get()).exists) continue;
      try {
        await getMessaging().send({
          token: device.id,
          notification: { title: 'MediCare', body: 'Tienes un aviso nuevo en la aplicación.' },
          data: { uid, noticeId: id },
          android: { notification: { tag: id }, ...(notice.type === 'reminder' && { ttl }) },
          webpush: { notification: { tag: id }, ...(notice.type === 'reminder' && { headers: { TTL: String(Math.floor(ttl / 1000)) } }) },
          apns: { headers: { 'apns-collapse-id': id.slice(-64), ...(notice.type === 'reminder' && { 'apns-expiration': String(Math.floor(visit.startAt.toMillis() / 1000)) }) } },
        });
      } catch (error) {
        if (!['messaging/invalid-registration-token','messaging/registration-token-not-registered'].includes(error.code)) throw error;
        await db.runTransaction(async tx => {
          if ((await tx.get(device.ref)).data()?.uid === uid) tx.delete(device.ref);
        });
        continue;
      }
      await receipt.set({ sentAt: FieldValue.serverTimestamp() });
    }
  },
);

exports.videoCallToken = onCall(
  { region, secrets: [jaasPrivateKey] },
  request => createVideoCallToken({
    auth: request.auth,
    data: request.data,
    loadAppointment: async id => (await db.collection('appointments').doc(id).get()).data(),
    appId: jaasAppId.value(),
    keyId: jaasKeyId.value(),
    privateKey: jaasPrivateKey.value(),
    now: Math.floor(Date.now() / 1000),
  }),
);

const invalidTokenCodes = ['messaging/invalid-registration-token', 'messaging/registration-token-not-registered'];

// Same cleanup as deliverAppointmentNotice: forget a dead token unless it now
// belongs to someone else.
async function dropDevice(device, uid) {
  await db.runTransaction(async tx => {
    if ((await tx.get(device.ref)).data()?.uid === uid) tx.delete(device.ref);
  });
}

// No retry: a failed push is not resent (the message is still in the chat),
// so a retry can never show the same message twice.
exports.chatMessageCreated = onDocumentCreated(
  { document: 'conversations/{conversationId}/messages/{messageId}', region },
  async event => {
    const { conversationId } = event.params;
    const conversation = (await db.collection('conversations').doc(conversationId).get()).data();
    const notice = chatNotice(conversation, event.data?.data());
    if (!notice) return;
    const devices = await db.collection('notificationDevices').where('uid', '==', notice.recipientId).get();
    for (const device of devices.docs) {
      try {
        await getMessaging().send(chatPush(device.id, notice, conversationId));
      } catch (error) {
        if (invalidTokenCodes.includes(error.code)) {
          await dropDevice(device, notice.recipientId);
        } else {
          logger.error('Chat push failed', { conversationId, code: error.code });
        }
      }
    }
  },
);
