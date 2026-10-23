import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/api_constants.dart';
import '../../core/services/api_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/currency_converter.dart';
import '../../providers/catalog_provider.dart';
import '../catalog/product_detail_screen.dart';

class Subtab3AiStylist extends StatefulWidget {
  const Subtab3AiStylist({super.key});

  @override
  State<Subtab3AiStylist> createState() => _Subtab3AiStylistState();
}

class _Subtab3AiStylistState extends State<Subtab3AiStylist> {
  final _messageController = TextEditingController();
  final _inputFocusNode = FocusNode();
  final ScrollController _scrollController = ScrollController();
  bool _isSending = false;
  final List<Map<String, String>> _history = [];
  final List<String> _recentProductIds = [];
  String? _offlineNotice;
  String _lastMessage = '';

  final List<Map<String, dynamic>> _messages = [
    {
      'isUser': false,
      'text': 'Halo! Aku stylist AI Hearts Collective. Bisa bantu pilih outfit dari koleksi vintage dan archive kami, atau sekadar ngobrol soal gaya. Mau mulai dari mana?',
      'products': <Map<String, dynamic>>[],
    },
  ];

  final List<String> _quickPrompts = [
    'Outerwear archive buat malam',
    'Tampil rapi untuk interview',
    'Tas statement di bawah Rp5 juta',
  ];

  @override
  void initState() {
    super.initState();
    _inputFocusNode.addListener(_handleInputFocus);
  }

  @override
  void dispose() {
    _inputFocusNode.removeListener(_handleInputFocus);
    _inputFocusNode.dispose();
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _handleInputFocus() {
    if (_inputFocusNode.hasFocus) {
      _scrollToBottom(afterKeyboard: true);
    }
  }

  void _animateToBottom() {
    if (!_scrollController.hasClients) return;
    _scrollController.animateTo(
      _scrollController.position.maxScrollExtent,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOut,
    );
  }

  void _scrollToBottom({bool afterKeyboard = false}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _animateToBottom();
    });

