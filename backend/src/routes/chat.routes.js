const express = require('express');
const { z } = require('zod');
const prisma = require('../config/prisma');
const { sendSuccess, sendError, ApiError } = require('../utils/response.util');
const { requireAuth } = require('../middlewares/auth.middleware');
const { validateBody } = require('../middlewares/validate.middleware');
const { assertProductNotAuctionLocked } = require('../services/auction.service');

const router = express.Router();

const startConversationSchema = z.object({
  productId: z.string().uuid('Format productId tidak valid'),
});

const sendMessageSchema = z.object({
  content: z.string().min(1, 'Pesan tidak boleh kosong').max(1000, 'Pesan maksimal 1000 karakter'),
});

const makeOfferSchema = z.object({
  offerPriceIdr: z.number().positive('Nominal tawaran harus lebih dari 0'),
});

const offerActionSchema = z.object({
  action: z.enum(['ACCEPT', 'DECLINE', 'COUNTER']),
  counterPriceIdr: z.number().positive('Nominal tawar balik harus lebih dari 0').optional(),
});

function formatIdr(amount) {
  return Number(amount).toLocaleString('id-ID');
}

// 1. GET /api/chat/conversations: List all conversations of current user
router.get('/conversations', requireAuth, async (req, res) => {
  try {
    const userId = req.user.id;

    const conversations = await prisma.chatConversation.findMany({
      where: {
        OR: [
          { buyerId: userId },
          { sellerId: userId },
        ],
      },
      orderBy: { updatedAt: 'desc' },
      include: {
        product: {
          select: {
            id: true,
            title: true,
            priceIdr: true,
            imageUrl: true,
            category: true,
            size: true,
            conditionRating: true,
            status: true,
            sellerId: true,
          },
        },
        buyer: {
          select: { id: true, username: true, fullName: true, avatarUrl: true },
        },
        seller: {
          select: { id: true, username: true, fullName: true, avatarUrl: true },
        },
        messages: {
          take: 1,
          orderBy: { createdAt: 'desc' },
        },
      },
    });

    // Compute unread message count for each conversation
    const formatted = await Promise.all(
      conversations.map(async (c) => {
        const unreadCount = await prisma.chatMessage.count({
          where: {
            conversationId: c.id,
            isRead: false,
            senderId: { not: userId },
          },
        });

        return {
          id: c.id,
          productId: c.productId,
          buyerId: c.buyerId,
          sellerId: c.sellerId,
          lastMessage: c.lastMessage,
          lastSenderId: c.lastSenderId,
          updatedAt: c.updatedAt,
          createdAt: c.createdAt,
          unreadCount,
          product: c.product ? {
            ...c.product,
            priceIdr: Number(c.product.priceIdr),
          } : null,
          buyer: c.buyer,
          seller: c.seller,
          latestMessage: c.messages[0] ? {
            ...c.messages[0],
            offerPriceIdr: c.messages[0].offerPriceIdr ? Number(c.messages[0].offerPriceIdr) : null,
          } : null,
        };
      })
    );

    return sendSuccess(res, { conversations: formatted });
  } catch (error) {
    console.error('GET /api/chat/conversations error:', error);
    return sendError(res, 500, 'INTERNAL_SERVER_ERROR', 'Gagal memuat daftar percakapan.');
  }
});

