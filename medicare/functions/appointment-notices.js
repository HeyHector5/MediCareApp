const { createHash } = require('node:crypto');

const reminderWindow = 30 * 60 * 1000;
const messages = {
  appointment_booked: ['Cita confirmada', 'Tu cita médica quedó reservada.'],
  appointment_cancelled: ['Cita cancelada', 'Se canceló tu cita médica.'],
  reminder: ['Recordatorio de cita', 'Tu cita médica comienza en los próximos 30 minutos.'],
};
const doctorMessages = {
  appointment_booked: ['Nueva cita reservada', 'Se añadió una cita a tu agenda.'],
  appointment_cancelled: ['Cita cancelada por el paciente', 'El paciente canceló una cita de tu agenda.'],
  reminder: ['Recordatorio de agenda', 'Tu próxima cita con un paciente comienza en los próximos 30 minutos.'],
};

function recipients(appointment, type) {
  if (!appointment?.patientId || !Object.hasOwn(messages, type)) return [];
  const result = [{ uid: appointment.patientId, role: 'patient' }];
  if (appointment.doctorId && appointment.doctorId !== appointment.patientId &&
      (type !== 'appointment_cancelled' || appointment.cancelledBy === 'patient')) {
    result.push({ uid: appointment.doctorId, role: 'doctor' });
  }
  return result;
}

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

function noticeData(type, appointmentId, createdAt, role = 'patient') {
  const [title, body] = (role === 'doctor' ? doctorMessages : messages)[type];
  return { type, appointmentId, title, body, createdAt, read: false };
}

module.exports = { transition, reminderDue, reminderWindow, noticeId, noticeData, recipients };
