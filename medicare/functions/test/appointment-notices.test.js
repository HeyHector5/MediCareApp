const test = require('node:test');
const assert = require('node:assert/strict');
const { transition, reminderDue, reminderWindow, noticeId, noticeData } = require('../appointment-notices');

const now = Date.UTC(2026, 11, 5, 14);
function visit(status, delay = reminderWindow) {
  return { patientId: 'example', status, startAt: { toMillis: () => now + delay } };
}

test('reservation and cancellation produce distinct events', () => {
  assert.equal(transition(undefined, visit('scheduled')), 'appointment_booked');
  assert.equal(transition(visit('scheduled'), visit('cancelled')), 'appointment_cancelled');
});
test('editing notes, completing and deleting do not repeat the confirmation', () => {
  for (const next of [visit('scheduled'), visit('completed'), undefined]) {
    assert.equal(transition(visit('scheduled'), next), null);
  }
});
test('reminders start 30 minutes before the visit and expire when it starts', () => {
  for (const delay of [1, reminderWindow]) assert.ok(reminderDue(visit('scheduled', delay), now));
  for (const delay of [-1, 0, reminderWindow + 1]) assert.equal(reminderDue(visit('scheduled', delay), now), false);
});
test('cancelled and completed visits do not receive reminders', () => {
  for (const status of ['cancelled', 'completed']) assert.equal(reminderDue(visit(status), now), false);
  assert.equal(reminderDue(undefined, now), false);
});
test('retrying uses the same ID and rescheduling uses a different ID', () => {
  const id = noticeId('visit', 'reminder', now);
  assert.equal(id, noticeId('visit', 'reminder', now));
  assert.notEqual(id, noticeId('visit', 'reminder', now + 60000));
  assert.notEqual(id, noticeId('other', 'reminder', now));
});
test('every event creates an unread inbox item linking to its visit', () => {
  for (const type of ['appointment_booked', 'reminder', 'appointment_cancelled']) {
    const item = noticeData(type, 'visit', now);
    assert.equal(item.appointmentId, 'visit');
    assert.equal(item.type, type);
    assert.equal(item.read, false);
    assert.ok(item.body && item.title);
  }
});