// 2. POST /api/chat/conversations: Start or retrieve existing conversation for a product
router.post('/conversations', requireAuth, validateBody(startConversationSchema), async (req, res) => {
  try {
    const { productId } = req.body;
    const userId = req.user.id;

    const product = await prisma.product.findUnique({
      where: { id: productId },
      include: {
        seller: {
          select: { id: true, username: true, fullName: true, avatarUrl: true },
        },
      },
    });

    if (!product) {
      throw new ApiError(404, 'PRODUCT_NOT_FOUND', 'Barang tidak ditemukan.');
    }

    if (product.sellerId === userId) {
      throw new ApiError(400, 'CANNOT_CHAT_OWN_PRODUCT', 'Anda tidak dapat memulai obrolan dengan barang dagangan sendiri.');
    }

    // Find existing conversation between buyer and seller for this product
    let conversation = await prisma.chatConversation.findUnique({
      where: {
        buyerId_sellerId_productId: {
          buyerId: userId,
          sellerId: product.sellerId,
          productId: product.id,
        },
      },
      include: {
        product: {
          select: {
            id: true,
            title: true,
            priceIdr: true,
            imageUrl: true,
            category: true,
            size: true,
            conditionRating: true,
            status: true,
            sellerId: true,
          },
        },
        buyer: { select: { id: true, username: true, fullName: true, avatarUrl: true } },
        seller: { select: { id: true, username: true, fullName: true, avatarUrl: true } },
      },
    });

    if (!conversation) {
      conversation = await prisma.chatConversation.create({
        data: {
          productId: product.id,
          buyerId: userId,
          sellerId: product.sellerId,
          lastMessage: 'Percakapan baru dimulai',
          lastSenderId: userId,
        },
        include: {
          product: {
            select: {
              id: true,
              title: true,
              priceIdr: true,
              imageUrl: true,
              category: true,
              size: true,
              conditionRating: true,
              status: true,
              sellerId: true,
            },
          },
          buyer: { select: { id: true, username: true, fullName: true, avatarUrl: true } },
          seller: { select: { id: true, username: true, fullName: true, avatarUrl: true } },
        },
      });
    }

    return sendSuccess(res, {
      conversation: {
        ...conversation,
        product: conversation.product ? {
          ...conversation.product,
          priceIdr: Number(conversation.product.priceIdr),
        } : null,
      },
    }, 200);
  } catch (error) {
    if (error instanceof ApiError) {
      return sendError(res, error.statusCode, error.code, error.message);
    }
    console.error('POST /api/chat/conversations error:', error);
    return sendError(res, 500, 'INTERNAL_SERVER_ERROR', 'Gagal memulai ruang percakapan.');
  }
});

// 3. GET /api/chat/conversations/:id/messages: Load messages and mark unread as read
router.get('/conversations/:id/messages', requireAuth, async (req, res) => {
  try {
    const { id } = req.params;
    const userId = req.user.id;

    const conversation = await prisma.chatConversation.findUnique({
      where: { id },
      include: {
        product: {
          select: {
            id: true,
            title: true,
            priceIdr: true,
            imageUrl: true,
            category: true,
            size: true,
            conditionRating: true,
            status: true,
            sellerId: true,
          },
        },
        buyer: { select: { id: true, username: true, fullName: true, avatarUrl: true } },
        seller: { select: { id: true, username: true, fullName: true, avatarUrl: true } },
      },
    });

    if (!conversation) {
      throw new ApiError(404, 'CONVERSATION_NOT_FOUND', 'Ruang percakapan tidak ditemukan.');
    }

    if (conversation.buyerId !== userId && conversation.sellerId !== userId) {
      throw new ApiError(403, 'FORBIDDEN', 'Anda tidak memiliki akses ke percakapan ini.');
    }

    // Mark messages from other party as read
    await prisma.chatMessage.updateMany({
      where: {
        conversationId: id,
        isRead: false,
        senderId: { not: userId },
      },
      data: { isRead: true },
    });

    const messages = await prisma.chatMessage.findMany({
      where: { conversationId: id },
      orderBy: { createdAt: 'asc' },
      include: {
        sender: {
          select: { id: true, username: true, fullName: true, avatarUrl: true },
        },
      },
    });

    const formattedMessages = messages.map((m) => ({
      id: m.id,
      conversationId: m.conversationId,
      senderId: m.senderId,
      messageType: m.messageType,
      content: m.content,
      offerPriceIdr: m.offerPriceIdr ? Number(m.offerPriceIdr) : null,
      offerStatus: m.offerStatus,
      isRead: m.isRead,
      createdAt: m.createdAt,
      sender: m.sender,
    }));

    const codOrder = conversation.productId
      ? await prisma.order.findFirst({
          where: {
            productId: conversation.productId,
            buyerId: conversation.buyerId,
            sellerId: conversation.sellerId,
            fulfillmentMethod: 'COD',
            status: { in: ['PAID_IN_ESCROW', 'COD_PAID', 'COD_PROOF_UPLOADED'] },
          },
          orderBy: { createdAt: 'desc' },
          include: { codSpot: true },
        })
      : null;

    const codProposal = codOrder && Array.isArray(codOrder.trackingEvents)
      ? [...codOrder.trackingEvents].reverse().find((event) => event?.status === 'MEETUP_PROPOSED')
      : null;

    return sendSuccess(res, {
      conversation: {
        ...conversation,
        product: conversation.product ? {
          ...conversation.product,
          priceIdr: Number(conversation.product.priceIdr),
        } : null,
      },
      messages: formattedMessages,
      codOrder: codOrder ? {
        id: codOrder.id,
        status: codOrder.status,
        codMeetupStatus: codOrder.codMeetupStatus,
        codMeetupAt: codOrder.codMeetupAt,
        codDeadlineAt: codOrder.codDeadlineAt,
        codSpot: codOrder.codSpot,
        codProposerId: codProposal?.proposerId ?? null,
      } : null,
    });
  } catch (error) {
    if (error instanceof ApiError) {
      return sendError(res, error.statusCode, error.code, error.message);
    }
    console.error('GET /api/chat/conversations/:id/messages error:', error);
    return sendError(res, 500, 'INTERNAL_SERVER_ERROR', 'Gagal memuat pesan obrolan.');
  }
});

