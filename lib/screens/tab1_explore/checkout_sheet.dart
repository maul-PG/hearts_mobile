import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/api_constants.dart';
import '../../core/services/biometric_service.dart';
import '../../core/services/hive_service.dart';
import '../../core/services/notification_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/currency_converter.dart';
import '../../providers/auth_provider.dart';
import '../../providers/cart_wishlist_provider.dart';
import '../../providers/catalog_provider.dart';
import '../../providers/wallet_order_provider.dart';

class CheckoutSheet extends StatefulWidget {
  final Map<String, dynamic> product;

  const CheckoutSheet({super.key, required this.product});

  @override
  State<CheckoutSheet> createState() => _CheckoutSheetState();
}

class _CheckoutSheetState extends State<CheckoutSheet> {
  final _voucherController = TextEditingController();
  double _discountIdr = 0.0;
  bool _isCheckingOut = false;
  String? _errorMessage;

  @override
  void dispose() {
    _voucherController.dispose();
    super.dispose();
  }

  void _applyVoucherPreview() {
    final code = _voucherController.text.trim();
    if (code.isEmpty) {
      setState(() {
        _discountIdr = 0.0;
        _errorMessage = null;
      });
      return;
    }

    final double priceIdr = (widget.product['priceIdr'] as num?)?.toDouble() ?? 0.0;
    // Estimate discount up to 25% cap based on standard voucher denomination
    double amount = 15000.0;
    if (code.toUpperCase().contains('25K')) amount = 25000.0;
    if (code.toUpperCase().contains('50K')) amount = 50000.0;

    setState(() {
      _discountIdr = amount > priceIdr * 0.25 ? priceIdr * 0.25 : amount;
      _errorMessage = null;
    });
  }

