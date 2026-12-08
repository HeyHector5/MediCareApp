const test = require('node:test');
const assert = require('node:assert/strict');
const { chatNotice, chatPush, chatBody } = require('../chat-notices');

const conversation = {
  participants: ['p1', 'd1'],
  patientId: 'p1',
  doctorId: 'd1',
  patientName: 'Laura Méndez',
  doctorName: 'Dra. María Pérez',
};
const fromPatient = { senderId: 'p1', text: 'Me sigue doliendo el pecho.' };
const fromDoctor = { senderId: 'd1', text: 'Tome la medicina cada 8 horas.' };

test('a patient message goes to the doctor with the patient name', () => {
  assert.deepEqual(chatNotice(conversation, fromPatient), { recipientId: 'd1', senderName: 'Laura Méndez' });
});
test('a doctor message goes to the patient with the doctor name', () => {
  assert.deepEqual(chatNotice(conversation, fromDoctor), { recipientId: 'p1', senderName: 'Dra. María Pérez' });
});
test('nothing is sent without a conversation, a known sender or another participant', () => {
  assert.equal(chatNotice(undefined, fromPatient), null);
  assert.equal(chatNotice(conversation, undefined), null);
  assert.equal(chatNotice(conversation, { senderId: 'stranger' }), null);
  assert.equal(chatNotice({ ...conversation, participants: ['p1', 'p1'] }, fromPatient), null);
  assert.equal(chatNotice({ ...conversation, participants: undefined }, fromPatient), null);
});
test('a sender without a name still gets a title', () => {
  assert.equal(chatNotice({ ...conversation, patientName: '' }, fromPatient).senderName, 'MediCare');
});
test('the push opens the conversation and never shows the message text', () => {
  const notice = chatNotice(conversation, fromDoctor);
  const push = chatPush('token1', notice, 'p1_d1');
  assert.equal(push.token, 'token1');
  assert.deepEqual(push.notification, { title: 'Dra. María Pérez', body: chatBody });
  assert.deepEqual(push.data, { type: 'chat', uid: 'p1', conversationId: 'p1_d1' });
  assert.equal(push.android.notification.tag, 'chat-p1_d1');
  assert.ok(push.apns.headers['apns-collapse-id'].length <= 64);
  assert.ok(!JSON.stringify(push).includes(fromDoctor.text));
});
