async function createNotification(db, { userId, title, body, category = 'transaksi', metadata = {} }) {
  return db.notification.create({ data: { userId, title, body, category, metadata } });
}

module.exports = { createNotification };
