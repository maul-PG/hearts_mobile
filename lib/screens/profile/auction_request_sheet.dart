import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../core/constants/api_constants.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/currency_converter.dart';

class AuctionRequestSheet extends StatefulWidget {
  const AuctionRequestSheet({super.key, required this.product});

  final Map<String, dynamic> product;

  static Future<Map<String, dynamic>?> show(
    BuildContext context,
    Map<String, dynamic> product,
  ) {
    return showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => AuctionRequestSheet(product: product),
    );
  }

  @override
  State<AuctionRequestSheet> createState() => _AuctionRequestSheetState();
}

class _AuctionRequestSheetState extends State<AuctionRequestSheet> {
  late final TextEditingController _priceController;
  final TextEditingController _noteController = TextEditingController();
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _priceController = TextEditingController(
      text: ((widget.product['priceIdr'] as num?)?.toDouble() ?? 0)
          .round()
          .toString(),
    );
  }

  @override
  void dispose() {
    _priceController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  void _submit() {
    final price = double.tryParse(
      _priceController.text.replaceAll(RegExp(r'[^0-9]'), ''),
    );
    if (price == null || price <= 0) {
      setState(() => _errorMessage = 'Masukkan harga awal yang valid.');
      return;
    }
    Navigator.pop(context, {
      'proposedStartPrice': price,
      'note': _noteController.text.trim(),
    });
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final title = widget.product['title']?.toString() ?? 'Barang preloved';
    final price = (widget.product['priceIdr'] as num?)?.toDouble() ?? 0;

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.88,
        ),
        decoration: const BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(AppRadius.lg),
          ),
        ),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppColors.border,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Ajukan Barang ke Lelang',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w600,
                    fontFamily: 'PlayfairDisplay',
                  ),
                ),
                const SizedBox(height: 14),
                Container(
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    color: AppColors.neutral,
                    border: Border.all(color: AppColors.border),
                    borderRadius: BorderRadius.circular(AppRadius.md),
                  ),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 96,
                        height: 96,
                        child: CachedNetworkImage(
                          imageUrl: ApiConstants.resolveImageUrl(
                            widget.product['imageUrl']?.toString(),
                          ),
                          fit: BoxFit.cover,
                          errorWidget: (_, _, _) => const Icon(
                            Icons.broken_image_outlined,
                            color: AppColors.secondary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(0, 10, 12, 10),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                title,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 5),
                              Text(
                                '${widget.product['category'] ?? '-'} · ${widget.product['size'] ?? '-'} · ${widget.product['conditionRating'] ?? '-'}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 10,
                                  color: AppColors.secondary,
                                ),
                              ),
                              const SizedBox(height: 5),
                              Text(
                                'Harga katalog ${CurrencyConverter.format(price)}',
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                TextField(
                  controller: _priceController,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Usulan harga awal lelang',
                    prefixText: 'Rp ',
                  ),
                  onChanged: (_) {
                    if (_errorMessage != null) {
                      setState(() => _errorMessage = null);
                    }
                  },
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _noteController,
                  maxLength: 255,
                  maxLines: 3,
                  minLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Catatan untuk admin',
                    hintText: 'Opsional',
                    alignLabelWithHint: true,
                  ),
                ),
                if (_errorMessage != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    _errorMessage!,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.error,
                    ),
                  ),
                ],
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: _submit,
                    icon: const Icon(Icons.gavel_rounded, size: 18),
                    label: const Text('Ajukan ke Lelang'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
