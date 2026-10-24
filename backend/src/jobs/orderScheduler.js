const prisma = require('../config/prisma');
const { createNotification } = require('../utils/notification.util');

const ORDER_SWEEP_MS = 60 * 1000;
let timer = null;
let running = false;

const TRACKING_STAGES = [
  { status: 'IN_TRANSIT', afterMs: 6 * 60 * 60 * 1000, location: 'Transit hub regional' },
  { status: 'OUT_FOR_DELIVERY', afterMs: 24 * 60 * 60 * 1000, location: 'Kota tujuan' },
];

async function advanceTrackingEvents(order, now) {
  if (!order.shippedAt) return;
  const shippedAt = new Date(order.shippedAt);
  const events = Array.isArray(order.trackingEvents) ? order.trackingEvents : [];
  const existing = new Set(events.map((event) => event?.status));
  const due = TRACKING_STAGES.filter(
    (stage) => !existing.has(stage.status) && now.getTime() >= shippedAt.getTime() + stage.afterMs,
  );
  if (due.length === 0) return;

  const nextEvents = [
    ...events,
    ...due.map((stage) => ({
      status: stage.status,
      location: stage.location,
      occurredAt: new Date(shippedAt.getTime() + stage.afterMs).toISOString(),
    })),
  ];
  const updated = await prisma.order.updateMany({
    where: { id: order.id, status: 'SHIPPED' },
    data: { trackingEvents: nextEvents },
  });
  if (updated.count !== 1) return;

  if (due.some((stage) => stage.status === 'OUT_FOR_DELIVERY')) {
    await createNotification(prisma, {
      userId: order.buyerId,
      title: 'Paket sedang diantar',
      body: `Order #${order.id.slice(0, 8)} keluar dari hub dan menuju alamat tujuan.`,
      metadata: { orderId: order.id },
    });
  }
}

async function refundExpiredOrder(order) {
  return prisma.$transaction(async (tx) => {
    const claimed = await tx.order.updateMany({
      where: { id: order.id, status: order.status },
      data: { status: 'CANCELLED', codPaymentToken: null, disputeResolution: 'AUTO_REFUND_TIMEOUT' },
    });
    if (claimed.count !== 1) return false;
    const buyer = await tx.user.findUnique({ where: { id: order.buyerId } });
    const newBalance = Number(buyer.walletBalance) + Number(order.netPaidIdr);
    await tx.user.update({ where: { id: buyer.id }, data: { walletBalance: newBalance } });
    await tx.walletTransaction.create({
      data: {
        userId: buyer.id,
        orderId: order.id,
        type: 'ESCROW_REFUND',
        amountIdr: Number(order.netPaidIdr),
        balanceAfter: newBalance,
        description: `Auto-refund timeout order #${order.id.slice(0, 8)}`,
      },
    });
    await createNotification(tx, { userId: order.buyerId, title: 'Dana dikembalikan otomatis', body: `Order ${order.id.slice(0, 8)} melewati batas waktu dan dana dikembalikan.`, metadata: { orderId: order.id } });
    await createNotification(tx, { userId: order.sellerId, title: 'Order timeout', body: `Order ${order.id.slice(0, 8)} dibatalkan karena melewati batas waktu.`, metadata: { orderId: order.id } });
    await tx.product.update({ where: { id: order.productId }, data: { status: 'AVAILABLE' } });
    const conversation = await tx.chatConversation.findUnique({
      where: { buyerId_sellerId_productId: { buyerId: order.buyerId, sellerId: order.sellerId, productId: order.productId } },
    });
    if (conversation) {
      const content = `SYSTEM • Pesanan ${order.id.slice(0, 8)} melewati batas waktu. Dana ${Number(order.netPaidIdr).toLocaleString('id-ID')} dikembalikan ke buyer.`;
      await tx.chatMessage.create({ data: { conversationId: conversation.id, senderId: order.buyerId, messageType: 'SYSTEM', content } });
      await tx.chatConversation.update({ where: { id: conversation.id }, data: { lastMessage: content, lastSenderId: order.buyerId } });
    }
    return true;
  });
}

async function releaseDeliveredOrder(order) {
  return prisma.$transaction(async (tx) => {
    const claimed = await tx.order.updateMany({
      where: { id: order.id, status: 'DELIVERED_PENDING_CONFIRMATION' },
      data: { status: 'COMPLETED', completedAt: new Date(), disputeResolution: 'AUTO_RELEASE_48H' },
    });
    if (claimed.count !== 1) return false;
    const seller = await tx.user.findUnique({ where: { id: order.sellerId } });
    const balance = Number(seller.walletBalance) + Number(order.netPaidIdr);
    await tx.user.update({ where: { id: seller.id }, data: { walletBalance: balance } });
    await tx.walletTransaction.create({
      data: {
        userId: seller.id,
        orderId: order.id,
        type: 'ESCROW_RELEASE',
        amountIdr: Number(order.netPaidIdr),
        balanceAfter: balance,
        description: `Auto-release setelah bukti penerimaan #${order.id.slice(0, 8)}`,
      },
    });
    await createNotification(tx, { userId: order.buyerId, title: 'Escrow otomatis selesai', body: `Dana order ${order.id.slice(0, 8)} dicairkan setelah 48 jam.`, metadata: { orderId: order.id } });
    await createNotification(tx, { userId: order.sellerId, title: 'Dana penjualan cair', body: `Dana order ${order.id.slice(0, 8)} masuk ke saldo seller.`, metadata: { orderId: order.id } });
    await tx.product.update({ where: { id: order.productId }, data: { status: 'SOLD' } });
    return true;
  });
}

async function sweepOrders(now = new Date()) {
  if (running) return;
  running = true;
  try {
    const expired = await prisma.order.findMany({
      where: {
        status: 'PAID_IN_ESCROW',
        OR: [
          { fulfillmentMethod: 'COD', codDeadlineAt: { lte: now } },
          { fulfillmentMethod: 'DELIVERY', onlineDeadlineAt: { lte: now } },
        ],
      },
    });
    for (const order of expired) await refundExpiredOrder(order);

    const autoReleaseBefore = new Date(now.getTime() - 48 * 60 * 60 * 1000);
    const delivered = await prisma.order.findMany({
      where: { status: 'DELIVERED_PENDING_CONFIRMATION', deliveredAt: { lte: autoReleaseBefore } },
    });
    for (const order of delivered) await releaseDeliveredOrder(order);

    const shipped = await prisma.order.findMany({
      where: { status: 'SHIPPED', fulfillmentMethod: 'DELIVERY', shippedAt: { not: null } },
      take: 200,
    });
    for (const order of shipped) await advanceTrackingEvents(order, now);
  } catch (error) {
    console.error('Order scheduler sweep error:', error);
  } finally {
    running = false;
  }
}

function startOrderScheduler() {
  if (timer) return;
  timer = setInterval(() => sweepOrders(), ORDER_SWEEP_MS);
  timer.unref();
  void sweepOrders();
}

function stopOrderScheduler() {
  if (timer) clearInterval(timer);
  timer = null;
}

module.exports = { sweepOrders, startOrderScheduler, stopOrderScheduler };
