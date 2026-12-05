const { initializeApp } = require('firebase-admin/app');
const { getFirestore, Timestamp, FieldValue } = require('firebase-admin/firestore');
const { getMessaging } = require('firebase-admin/messaging');
const { onDocumentWritten, onDocumentCreated } = require('firebase-functions/v2/firestore');
const { onSchedule } = require('firebase-functions/v2/scheduler');
const { transition, reminderDue, reminderWindow, noticeId, noticeData } = require('./appointment-notices');

initializeApp();
const db = getFirestore();
const region = 'us-east1';

function inbox(uid, id) {
  return db.collection('users').doc(uid).collection('notifications').doc(id);
}

async function createOnce(transaction, ref, data) {
  if (!(await transaction.get(ref)).exists) transaction.create(ref, data);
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
      await createOnce(tx, inbox(next.patientId, id), noticeData(type, after.id, after.updateTime));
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
          await createOnce(tx, inbox(appointment.patientId, id),
            noticeData('reminder', candidate.id, FieldValue.serverTimestamp()));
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
    if (visit?.patientId !== uid) return;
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
