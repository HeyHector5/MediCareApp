// Push for new chat messages. Never includes the message text: this is a
// medical app and health details must not show on the lock screen.
const chatBody = 'Te envió un mensaje nuevo.';

/**
 * Who receives the push for `message` and the name shown as its title.
 * Returns null when there is nobody to notify: no conversation, a sender who
 * is not a participant, or no participant other than the sender.
 */
function chatNotice(conversation, message) {
  const senderId = message?.senderId;
  const participants = conversation?.participants;
  if (!senderId || !Array.isArray(participants) || !participants.includes(senderId)) return null;
  const recipientId = participants.find(uid => uid && uid !== senderId);
  if (!recipientId) return null;
  const senderName = senderId === conversation.doctorId ? conversation.doctorName : conversation.patientName;
  return { recipientId, senderName: senderName || 'MediCare' };
}

/** FCM message for one device of the recipient. */
function chatPush(token, notice, conversationId) {
  const tag = `chat-${conversationId}`;
  return {
    token,
    notification: { title: notice.senderName, body: chatBody },
    data: { type: 'chat', uid: notice.recipientId, conversationId },
    // One notification per conversation: a new message replaces the previous one.
    android: { notification: { tag } },
    webpush: { notification: { tag } },
    apns: { headers: { 'apns-collapse-id': tag.slice(0, 64) } },
  };
}

module.exports = { chatNotice, chatPush, chatBody };