// 4. POST /api/chat/conversations/:id/messages: Send text message
router.post('/conversations/:id/messages', requireAuth, validateBody(sendMessageSchema), async (req, res) => {
  try {
    const { id } = req.params;
    const { content } = req.body;
    const userId = req.user.id;

    const conversation = await prisma.chatConversation.findUnique({
      where: { id },
    });

    if (!conversation) {
      throw new ApiError(404, 'CONVERSATION_NOT_FOUND', 'Ruang percakapan tidak ditemukan.');
    }

    if (conversation.buyerId !== userId && conversation.sellerId !== userId) {
      throw new ApiError(403, 'FORBIDDEN', 'Anda tidak memiliki akses ke percakapan ini.');
    }

    const message = await prisma.chatMessage.create({
      data: {
        conversationId: id,
        senderId: userId,
        messageType: 'TEXT',
        content: content.trim(),
        isRead: false,
      },
      include: {
        sender: {
          select: { id: true, username: true, fullName: true, avatarUrl: true },
        },
      },
    });

    // Update conversation lastMessage
    await prisma.chatConversation.update({
      where: { id },
      data: {
        lastMessage: content.trim(),
        lastSenderId: userId,
        updatedAt: new Date(),
      },
    });

    return sendSuccess(res, {
      message: {
        ...message,
        offerPriceIdr: null,
      },
    }, 201);
  } catch (error) {
    if (error instanceof ApiError) {
      return sendError(res, error.statusCode, error.code, error.message);
    }
    console.error('POST /api/chat/conversations/:id/messages error:', error);
    return sendError(res, 500, 'INTERNAL_SERVER_ERROR', 'Gagal mengirim pesan.');
  }
});

