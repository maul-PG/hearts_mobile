import 'dart:async';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../core/constants/api_constants.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/currency_converter.dart';
import '../../core/utils/map_utils.dart';
import '../../providers/auth_provider.dart';
import '../../providers/catalog_provider.dart';
import '../../providers/chat_provider.dart';
import '../../providers/wallet_order_provider.dart';
import '../catalog/checkout_sheet.dart';
import '../catalog/product_detail_screen.dart';
import '../profile/public_profile_screen.dart';
import 'cod_proposal_sheet.dart';

class ChatScreen extends StatefulWidget {
  final Map<String, dynamic> conversation;

  const ChatScreen({super.key, required this.conversation});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _messageController = TextEditingController();
  final _scrollController = ScrollController();
  Timer? _pollingTimer;
  bool _isSending = false;
  bool _isAcceptingCod = false;

  @override
  void initState() {
    super.initState();
    final convId = widget.conversation['id'] as String;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<ChatProvider>().loadMessages(convId).then((_) => _scrollToBottom());
    });

    // Light polling every 4 seconds to sync incoming chat messages & offer responses
    _pollingTimer = Timer.periodic(const Duration(seconds: 4), (_) {
      if (mounted) {
        context.read<ChatProvider>().loadMessages(convId);
      }
    });
  }

  @override
  void dispose() {
    _pollingTimer?.cancel();
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    if (_scrollController.hasClients) {
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent + 80,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    }
  }

  Future<void> _handleSendMessage() async {
    final text = _messageController.text.trim();
    if (text.isEmpty || _isSending) return;

    setState(() => _isSending = true);
    final convId = widget.conversation['id'] as String;

    try {
      _messageController.clear();
      await context.read<ChatProvider>().sendMessage(convId, text);
      _scrollToBottom();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal mengirim pesan: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isSending = false);
    }
  }

  void _openMakeOfferSheet(Map<String, dynamic>? product) {
    if (product == null) return;
    final double origPrice = (product['priceIdr'] as num?)?.toDouble() ?? 0.0;
    final offerController = TextEditingController();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (modalCtx, setModalState) {
            final double? enteredPrice = double.tryParse(offerController.text.replaceAll(RegExp(r'[^0-9]'), ''));
            final bool isBelowLowball = enteredPrice != null && enteredPrice < (origPrice * 0.70);

            return Container(
              padding: EdgeInsets.only(
                left: 20,
                right: 20,
                top: 20,
                bottom: MediaQuery.of(modalCtx).viewInsets.bottom + 24,
              ),
              decoration: const BoxDecoration(
                color: AppColors.neutral,
                borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.lg)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Expanded(
                        child: Text(
                          'TAWAR HARGA (MAKE AN OFFER)',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1.0,
                            fontFamily: 'PlayfairDisplay',
                            color: AppColors.primary,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close_rounded, size: 20),
                        onPressed: () => Navigator.pop(ctx),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    product['title'] ?? '',
                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Harga Asli: ${CurrencyConverter.format(origPrice)}',
                    style: const TextStyle(fontSize: 12, color: AppColors.secondary),
                  ),
                  const SizedBox(height: 14),

                  // Preset Discount Chips
                  const Text('Opsi Potongan Cepat:', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: AppColors.secondary)),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    children: [0.05, 0.10, 0.15, 0.20].map((pct) {
                      final targetVal = (origPrice * (1.0 - pct)).round();
                      final pctLabel = '-${(pct * 100).toInt()}%';
                      return ActionChip(
                        backgroundColor: AppColors.surface,
                        side: const BorderSide(color: AppColors.border),
                        label: Text('$pctLabel (${CurrencyConverter.format(targetVal.toDouble())})', style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600)),
                        onPressed: () {
                          setModalState(() {
                            offerController.text = targetVal.toString();
                          });
                        },
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 14),

                  // Custom Offer Input
                  TextField(
                    controller: offerController,
                    keyboardType: TextInputType.number,
                    onChanged: (_) => setModalState(() {}),
                    decoration: InputDecoration(
                      labelText: 'Nominal Tawaran (IDR)',
                      hintText: 'Contoh: ${(origPrice * 0.85).round()}',
                      prefixText: 'Rp ',
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),

                  // Anti-Lowball Alert (FR-57)
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: isBelowLowball
                          ? AppColors.statusError.withValues(alpha: 0.1)
                          : AppColors.surface,
                      borderRadius: BorderRadius.circular(AppRadius.sm),
                      border: Border.all(
                        color: isBelowLowball ? AppColors.statusError : AppColors.border,
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          isBelowLowball ? Icons.warning_amber_rounded : Icons.info_outline,
                          size: 16,
                          color: isBelowLowball ? AppColors.statusError : AppColors.secondary,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            isBelowLowball
                                ? 'Peringatan: Tawaran di bawah 70% (< ${CurrencyConverter.format(origPrice * 0.70)}) akan otomatis ditolak sistem.'
                                : 'Batas tawar wajar minimal 70% dari harga asli (${CurrencyConverter.format(origPrice * 0.70)}).',
                            style: TextStyle(
                              fontSize: 11,
                              color: isBelowLowball ? AppColors.statusError : AppColors.secondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: AppColors.neutral,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                      onPressed: (enteredPrice == null || enteredPrice <= 0)
                          ? null
                          : () async {
                              Navigator.pop(ctx);
                              final convId = widget.conversation['id'] as String;
                              final chatProvider = context.read<ChatProvider>();
                              try {
                                final res = await chatProvider.makeOffer(convId, enteredPrice);
                                _scrollToBottom();
                                if (mounted && res['isLowballAutoDeclined'] == true) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text('Tawaran terlalu rendah (<70%) sehingga otomatis ditolak sistem.'),
                                      backgroundColor: AppColors.statusError,
                                    ),
                                  );
                                }
                              } catch (e) {
                                if (mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(content: Text('Gagal mengirim tawaran: $e')),
                                  );
                                }
                              }
                            },
                      child: const Text('KIRIM TAWARAN RESMI', style: TextStyle(fontWeight: FontWeight.w700, letterSpacing: 1)),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  void _openCounterOfferDialog({
    required String messageId,
    required double currentOfferPrice,
    required double origPrice,
  }) {
    final counterController = TextEditingController(text: currentOfferPrice.round().toString());

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.neutral,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.md)),
        title: const Text(
          'TAWAR BALIK (COUNTER-OFFER)',
          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, letterSpacing: 1.2, fontFamily: 'PlayfairDisplay'),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Tawaran sebelumnya: ${CurrencyConverter.format(currentOfferPrice)}', style: const TextStyle(fontSize: 12, color: AppColors.secondary)),
            Text('Harga katalog asli: ${CurrencyConverter.format(origPrice)}', style: const TextStyle(fontSize: 12, color: AppColors.secondary)),
            const SizedBox(height: 14),
            TextField(
              controller: counterController,
              keyboardType: TextInputType.number,
              autofocus: true,
              decoration: const InputDecoration(
                labelText: 'Nominal Tawar Balik',
                prefixText: 'Rp ',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Batal', style: TextStyle(color: AppColors.secondary)),
          ),
          ElevatedButton(
            onPressed: () async {
              final double? counterPrice = double.tryParse(counterController.text.replaceAll(RegExp(r'[^0-9]'), ''));
              if (counterPrice == null || counterPrice <= 0) return;
              Navigator.pop(ctx);
              final convId = widget.conversation['id'] as String;
              try {
                await context.read<ChatProvider>().respondToOffer(
                  messageId: messageId,
                  conversationId: convId,
                  action: 'COUNTER',
                  counterPriceIdr: counterPrice,
                );
                _scrollToBottom();
              } catch (e) {
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Gagal mengirim tawar balik: $e')),
                  );
                }
              }
            },
            child: const Text('Kirim Counter-Offer'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final chatProvider = context.watch<ChatProvider>();
    final catalog = context.watch<CatalogProvider>();
    final currentUserId = auth.currentUser?['id'] as String?;

    final conv = chatProvider.activeConversation ?? widget.conversation;
    final product = asStringMapOrNull(conv['product']);
    final otherUser = (conv['buyerId'] == currentUserId)
        ? asStringMapOrNull(conv['seller'])
        : asStringMapOrNull(conv['buyer']);
    final otherUsername = otherUser?['username'] ?? 'User';
    final otherAvatar = otherUser?['avatarUrl'] as String?;

    final messages = chatProvider.currentMessages;
    final codOrder = chatProvider.activeCodOrder;

    return Scaffold(
      backgroundColor: AppColors.neutral,
      appBar: AppBar(
        titleSpacing: 0,
        title: InkWell(
          onTap: () {
            final otherUserId = otherUser?['id']?.toString();
            if (otherUserId != null) {
              Navigator.push(context, MaterialPageRoute(builder: (_) => PublicProfileScreen(userId: otherUserId)));
            }
          },
          child: Row(
            children: [
              CircleAvatar(
                radius: 18,
                backgroundColor: AppColors.surface,
                backgroundImage: otherAvatar != null && otherAvatar.isNotEmpty
                    ? CachedNetworkImageProvider(ApiConstants.resolveImageUrl(otherAvatar))
                    : null,
                child: otherAvatar == null || otherAvatar.isEmpty
                    ? Text(
                        otherUsername.isNotEmpty ? otherUsername[0].toUpperCase() : 'U',
                        style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.primary),
                      )
                    : null,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '@$otherUsername',
                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                      overflow: TextOverflow.ellipsis,
                    ),
                    const Text(
                      'Online • Hearts C2C Chat',
                      style: TextStyle(fontSize: 10, color: AppColors.statusSuccess),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      body: Column(
        children: [
          // 1. Pinned Floating Product Header Card (FR-46)
          if (product != null) _buildProductHeader(context, product, catalog),

          // 2. Messages List
          Expanded(
            child: chatProvider.isLoading && messages.isEmpty
                ? const Center(child: CircularProgressIndicator(strokeWidth: 2))
                : messages.isEmpty && codOrder == null
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(Icons.chat_bubble_outline_rounded, size: 48, color: AppColors.tertiary),
                            const SizedBox(height: 12),
                            Text(
                              'Mulai diskusi dengan @$otherUsername',
                              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.secondary),
                            ),
                            const SizedBox(height: 4),
                            const Text(
                              'Anda dapat menanyakan kondisi barang atau langsung mengajukan tawaran harga.',
                              textAlign: TextAlign.center,
                              style: TextStyle(fontSize: 11, color: AppColors.secondary),
                            ),
                          ],
                        ),
                      )
                    : ListView.builder(
                        controller: _scrollController,
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                        itemCount: messages.length + (codOrder != null ? 1 : 0),
                        itemBuilder: (context, idx) {
                          if (codOrder != null && idx == messages.length) {
                            return _buildCodMeetupCard(
                              codOrder: codOrder,
                              currentUserId: currentUserId,
                              conversation: conv,
                            );
                          }
                          final msg = messages[idx];
                          final isMe = msg['senderId'] == currentUserId;
                          final msgType = msg['messageType'] ?? 'TEXT';

                          if (msgType == 'SYSTEM') {
                            return _buildSystemMessage(msg);
                          } else if (msgType == 'OFFER') {
                            return _buildOfferMessageCard(
                              context: context,
                              message: msg,
                              isMe: isMe,
                              product: product,
                              currentUserId: currentUserId,
                              catalog: catalog,
                            );
                          } else {
                            return _buildTextMessage(msg, isMe);
                          }
                        },
                      ),
          ),

          // 3. Bottom Chat & Negotiation Action Bar (FR-47)
          _buildBottomBar(context, product),
        ],
      ),
    );
  }

  Widget _buildProductHeader(BuildContext context, Map<String, dynamic> product, CatalogProvider catalog) {
    final double priceIdr = (product['priceIdr'] as num?)?.toDouble() ?? 0.0;
    final currency = catalog.selectedCurrency;
    final fxRates = catalog.fxRates;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(bottom: BorderSide(color: AppColors.border, width: 1)),
      ),
      child: InkWell(
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => ProductDetailScreen(product: product),
            ),
          );
        },
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.sm),
              child: CachedNetworkImage(
                imageUrl: ApiConstants.resolveImageUrl(product['imageUrl']),
                width: 48,
                height: 48,
                fit: BoxFit.cover,
                errorWidget: (_, _, _) => const Icon(Icons.broken_image, size: 24),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    product['title'] ?? '',
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${product['category']} • Size ${product['size']} • ${product['conditionRating']}',
                    style: const TextStyle(fontSize: 10, color: AppColors.secondary),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    CurrencyConverter.format(priceIdr, currency: currency, fxRates: fxRates),
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, fontFamily: 'monospace', color: AppColors.primary),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right, size: 18, color: AppColors.secondary),
          ],
        ),
      ),
    );
  }

  Widget _buildTextMessage(Map<String, dynamic> msg, bool isMe) {
    final timeStr = msg['createdAt'] != null
        ? msg['createdAt'].toString().substring(11, 16)
        : '';
    final bool isRead = msg['isRead'] == true;

    return Align(
      alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.76),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: isMe ? AppColors.primary : AppColors.surface,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(AppRadius.md),
            topRight: const Radius.circular(AppRadius.md),
            bottomLeft: Radius.circular(isMe ? AppRadius.md : 2),
            bottomRight: Radius.circular(isMe ? 2 : AppRadius.md),
          ),
          border: isMe ? null : Border.all(color: AppColors.border),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.03),
              blurRadius: 4,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: isMe ? CrossAxisAlignment.end : CrossAxisAlignment.start,
          children: [
            Text(
              msg['content'] ?? '',
              style: TextStyle(
                fontSize: 13,
                color: isMe ? AppColors.neutral : AppColors.primary,
                height: 1.3,
              ),
            ),
            const SizedBox(height: 4),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  timeStr,
                  style: TextStyle(
                    fontSize: 9,
                    color: isMe ? AppColors.neutral.withValues(alpha: 0.6) : AppColors.secondary,
                  ),
                ),
                if (isMe) ...[
                  const SizedBox(width: 4),
                  Icon(
                    isRead ? Icons.done_all_rounded : Icons.done_rounded,
                    size: 13,
                    color: isRead ? const Color(0xFF60A5FA) : AppColors.neutral.withValues(alpha: 0.6),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSystemMessage(Map<String, dynamic> msg) {
    return Center(
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 8),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadius.pill),
          border: Border.all(color: AppColors.border),
        ),
        child: Text(
          msg['content'] ?? '',
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 11, fontStyle: FontStyle.italic, color: AppColors.secondary),
        ),
      ),
    );
  }

  Future<void> _openCodProposal(
    String orderId,
    DateTime? deadlineAt,
    Map<String, dynamic> conversation,
  ) async {
    final chatProvider = context.read<ChatProvider>();
    final result = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => CodProposalSheet(
        orderId: orderId,
        deadlineAt: deadlineAt,
      ),
    );
    if (result != true || !mounted) return;

    final conversationId = conversation['id']?.toString();
    if (conversationId != null) {
      await chatProvider.loadMessages(conversationId);
    }
    if (!mounted) return;
    _scrollToBottom();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Usulan Safe COD dikirim ke chat.')),
    );
  }

  Future<void> _acceptCodMeetup(
    String orderId,
    Map<String, dynamic> conversation,
  ) async {
    final walletOrder = context.read<WalletOrderProvider>();
    final chatProvider = context.read<ChatProvider>();
    setState(() => _isAcceptingCod = true);
    try {
      await walletOrder.acceptCodMeetup(orderId);
      final conversationId = conversation['id']?.toString();
      if (conversationId != null) {
        await chatProvider.loadMessages(conversationId);
      }
      if (!mounted) return;
      _scrollToBottom();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Jadwal Safe COD disetujui.')),
      );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(error.toString().replaceFirst('Exception: ', ''))),
        );
      }
    } finally {
      if (mounted) setState(() => _isAcceptingCod = false);
    }
  }

  Widget _buildCodMeetupCard({
    required Map<String, dynamic> codOrder,
    required String? currentUserId,
    required Map<String, dynamic> conversation,
  }) {
    final orderId = codOrder['id']?.toString() ?? '';
    final orderStatus = codOrder['status']?.toString();
    final meetupStatus = codOrder['codMeetupStatus']?.toString();
    final spot = asStringMapOrNull(codOrder['codSpot']);
    final spotName = spot?['name']?.toString() ?? 'Safe COD Spot';
    final spotAddress = spot?['address']?.toString();
    final meetupAt = DateTime.tryParse(codOrder['codMeetupAt']?.toString() ?? '')?.toLocal();
    final deadlineAt = DateTime.tryParse(codOrder['codDeadlineAt']?.toString() ?? '')?.toLocal();
    final proposerId = codOrder['codProposerId']?.toString();
    final isSeller = conversation['sellerId']?.toString() == currentUserId;
    final isPaid = orderStatus == 'COD_PAID' || orderStatus == 'COD_PROOF_UPLOADED';
    final isAccepted = meetupStatus == 'ACCEPTED';
    final isProposed = meetupStatus == 'PROPOSED';
    final canPropose = isSeller && !isAccepted && !isProposed && !isPaid;
    final canAccept = isProposed && currentUserId != null && proposerId != currentUserId;
    final dateFormat = DateFormat('dd MMM yyyy, HH:mm');

    final accent = isAccepted
        ? AppColors.statusSuccess
        : isProposed
            ? AppColors.statusWarning
            : AppColors.secondary;
    final badgeLabel = isAccepted
        ? 'DISETUJUI'
        : isProposed
            ? 'MENUNGGU KONFIRMASI'
            : 'BELUM DIATUR';

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 4, vertical: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.neutral,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: accent.withValues(alpha: 0.45), width: 1.2),
      ),
      child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.handshake_outlined, size: 16, color: accent),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'SAFE COD · TITIK TEMU',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.6,
                      color: accent,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                  ),
                  child: Text(
                    badgeLabel,
                    style: TextStyle(fontSize: 8, fontWeight: FontWeight.w700, color: accent),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              spotName,
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.primary),
            ),
            if (spotAddress != null && spotAddress.isNotEmpty) ...[
              const SizedBox(height: 2),
              Text(
                spotAddress,
                style: const TextStyle(fontSize: 11, color: AppColors.secondary, height: 1.3),
              ),
            ],
            const SizedBox(height: 8),
            Row(
              children: [
                const Icon(Icons.event_outlined, size: 14, color: AppColors.secondary),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    meetupAt != null ? dateFormat.format(meetupAt) : 'Waktu belum diusulkan',
                    style: const TextStyle(fontSize: 11, color: AppColors.secondary),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (isAccepted)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.statusSuccess.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                ),
                child: Text(
                  isPaid
                      ? (isSeller
                          ? 'Pembayaran COD sudah diterima. Serahkan barang, lalu tunggu konfirmasi buyer.'
                          : 'Pembayaran COD sudah diterima. Unggah bukti COD lewat halaman Pesanan & Transaksi.')
                      : 'Titik dan waktu disetujui. Pindai QR pembayaran di halaman Pesanan & Transaksi saat bertemu.',
                  style: const TextStyle(fontSize: 11, color: AppColors.statusSuccess, height: 1.35),
                ),
              )
            else if (isProposed)
              canAccept
                  ? SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          minimumSize: const Size.fromHeight(42),
                        ),
                        onPressed: _isAcceptingCod
                            ? null
                            : () => _acceptCodMeetup(orderId, conversation),
                        child: _isAcceptingCod
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: AppColors.neutral,
                                ),
                              )
                            : const Text('Setujui usulan titik & waktu'),
                      ),
                    )
                  : Text(
                      'Menunggu konfirmasi ${isSeller ? 'pembeli' : 'penjual'}.',
                      style: const TextStyle(fontSize: 11, color: AppColors.secondary),
                    )
            else if (canPropose)
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    minimumSize: const Size.fromHeight(42),
                  ),
                  onPressed: () => _openCodProposal(orderId, deadlineAt, conversation),
                  icon: const Icon(Icons.add_location_alt_outlined, size: 18),
                  label: const Text('Usulkan titik & waktu'),
                ),
              )
            else
              const Text(
                'Menunggu penjual mengusulkan titik & waktu temu.',
                style: TextStyle(fontSize: 11, color: AppColors.secondary),
              ),
          ],
        ),
    );
  }

  Widget _buildOfferMessageCard({
    required BuildContext context,
    required Map<String, dynamic> message,
    required bool isMe,
    required Map<String, dynamic>? product,
    required String? currentUserId,
    required CatalogProvider catalog,
  }) {
    final double offerPrice = (message['offerPriceIdr'] as num?)?.toDouble() ?? 0.0;
    final double origPrice = (product?['priceIdr'] as num?)?.toDouble() ?? 0.0;
    final String status = message['offerStatus'] ?? 'PENDING';
    final String messageId = message['id'] as String;
    final convId = widget.conversation['id'] as String;

    Color badgeColor;
    String statusLabel;
    if (status == 'ACCEPTED') {
      badgeColor = AppColors.statusSuccess;
      statusLabel = 'DISETUJUI';
    } else if (status == 'DECLINED') {
      badgeColor = AppColors.statusError;
      statusLabel = 'DITOLAK';
    } else if (status == 'COUNTERED') {
      badgeColor = AppColors.secondary;
      statusLabel = 'DITAWAR BALIK';
    } else {
      badgeColor = const Color(0xFFD97706); // Amber
      statusLabel = 'MENUNGGU RESPONS';
    }

    final bool isSender = message['senderId'] == currentUserId;
    final bool isBuyer = widget.conversation['buyerId'] == currentUserId;

    return Center(
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 10),
        width: MediaQuery.of(context).size.width * 0.88,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: Border.all(color: badgeColor, width: 1.5),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 6,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Row(
                    children: [
                      Icon(Icons.local_offer_rounded, size: 16, color: badgeColor),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          message['content']?.toString().startsWith('Tawar Balik') == true
                              ? 'TAWAR BALIK RESMI'
                              : 'TAWARAN HARGA RESMI',
                          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 0.8),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: badgeColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                  ),
                  child: Text(
                    statusLabel,
                    style: TextStyle(fontSize: 9, fontWeight: FontWeight.w700, color: badgeColor),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              CurrencyConverter.format(offerPrice),
              style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w700,
                fontFamily: 'monospace',
                color: AppColors.primary,
              ),
            ),
            if (origPrice > 0) ...[
              const SizedBox(height: 2),
              Text(
                'Harga Asli: ${CurrencyConverter.format(origPrice)} (${((offerPrice - origPrice) / origPrice * 100).round()}%)',
                style: const TextStyle(fontSize: 11, color: AppColors.secondary),
              ),
            ],
            const Divider(height: 18, color: AppColors.border),

            // Interactive Actions (FR-47, FR-57)
            if (status == 'PENDING') ...[
              if (!isSender) ...[
                // Recipient action buttons: Terima, Tolak, Tawar Balik
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.statusSuccess,
                          foregroundColor: AppColors.neutral,
                          padding: const EdgeInsets.symmetric(vertical: 10),
                        ),
                        onPressed: () async {
                          await context.read<ChatProvider>().respondToOffer(
                            messageId: messageId,
                            conversationId: convId,
                            action: 'ACCEPT',
                          );
                        },
                        child: const Text('Terima', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.statusError,
                          side: const BorderSide(color: AppColors.statusError),
                          padding: const EdgeInsets.symmetric(vertical: 10),
                        ),
                        onPressed: () async {
                          await context.read<ChatProvider>().respondToOffer(
                            messageId: messageId,
                            conversationId: convId,
                            action: 'DECLINE',
                          );
                        },
                        child: const Text('Tolak', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                        ),
                        onPressed: () {
                          _openCounterOfferDialog(
                            messageId: messageId,
                            currentOfferPrice: offerPrice,
                            origPrice: origPrice,
                          );
                        },
                        child: const Text('Tawar Balik', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
                      ),
                    ),
                  ],
                ),
              ] else ...[
                const Row(
                  children: [
                    SizedBox(width: 12, height: 12, child: CircularProgressIndicator(strokeWidth: 1.5, color: AppColors.secondary)),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text('Menunggu persetujuan dari pihak lawan...', style: TextStyle(fontSize: 11, color: AppColors.secondary)),
                    ),
                  ],
                ),
              ],
            ] else if (status == 'ACCEPTED') ...[
              if (isBuyer) ...[
                // Buyer direct lock-price checkout CTA button (Task requirement 5)
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: AppColors.neutral,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                    onPressed: () {
                      if (product != null) {
                        showModalBottomSheet(
                          context: context,
                          isScrollControlled: true,
                          backgroundColor: Colors.transparent,
                          builder: (_) => CheckoutSheet(
                            product: product,
                            agreedPriceIdr: offerPrice,
                            offerId: messageId,
                          ),
                        );
                      }
                    },
                    icon: const Icon(Icons.shopping_bag_outlined, size: 16),
                    label: Flexible(
                      child: Text(
                        'BELI SEKARANG (HARGA NEGO: ${CurrencyConverter.format(offerPrice)})',
                        style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 0.5),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                ),
              ] else ...[
                const Row(
                  children: [
                    Icon(Icons.check_circle_outline, size: 16, color: AppColors.statusSuccess),
                    SizedBox(width: 6),
                    Expanded(
                      child: Text('Tawaran disepakati. Menunggu pembeli checkout.', style: TextStyle(fontSize: 11, color: AppColors.statusSuccess)),
                    ),
                  ],
                ),
              ],
            ] else if (status == 'DECLINED') ...[
              const Text('Tawaran ini telah ditolak.', style: TextStyle(fontSize: 11, color: AppColors.statusError)),
            ] else if (status == 'COUNTERED') ...[
              const Text('Telah ditawar balik dengan nominal baru.', style: TextStyle(fontSize: 11, color: AppColors.secondary)),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildBottomBar(BuildContext context, Map<String, dynamic>? product) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(top: BorderSide(color: AppColors.border, width: 1)),
      ),
      child: SafeArea(
        child: Row(
          children: [
            // "Tawar" button (FR-47)
            OutlinedButton.icon(
              key: const Key('btn_chat_make_offer'),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(40, 44),
                padding: const EdgeInsets.symmetric(horizontal: 10),
                side: const BorderSide(color: AppColors.primary, width: 1.2),
              ),
              onPressed: () => _openMakeOfferSheet(product),
              icon: const Icon(Icons.local_offer_outlined, size: 16, color: AppColors.primary),
              label: const Text('Tawar', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.primary)),
            ),
            const SizedBox(width: 8),

            // Message text field
            Expanded(
              child: TextField(
                key: const Key('input_chat_message'),
                controller: _messageController,
                textInputAction: TextInputAction.send,
                onSubmitted: (_) => _handleSendMessage(),
                decoration: InputDecoration(
                  hintText: 'Tulis pesan...',
                  hintStyle: const TextStyle(fontSize: 13, color: AppColors.secondary),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  filled: true,
                  fillColor: AppColors.neutral,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),

            // Send icon button
            IconButton(
              key: const Key('btn_chat_send'),
              icon: _isSending
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.send_rounded, color: AppColors.primary, size: 22),
              onPressed: _isSending ? null : _handleSendMessage,
            ),
          ],
        ),
      ),
    );
  }
}
