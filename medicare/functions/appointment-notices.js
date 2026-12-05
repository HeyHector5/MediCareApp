const { createHash } = require('node:crypto');

const reminderWindow = 30 * 60 * 1000;
const messages = {
  appointment_booked: ['Cita confirmada', 'Tu cita médica quedó reservada.'],
  appointment_cancelled: ['Cita cancelada', 'Se canceló tu cita médica.'],
  reminder: ['Recordatorio de cita', 'Tu cita médica comienza en los próximos 30 minutos.'],
};

function transition(before, after) {
  if (!after?.patientId || before?.status === after.status) return null;
  if (after.status === 'scheduled') return 'appointment_booked';
  if (after.status === 'cancelled') return 'appointment_cancelled';
  return null;
}

function reminderDue(appointment, now) {
  const remaining = appointment?.startAt?.toMillis() - now;
  return appointment?.status === 'scheduled' && remaining > 0 && remaining <= reminderWindow;
}

function noticeId(appointmentId, type, version) {
  const digest = createHash('sha256').update(JSON.stringify([appointmentId, type, version])).digest('hex');
  return 'appt-' + digest;
}

function noticeData(type, appointmentId, createdAt) {
  const [title, body] = messages[type];
  return { type, appointmentId, title, body, createdAt, read: false };
}

module.exports = { transition, reminderDue, reminderWindow, noticeId, noticeData };