// 5. POST /api/chat/conversations/:id/offer: Make an offer (Lowball filter)
router.post('/conversations/:id/offer', requireAuth, validateBody(makeOfferSchema), async (req, res) => {
  try {
    const { id } = req.params;
    const { offerPriceIdr } = req.body;
    const userId = req.user.id;

    const conversation = await prisma.chatConversation.findUnique({
      where: { id },
      include: { product: true },
    });

    if (!conversation) {
      throw new ApiError(404, 'CONVERSATION_NOT_FOUND', 'Ruang percakapan tidak ditemukan.');
    }

    if (conversation.buyerId !== userId && conversation.sellerId !== userId) {
      throw new ApiError(403, 'FORBIDDEN', 'Anda tidak memiliki akses ke percakapan ini.');
    }

    if (!conversation.product) {
      throw new ApiError(400, 'NO_PRODUCT_ATTACHED', 'Tidak ada barang yang ditautkan pada percakapan ini.');
    }

    if (conversation.product.status !== 'AVAILABLE') {
      throw new ApiError(400, 'PRODUCT_NOT_AVAILABLE', 'Barang ini sudah tidak tersedia untuk ditawar.');
    }

    await assertProductNotAuctionLocked(
      prisma,
      conversation.productId,
      'Barang ini sedang terikat sesi lelang dan tidak dapat ditawar lewat chat.'
    );

    if (userId === conversation.buyerId) {
      const seller = await prisma.user.findUnique({ where: { id: conversation.sellerId } });
      if (seller && seller.isVacationMode) {
        throw new ApiError(400, 'SELLER_ON_VACATION', 'Penjual sedang dalam Mode Libur Toko dan tidak dapat menerima penawaran saat ini.');
      }
    }

    const origPrice = Number(conversation.product.priceIdr);
    const lowballThreshold = origPrice * 0.70; // 70% threshold (FR-57)

    // Check if lowball
    const isLowball = offerPriceIdr < lowballThreshold;
    const offerStatus = isLowball ? 'DECLINED' : 'PENDING';
    const content = isLowball
      ? `Mengajukan tawaran Rp ${formatIdr(offerPriceIdr)} (Otomatis ditolak sistem: di bawah 70% harga asli Rp ${formatIdr(origPrice)})`
      : `Mengajukan tawaran harga resmi sebesar Rp ${formatIdr(offerPriceIdr)}`;

    const message = await prisma.chatMessage.create({
      data: {
        conversationId: id,
        senderId: userId,
        messageType: 'OFFER',
        content,
        offerPriceIdr,
        offerStatus,
        isRead: false,
      },
      include: {
        sender: {
          select: { id: true, username: true, fullName: true, avatarUrl: true },
        },
      },
    });

    await prisma.chatConversation.update({
      where: { id },
      data: {
        lastMessage: content,
        lastSenderId: userId,
        updatedAt: new Date(),
      },
    });

    return sendSuccess(res, {
      message: {
        ...message,
        offerPriceIdr: Number(message.offerPriceIdr),
      },
      isLowballAutoDeclined: isLowball,
    }, 201);
  } catch (error) {
    if (error instanceof ApiError) {
      return sendError(res, error.statusCode, error.code, error.message);
    }
    console.error('POST /api/chat/conversations/:id/offer error:', error);
    return sendError(res, 500, 'INTERNAL_SERVER_ERROR', 'Gagal mengajukan tawaran.');
  }
});