  Future<void> _handlePayment() async {
    final auth = context.read<AuthProvider>();
    final walletOrder = context.read<WalletOrderProvider>();
    final cartProvider = context.read<CartWishlistProvider>();
    final catalog = context.read<CatalogProvider>();

    final double priceIdr = (widget.product['priceIdr'] as num?)?.toDouble() ?? 0.0;
    final double netPaidIdr = priceIdr - _discountIdr;
    final double currentBalance = (auth.currentUser?['walletBalance'] as num?)?.toDouble() ?? 0.0;

    if (currentBalance < netPaidIdr) {
      setState(() {
        _errorMessage = 'Saldo Hearts Pay tidak mencukupi (Kurang ${CurrencyConverter.format(netPaidIdr - currentBalance)}). Silakan top-up terlebih dahulu di tab Profil.';
      });
      return;
    }

    // Biometric Verification if enabled (FR-04)
    if (auth.biometricEnabled) {
      final bioSuccess = await BiometricService.authenticate(
        reason: 'Otorisasi pembayaran escrow Hearts Pay sebesar ${CurrencyConverter.format(netPaidIdr)}',
      );
      if (!bioSuccess) {
        setState(() {
          _errorMessage = 'Verifikasi biometrik dibatalkan atau gagal. Transaksi belum diproses.';
        });
        return;
      }
    }

    setState(() {
      _isCheckingOut = true;
      _errorMessage = null;
    });

    try {
      final productId = widget.product['id'] as String;
      final voucherCode = _voucherController.text.trim();

      await walletOrder.checkoutOrder(
        productId: productId,
        voucherCode: voucherCode.isNotEmpty ? voucherCode : null,
        currencyUsed: catalog.selectedCurrency,
      );

      // Remove from offline cart if present
      await cartProvider.removeFromCart(productId);

      // Refresh fresh balance in AuthProvider
      await auth.initAuth();

      // Refresh catalog status
      await catalog.loadCatalog();

      // Instant Notification (FR-36)
      await NotificationService.showInstantNotification(
        title: '🛡️ Pembayaran Escrow Berhasil!',
        body: 'Dana sebesar ${CurrencyConverter.format(netPaidIdr)} berhasil ditahan di Hearts Pay Escrow untuk pesanan "${widget.product['title']}".',
      );

      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppColors.statusSuccess,
            content: Text(
              'Pembayaran Berhasil! Pesanan "${widget.product['title']}" masuk ke Escrow.',
              style: const TextStyle(color: AppColors.neutral),
            ),
          ),
        );
      }
    } catch (e) {
      setState(() {
        _errorMessage = e.toString();
      });
    } finally {
      if (mounted) {
        setState(() {
          _isCheckingOut = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final catalog = context.watch<CatalogProvider>();
    final currency = catalog.selectedCurrency;
    final fxRates = catalog.fxRates;

    final double priceIdr = (widget.product['priceIdr'] as num?)?.toDouble() ?? 0.0;
    final double netPaidIdr = priceIdr - _discountIdr;
    final double balance = (auth.currentUser?['walletBalance'] as num?)?.toDouble() ?? 0.0;

    return Container(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      decoration: const BoxDecoration(
        color: AppColors.neutral,
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.lg)),
      ),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'CHECKOUT HEARTS PAY ESCROW',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.5,
                    fontFamily: 'serif',
                    color: AppColors.primary,
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close_rounded, size: 20),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
            const SizedBox(height: 8),

            // Product Brief Card
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(AppRadius.md),
                border: Border.all(color: AppColors.border),
              ),
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                    child: CachedNetworkImage(
                      imageUrl: ApiConstants.resolveImageUrl(widget.product['imageUrl']),
                      width: 56,
                      height: 56,
                      fit: BoxFit.cover,
                      errorWidget: (_, _, _) => const Icon(Icons.broken_image),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.product['title'] ?? '',
                          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${widget.product['category']} • Size ${widget.product['size']}',
                          style: const TextStyle(fontSize: 11, color: AppColors.secondary),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          CurrencyConverter.format(priceIdr, currency: currency, fxRates: fxRates),
                          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, fontFamily: 'monospace'),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Voucher Input Field
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _voucherController,
                    textCapitalization: TextCapitalization.characters,
                    decoration: const InputDecoration(
                      labelText: 'Kode Voucher Mini-Game',
                      hintText: 'Contoh: THRIFT-15K-XXXX',
                      prefixIcon: Icon(Icons.confirmation_number_outlined, size: 18),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(80, 48),
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                  ),
                  onPressed: _applyVoucherPreview,
                  child: const Text('Terapkan', style: TextStyle(fontSize: 12)),
                ),
              ],
            ),
            () {
              final activeVouchers = HiveService.getClaimedVouchers()
                  .where((v) => v['isClaimed'] != true)
                  .toList();
              if (activeVouchers.isEmpty) return const SizedBox.shrink();

              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 8),
                  const Text('Pilih voucher hasil mini-game Anda:', style: TextStyle(fontSize: 11, color: AppColors.secondary)),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: activeVouchers.map((v) {
                      final String code = v['voucherCode'] ?? '';
                      final double disc = (v['discountAmount'] as num?)?.toDouble() ?? 15000.0;
                      return ActionChip(
                        backgroundColor: AppColors.surface,
                        side: const BorderSide(color: AppColors.statusSuccess),
                        avatar: const Icon(Icons.confirmation_number_outlined, size: 14, color: AppColors.statusSuccess),
                        label: Text('$code (-${CurrencyConverter.format(disc)})', style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600)),
                        onPressed: () {
                          _voucherController.text = code;
                          _applyVoucherPreview();
                        },
                      );
                    }).toList(),
                  ),
                ],
              );
            }(),
            const SizedBox(height: 16),

            // Payment Summary Box
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(AppRadius.md),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Harga Produk', style: TextStyle(fontSize: 12, color: AppColors.secondary)),
                      Text(CurrencyConverter.format(priceIdr, currency: currency, fxRates: fxRates), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500)),
                    ],
                  ),
                  if (_discountIdr > 0) ...[
                    const SizedBox(height: 6),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('Diskon Voucher Mini-Game (Maks. 25%)', style: TextStyle(fontSize: 12, color: AppColors.statusSuccess)),
                        Text('- ${CurrencyConverter.format(_discountIdr, currency: currency, fxRates: fxRates)}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.statusSuccess)),
                      ],
                    ),
                  ],
                  const Divider(height: 14, color: AppColors.border),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Total Pembayaran Escrow:', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                      Text(
                        CurrencyConverter.format(netPaidIdr, currency: currency, fxRates: fxRates),
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, fontFamily: 'monospace', color: AppColors.primary),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Saldo Hearts Pay Anda:', style: TextStyle(fontSize: 11, color: AppColors.secondary)),
                      Text(
                        CurrencyConverter.format(balance, currency: currency, fxRates: fxRates),
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: balance >= netPaidIdr ? AppColors.statusSuccess : AppColors.tertiary,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            if (auth.biometricEnabled)
              const Row(
                children: [
                  Icon(Icons.fingerprint, size: 16, color: AppColors.primary),
                  SizedBox(width: 6),
                  Text(
                    'Verifikasi Biometrik aktif untuk konfirmasi pembayaran',
                    style: TextStyle(fontSize: 11, color: AppColors.secondary),
                  ),
                ],
              ),
            const SizedBox(height: 12),

            if (_errorMessage != null) ...[
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.neutral,
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                  border: Border.all(color: AppColors.tertiary),
                ),
                child: Text(
                  _errorMessage!,
                  style: const TextStyle(fontSize: 12, color: AppColors.tertiary),
                ),
              ),
              const SizedBox(height: 12),
            ],

            ElevatedButton(
              onPressed: _isCheckingOut ? null : _handlePayment,
              child: _isCheckingOut
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.neutral),
                    )
                  : const Text('KONFIRMASI BAYAR VIA ESCROW'),
            ),
          ],
        ),
      ),
    );
  }
}
