const { initializeApp } = require('firebase-admin/app');
const { getFirestore } = require('firebase-admin/firestore');
const { getMessaging } = require('firebase-admin/messaging');
const { onDocumentCreated } = require('firebase-functions/v2/firestore');

initializeApp();

const db = getFirestore();
const region = 'asia-southeast1';

async function sendChatPush(uid, { title, body, data }) {
  if (!uid) return;
  const tokenRef = db.collection('user_push_tokens').doc(uid);
  const tokenSnapshot = await tokenRef.get();
  const token = tokenSnapshot.get('token');
  if (typeof token !== 'string' || token.length === 0) return;
  const mutedRoomIds = tokenSnapshot.get('mutedRoomIds');
  if (Array.isArray(mutedRoomIds) && mutedRoomIds.includes(data.roomId)) return;

  try {
    await getMessaging().send({
      token,
      notification: { title, body },
      data,
      android: { priority: 'high' },
      apns: { payload: { aps: { sound: 'default' } } },
    });
  } catch (error) {
    const code = error && error.code;
    if (
      code === 'messaging/registration-token-not-registered' ||
      code === 'messaging/invalid-registration-token'
    ) {
      await tokenRef.delete();
      return;
    }
    throw error;
  }
}

function notificationFor(message, scope, roomId) {
  const senderName = String(message.senderName || 'Pāḷi Learner').slice(0, 80);
  const request = scope === 'directMessage' && message.isFirstDmMessage === true;
  return {
    title: request ? 'New Pāḷi chat request' : 'New Pāḷi message',
    body: `${senderName} sent you a message`,
    data: { type: 'chat', scope, roomId: String(roomId), messageId: String(message.id || '') },
  };
}

exports.notifyDmMessage = onDocumentCreated(
  { document: 'dm_rooms/{dmId}/messages/{messageId}', region },
  async (event) => {
    const snapshot = event.data;
    if (!snapshot) return;
    const message = snapshot.data();
    const roomSnapshot = await db.collection('dm_rooms').doc(event.params.dmId).get();
    if (!roomSnapshot.exists) return;
    const room = roomSnapshot.data();
    if (!Array.isArray(room.participants) || room.status === 'declined') return;
    const recipientUid = room.participants.find((uid) => uid !== message.senderId);
    if (!recipientUid) return;

    const payload = notificationFor(
      { ...message, id: snapshot.id, isFirstDmMessage: room.status === 'pending' },
      'directMessage',
      event.params.dmId,
    );
    await sendChatPush(recipientUid, payload);
  },
);

exports.notifyPrivateRoomMessage = onDocumentCreated(
  { document: 'private_rooms/{roomCode}/messages/{messageId}', region },
  async (event) => {
    const snapshot = event.data;
    if (!snapshot) return;
    const message = snapshot.data();
    const roomSnapshot = await db.collection('private_rooms').doc(event.params.roomCode).get();
    if (!roomSnapshot.exists) return;
    const members = roomSnapshot.get('memberUids');
    if (!Array.isArray(members)) return;

    const payload = notificationFor(
      { ...message, id: snapshot.id },
      'privateRoom',
      event.params.roomCode,
    );
    const recipients = [...new Set(members)].filter((uid) => uid !== message.senderId);
    await Promise.all(recipients.map((uid) => sendChatPush(uid, payload)));
  },
);
