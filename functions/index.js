// functions/index.js
// Sends an FCM notification to the "chat" topic whenever a new message
// is created in /chat. Deploy with: firebase deploy --only functions

const { onDocumentCreated } = require('firebase-functions/v2/firestore');
const { initializeApp }     = require('firebase-admin/app');
const { getMessaging }      = require('firebase-admin/messaging');

initializeApp();

exports.sendChatNotification = onDocumentCreated(
  'chat/{messageId}',
  async (event) => {
    const data = event.data?.data();
    if (!data) return null;

    // Skip if message was already deleted for everyone
    if (data.deletedForEveryone) return null;

    const sender = data.username || 'Someone';
    let body;
    switch (data.type) {
      case 'image': body = `${sender} sent a photo 📷`;         break;
      case 'voice': body = `${sender} sent a voice message 🎵`; break;
      default:
        body = `${sender}: ${data.text || ''}`;
        if (body.length > 100) body = body.substring(0, 97) + '...';
    }

    const message = {
      notification: { title: 'FlutterChat', body },
      data: {
        messageId : event.params.messageId,
        senderUid : data.userId || '',
        click_action: 'FLUTTER_NOTIFICATION_CLICK',
      },
      topic: 'chat',        // All users subscribed to this topic receive it
      android: {
        priority: 'high',
        notification: { sound: 'default', channelId: 'chat_channel' },
      },
      apns: {
        payload: { aps: { sound: 'default' } },
      },
    };

    try {
      await getMessaging().send(message);
      console.log(`✅ Notification sent for ${event.params.messageId}`);
    } catch (err) {
      console.error('❌ Error sending notification:', err);
    }

    return null;
  }
);