// 6. PATCH /api/chat/messages/:messageId/offer-action: Accept, Decline, or Counter-Offer
router.patch('/messages/:messageId/offer-action', requireAuth, validateBody(offerActionSchema), async (req, res) => {
  try {
    const { messageId } = req.params;
    const { action, counterPriceIdr } = req.body;
    const userId = req.user.id;

    const offerMessage = await prisma.chatMessage.findUnique({
      where: { id: messageId },
      include: {
        conversation: {
          include: { product: true },
        },
      },
    });

    if (!offerMessage) {
      throw new ApiError(404, 'MESSAGE_NOT_FOUND', 'Pesan tawaran tidak ditemukan.');
    }

    if (offerMessage.messageType !== 'OFFER') {
      throw new ApiError(400, 'NOT_AN_OFFER', 'Pesan ini bukan merupakan tawaran harga.');
    }

    if (offerMessage.offerStatus !== 'PENDING') {
      throw new ApiError(400, 'OFFER_ALREADY_RESOLVED', `Tawaran sudah berstatus ${offerMessage.offerStatus}.`);
    }

    const { conversation } = offerMessage;

    // The user responding MUST be the other party in the conversation (not the sender of this offer)
    if (offerMessage.senderId === userId) {
      throw new ApiError(400, 'CANNOT_RESPOND_OWN_OFFER', 'Anda tidak dapat merespons tawaran yang Anda ajukan sendiri.');
    }

    if (conversation.buyerId !== userId && conversation.sellerId !== userId) {
      throw new ApiError(403, 'FORBIDDEN', 'Anda tidak memiliki akses ke tawaran ini.');
    }

    await assertProductNotAuctionLocked(
      prisma,
      conversation.productId,
      'Barang ini sedang terikat sesi lelang sehingga tawaran chat tidak dapat diproses.'
    );

    let updatedOffer;
    let systemMessage = null;
    let counterMessage = null;

    if (action === 'ACCEPT') {
      updatedOffer = await prisma.chatMessage.update({
        where: { id: messageId },
        data: { offerStatus: 'ACCEPTED' },
      });

      systemMessage = await prisma.chatMessage.create({
        data: {
          conversationId: conversation.id,
          senderId: userId,
          messageType: 'SYSTEM',
          content: `✅ Tawaran harga Rp ${formatIdr(offerMessage.offerPriceIdr)} DITERIMA! Pembeli dapat langsung melanjutkan ke pembayaran dengan harga diskon.`,
          isRead: false,
        },
      });

      await prisma.chatConversation.update({
        where: { id: conversation.id },
        data: {
          lastMessage: `Tawaran Rp ${formatIdr(offerMessage.offerPriceIdr)} disepakati`,
          lastSenderId: userId,
          updatedAt: new Date(),
        },
      });
    } else if (action === 'DECLINE') {
      updatedOffer = await prisma.chatMessage.update({
        where: { id: messageId },
        data: { offerStatus: 'DECLINED' },
      });

      systemMessage = await prisma.chatMessage.create({
        data: {
          conversationId: conversation.id,
          senderId: userId,
          messageType: 'SYSTEM',
          content: `❌ Tawaran harga Rp ${formatIdr(offerMessage.offerPriceIdr)} DITOLAK.`,
          isRead: false,
        },
      });

      await prisma.chatConversation.update({
        where: { id: conversation.id },
        data: {
          lastMessage: `Tawaran Rp ${formatIdr(offerMessage.offerPriceIdr)} ditolak`,
          lastSenderId: userId,
          updatedAt: new Date(),
        },
      });
    } else if (action === 'COUNTER') {
      if (!counterPriceIdr || counterPriceIdr <= 0) {
        throw new ApiError(400, 'INVALID_COUNTER_PRICE', 'Nominal tawar balik wajib diisi.');
      }

      // Mark old offer as COUNTERED
      updatedOffer = await prisma.chatMessage.update({
        where: { id: messageId },
        data: { offerStatus: 'COUNTERED' },
      });

      // Create new offer message representing the counter-offer
      const content = `Tawar Balik Resmi: Rp ${formatIdr(counterPriceIdr)}`;
      counterMessage = await prisma.chatMessage.create({
        data: {
          conversationId: conversation.id,
          senderId: userId,
          messageType: 'OFFER',
          content,
          offerPriceIdr: counterPriceIdr,
          offerStatus: 'PENDING',
          isRead: false,
        },
        include: {
          sender: { select: { id: true, username: true, fullName: true, avatarUrl: true } },
        },
      });

      await prisma.chatConversation.update({
        where: { id: conversation.id },
        data: {
          lastMessage: content,
          lastSenderId: userId,
          updatedAt: new Date(),
        },
      });
    }

    return sendSuccess(res, {
      action,
      updatedOffer: {
        ...updatedOffer,
        offerPriceIdr: updatedOffer.offerPriceIdr ? Number(updatedOffer.offerPriceIdr) : null,
      },
      systemMessage,
      counterMessage: counterMessage ? {
        ...counterMessage,
        offerPriceIdr: Number(counterMessage.offerPriceIdr),
      } : null,
    });
  } catch (error) {
    if (error instanceof ApiError) {
      return sendError(res, error.statusCode, error.code, error.message);
    }
    console.error('PATCH /api/chat/messages/:messageId/offer-action error:', error);
    return sendError(res, 500, 'INTERNAL_SERVER_ERROR', 'Gagal memproses aksi tawaran.');
  }
});

module.exports = router;