    if (afterKeyboard) {
      Future.delayed(const Duration(milliseconds: 300), () {
        if (mounted) _animateToBottom();
      });
    }
  }

  Future<void> _sendMessage(String text) async {
    final clean = text.trim();
    if (clean.isEmpty || _isSending) return;

    _messageController.clear();
    _lastMessage = clean;

    final historyPayload = List<Map<String, String>>.from(_history);
    final excludePayload = List<String>.from(_recentProductIds);

    setState(() {
      _messages.add({
        'isUser': true,
        'text': clean,
        'products': <Map<String, dynamic>>[],
      });
      _isSending = true;
    });
    _scrollToBottom();

    try {
      final response = await ApiService.post(
        ApiConstants.aiStylistChat,
        body: {
          'message': clean,
          'history': historyPayload,
          if (excludePayload.isNotEmpty) 'excludeProductIds': excludePayload,
        },
      ) as Map<String, dynamic>?;

      if (response != null) {
        final replyText = response['reply'] as String? ?? 'Berikut rekomendasi gaya pilihan dari kami:';
        final bool isFallback = response['source'] == 'fallback';
        final recProducts = response['recommendedProducts'] != null
            ? (response['recommendedProducts'] as List)
                .map((e) => Map<String, dynamic>.from(e as Map))
                .toList()
            : <Map<String, dynamic>>[];

        if (!isFallback) {
          _history.add({'role': 'user', 'content': clean});
          _history.add({'role': 'assistant', 'content': replyText});
          if (_history.length > 10) {
            _history.removeRange(0, _history.length - 10);
          }
        }

        for (final product in recProducts) {
          final id = product['id']?.toString();
          if (id != null && id.isNotEmpty && !_recentProductIds.contains(id)) {
            _recentProductIds.add(id);
          }
        }
        if (_recentProductIds.length > 6) {
          _recentProductIds.removeRange(0, _recentProductIds.length - 6);
        }

        if (mounted) {
          setState(() {
            _offlineNotice = isFallback ? replyText : null;
            _messages.add({
              'isUser': false,
              'text': replyText,
              'products': recProducts,
            });
          });
          _scrollToBottom();
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _offlineNotice = 'Layanan stylist sedang tidak dapat terhubung. Silakan coba sebentar lagi.';
          _messages.add({
            'isUser': false,
            'text': 'Maaf, layanan stylist sedang tidak dapat terhubung. Silakan coba sesaat lagi.',
            'products': <Map<String, dynamic>>[],
          });
        });
        _scrollToBottom();
      }
    } finally {
      if (mounted) {
        setState(() {
          _isSending = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // Quick Prompt Chips
        Container(
          height: 38,
          margin: const EdgeInsets.only(top: 10, bottom: 6),
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            scrollDirection: Axis.horizontal,
            itemCount: _quickPrompts.length,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (ctx, i) {
              final prompt = _quickPrompts[i];
              return ActionChip(
                backgroundColor: AppColors.neutral,
                side: const BorderSide(color: AppColors.border),
                label: Text(prompt, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w500)),
                onPressed: () => _sendMessage(prompt),
              );
            },
          ),
        ),

        // Chat Message List
        Expanded(
          child: ListView.builder(
            controller: _scrollController,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            itemCount: _messages.length,
            itemBuilder: (context, index) {
              final msg = _messages[index];
              final bool isUser = msg['isUser'] == true;
              final String text = msg['text'] ?? '';
              final List<Map<String, dynamic>> products =
                  (msg['products'] as List?)?.cast<Map<String, dynamic>>() ?? [];

              return Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: Column(
                  crossAxisAlignment:
                      isUser ? CrossAxisAlignment.end : CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment:
                          isUser ? MainAxisAlignment.end : MainAxisAlignment.start,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (!isUser) ...[
                          CircleAvatar(
                            radius: 14,
                            backgroundColor: AppColors.primary,
                            child: const Icon(Icons.auto_awesome, size: 14, color: AppColors.neutral),
                          ),
                          const SizedBox(width: 8),
                        ],
                        Flexible(
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                            decoration: BoxDecoration(
                              color: isUser ? AppColors.primary : AppColors.neutral,
                              borderRadius: BorderRadius.circular(AppRadius.md),
                              border: Border.all(
                                color: isUser ? AppColors.primary : AppColors.border,
                              ),
                            ),
                            child: Text(
                              text,
                              style: TextStyle(
                                fontSize: 13,
                                height: 1.4,
                                color: isUser ? AppColors.neutral : AppColors.primary,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),

                    // Render recommended product cards below AI bubble (FR-28)
                    if (!isUser && products.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      SizedBox(
                        height: 160,
                        child: ListView.separated(
                          padding: const EdgeInsets.only(left: 36),
                          scrollDirection: Axis.horizontal,
                          itemCount: products.length,
                          separatorBuilder: (_, _) => const SizedBox(width: 10),
                          itemBuilder: (ctx, pIdx) {
                            final p = products[pIdx];
                            final String title = p['title'] ?? 'Preloved';
                            final double price = (p['priceIdr'] as num?)?.toDouble() ?? 0.0;
                            final String img = ApiConstants.resolveImageUrl(p['imageUrl']);
                            final String size = (p['size'] ?? '').toString().trim();
                            final String condition = (p['conditionRating'] ?? '').toString().trim();
                            final String meta = [
                              if (size.isNotEmpty) 'Size $size',
                              if (condition.isNotEmpty) condition,
                            ].join(' · ');

                            return GestureDetector(
                              onTap: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(builder: (_) => ProductDetailScreen(product: p)),
                                );
                              },
                              child: Container(
                                width: 140,
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: AppColors.neutral,
                                  borderRadius: BorderRadius.circular(AppRadius.md),
                                  border: Border.all(color: AppColors.border),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(AppRadius.sm),
                                      child: CachedNetworkImage(
                                        imageUrl: img,
                                        height: 70,
                                        width: double.infinity,
                                        fit: BoxFit.cover,
                                        errorWidget: (_, _, _) => const Icon(Icons.broken_image),
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      title,
                                      style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    if (meta.isNotEmpty) ...[
                                      const SizedBox(height: 2),
                                      Text(
                                        meta,
                                        style: const TextStyle(fontSize: 9.5, color: AppColors.secondary),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ],
                                    const SizedBox(height: 2),
                                    Text(
                                      CurrencyConverter.format(price, currency: context.watch<CatalogProvider>().selectedCurrency),
                                      style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, fontFamily: 'monospace'),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  ],
                ),
              );
            },
          ),
        ),

        // Offline / quota notice with retry
        if (_offlineNotice != null)
          Container(
            padding: const EdgeInsets.only(left: 16, right: 8, top: 8, bottom: 8),
            color: AppColors.neutral,
            child: Row(
              children: [
                const Icon(Icons.cloud_off_outlined, size: 14, color: AppColors.secondary),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'Stylist AI sedang offline',
                    style: TextStyle(fontSize: 11, color: AppColors.secondary),
                  ),
                ),
                TextButton(
                  onPressed: _isSending || _lastMessage.isEmpty ? null : () => _sendMessage(_lastMessage),
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    minimumSize: const Size(0, 28),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: const Text(
                    'Coba lagi',
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          ),

        // Input Row
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          decoration: const BoxDecoration(
            color: AppColors.neutral,
            border: Border(top: BorderSide(color: AppColors.border, width: 1)),
          ),
          child: SafeArea(
            top: false,
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _messageController,
                    focusNode: _inputFocusNode,
                    onTap: () => _scrollToBottom(afterKeyboard: true),
                    onSubmitted: (val) => _sendMessage(val),
                    decoration: const InputDecoration(
                      hintText: 'Tanyakan gaya, acara, atau padu padan...',
                      contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                  style: IconButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: AppColors.neutral,
                  ),
                  onPressed: _isSending ? null : () => _sendMessage(_messageController.text),
                  icon: _isSending
                      ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.neutral))
                      : const Icon(Icons.send_rounded, size: 18),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
