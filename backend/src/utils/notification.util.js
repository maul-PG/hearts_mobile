const { sendPushToUser } = require('../services/push.service');

async function createNotification(db, { userId, title, body, category = 'transaksi', metadata = {} }) {
  const notification = await db.notification.create({
    data: { userId, title, body, category, metadata },
  });

  setImmediate(() => {
    sendPushToUser(db, userId, {
      title,
      body,
      data: { category, notificationId: notification.id, ...metadata },
    }).catch((error) => {
      console.warn('Push notification gagal dikirim:', error.message);
    });
  });

  return notification;
}

module.exports = { createNotification };
