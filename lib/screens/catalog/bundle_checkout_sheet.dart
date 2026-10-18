import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/api_constants.dart';
import '../../core/services/address_service.dart';
import '../../core/services/biometric_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/currency_converter.dart';
import '../../providers/auth_provider.dart';
import '../../providers/cart_wishlist_provider.dart';
import '../../providers/catalog_provider.dart';
import '../../providers/wallet_order_provider.dart';
import 'address_form_sheet.dart';
import 'checkout_sheet.dart';

class BundleCheckoutSheet extends StatefulWidget {
  final List<Map<String, dynamic>> items;
  final String sellerUsername;

  const BundleCheckoutSheet({
    super.key,
    required this.items,
    required this.sellerUsername,
  });

  @override
  State<BundleCheckoutSheet> createState() => _BundleCheckoutSheetState();
}

class _BundleCheckoutSheetState extends State<BundleCheckoutSheet> {
  bool _isCheckingOut = false;
  String? _errorMessage;

  // Address State
  List<Map<String, dynamic>> _userAddresses = [];
  Map<String, dynamic>? _selectedAddress;
  bool _isLoadingAddresses = true;

  // Courier Options (1x Flat/Single Shipping for the whole bundle)
  final List<CourierOption> _courierOptions = const [
    CourierOption(
      id: 'jne',
      name: 'JNE Reguler',
      estimate: '2-3 Hari Kerja',
      cost: 18000.0,
      icon: Icons.local_shipping_outlined,
    ),
    CourierOption(
      id: 'sicepat',
      name: 'SiCepat REG',
      estimate: '1-2 Hari Kerja',
      cost: 22000.0,
      icon: Icons.flash_on_outlined,
    ),
    CourierOption(
      id: 'instant',
      name: 'Instant (GoSend/Grab)',
      estimate: 'Tiba dalam 3 Jam',
      cost: 35000.0,
      icon: Icons.delivery_dining_outlined,
    ),
  ];

  late CourierOption _selectedCourier;

  @override
  void initState() {
    super.initState();
    _selectedCourier = _courierOptions.first;
    _loadAddresses();
  }

  Future<void> _loadAddresses() async {
    setState(() => _isLoadingAddresses = true);
    try {
      final list = await AddressService.getUserAddresses();
      if (mounted) {
        setState(() {
          _userAddresses = list;
          if (list.isNotEmpty) {
            _selectedAddress = list.firstWhere(
              (a) => a['isPrimary'] == true,
              orElse: () => list.first,
            );
          }
          _isLoadingAddresses = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isLoadingAddresses = false);
    }
  }

  Future<void> _addNewAddress() async {
    final newAddr = await AddressFormSheet.show(context);
    if (newAddr != null && mounted) {
      setState(() {
        _userAddresses.insert(0, newAddr);
        _selectedAddress = newAddr;
      });
    }
  }

  void _showAddressSelector() {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.neutral,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.lg)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'PILIH ALAMAT PENGIRIMAN',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.2,
                        fontFamily: 'serif',
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close_rounded, size: 20),
                      onPressed: () => Navigator.pop(ctx),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Expanded(
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: _userAddresses.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (context, idx) {
                      final addr = _userAddresses[idx];
                      final isSelected = addr['id'] == _selectedAddress?['id'];
                      return InkWell(
                        onTap: () {
                          setState(() => _selectedAddress = addr);
                          Navigator.pop(ctx);
                        },
                        child: Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: isSelected ? AppColors.surface : AppColors.neutral,
                            borderRadius: BorderRadius.circular(AppRadius.md),
                            border: Border.all(
                              color: isSelected ? AppColors.primary : AppColors.border,
                              width: isSelected ? 1.5 : 1.0,
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Text(
                                    addr['recipientName'] ?? '',
                                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    addr['phone'] ?? '',
                                    style: const TextStyle(color: AppColors.secondary, fontSize: 12),
                                  ),
                                  if (addr['isPrimary'] == true) ...[
                                    const Spacer(),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: AppColors.primary.withValues(alpha: 0.1),
                                        borderRadius: BorderRadius.circular(AppRadius.sm),
                                      ),
                                      child: const Text('UTAMA', style: TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: AppColors.primary)),
                                    ),
                                  ],
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '${addr['streetAddress']}, ${addr['districtName']}, ${addr['regencyName']}, ${addr['provinceName']} ${addr['postalCode']}',
                                style: const TextStyle(fontSize: 12, color: AppColors.secondary),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: () {
                    Navigator.pop(ctx);
                    _addNewAddress();
                  },
                  icon: const Icon(Icons.add, size: 16),
                  label: const Text('Tambah Alamat Baru'),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _handleBundleCheckout() async {
    if (_selectedAddress == null) {
      setState(() {
        _errorMessage = 'Silakan pilih atau tambahkan alamat pengiriman terlebih dahulu.';
      });
      return;
    }

    final auth = context.read<AuthProvider>();
    final walletOrder = context.read<WalletOrderProvider>();
    final cartProvider = context.read<CartWishlistProvider>();
    final catalog = context.read<CatalogProvider>();

    final double totalOriginal = widget.items.fold(
      0.0,
      (sum, item) => sum + ((item['priceIdr'] as num?)?.toDouble() ?? 0.0),
    );
    final double bundleDiscount = totalOriginal * 0.10;
    final double shippingCost = _selectedCourier.cost;
    final double netPaidIdr = (totalOriginal - bundleDiscount) + shippingCost;
    final double currentBalance = (auth.currentUser?['walletBalance'] as num?)?.toDouble() ?? 0.0;

    if (currentBalance < netPaidIdr) {
      setState(() {
        _errorMessage =
            'Saldo Hearts Pay tidak mencukupi (Kurang ${CurrencyConverter.format(netPaidIdr - currentBalance)}). Silakan top-up terlebih dahulu di tab Profil.';
      });
      return;
    }

    if (auth.biometricEnabled) {
      final bioSuccess = await BiometricService.authenticate(
        reason: 'Otorisasi pembayaran borongan Hearts Pay sebesar ${CurrencyConverter.format(netPaidIdr)}',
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
      final productIds = widget.items.map((i) => i['id'] as String).toList();

      await walletOrder.bundleCheckout(
        productIds: productIds,
        currencyUsed: catalog.selectedCurrency,
        shippingAddressId: _selectedAddress!['id'] as String?,
        courierName: '${_selectedCourier.name} (${_selectedCourier.estimate})',
        shippingCostIdr: shippingCost,
      );

      // Remove checked out items from cart
      for (final id in productIds) {
        await cartProvider.removeFromCart(id);
      }

      await auth.initAuth();

      if (mounted) {
        Navigator.pop(context, true); // Close checkout sheet
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppColors.statusSuccess,
            content: Text(
              'Bundle & Save Berhasil! Hemat ${CurrencyConverter.format(bundleDiscount)} dengan 1x ongkir gabungan.',
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = e.toString().replaceAll('Exception: ', '');
          _isCheckingOut = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final catalog = context.watch<CatalogProvider>();
    final auth = context.watch<AuthProvider>();
    final currency = catalog.selectedCurrency;
    final fxRates = catalog.fxRates;

    final double totalOriginal = widget.items.fold(
      0.0,
      (sum, item) => sum + ((item['priceIdr'] as num?)?.toDouble() ?? 0.0),
    );
    final double bundleDiscount = totalOriginal * 0.10;
    final double shippingCost = _selectedCourier.cost;
    final double netTotal = (totalOriginal - bundleDiscount) + shippingCost;
    final double userBalance = (auth.currentUser?['walletBalance'] as num?)?.toDouble() ?? 0.0;

    return Container(
      height: MediaQuery.of(context).size.height * 0.88,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      decoration: const BoxDecoration(
        color: AppColors.neutral,
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.lg)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header Bar
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Text(
                        'BUNDLE & SAVE',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.5,
                          fontFamily: 'serif',
                          color: AppColors.primary,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: AppColors.tertiary,
                          borderRadius: BorderRadius.circular(AppRadius.sm),
                        ),
                        child: const Text(
                          'DISKON 10% + 1x ONGKIR',
                          style: TextStyle(fontSize: 9, fontWeight: FontWeight.w700, color: AppColors.neutral),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Borongan ${widget.items.length} item dari @${widget.sellerUsername}',
                    style: const TextStyle(fontSize: 12, color: AppColors.secondary),
                  ),
                ],
              ),
              IconButton(
                icon: const Icon(Icons.close_rounded, size: 20),
                onPressed: () => Navigator.pop(context),
              ),
            ],
          ),
          const Divider(height: 20, color: AppColors.border),

          Expanded(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Item Preview List
                  const Text(
                    'DAFTAR BARANG BORONGAN',
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 1, color: AppColors.secondary),
                  ),
                  const SizedBox(height: 8),
                  ListView.separated(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: widget.items.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (context, idx) {
                      final item = widget.items[idx];
                      final title = item['title'] ?? 'Preloved Item';
                      final price = (item['priceIdr'] as num?)?.toDouble() ?? 0.0;
                      final imgUrl = ApiConstants.resolveImageUrl(item['imageUrl']);

                      return Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: BorderRadius.circular(AppRadius.sm),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Row(
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(AppRadius.sm),
                              child: CachedNetworkImage(
                                imageUrl: imgUrl,
                                width: 44,
                                height: 44,
                                fit: BoxFit.cover,
                                errorWidget: (_, _, _) => Container(
                                  width: 44,
                                  height: 44,
                                  color: AppColors.border,
                                  child: const Icon(Icons.broken_image, size: 18),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                                  ),
                                  Text(
                                    CurrencyConverter.format(price, currency: currency, fxRates: fxRates),
                                    style: const TextStyle(fontSize: 11, color: AppColors.secondary, fontFamily: 'monospace'),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 16),

                  // Shipping Address Section
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'ALAMAT PENGIRIMAN',
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 1, color: AppColors.secondary),
                      ),
                      TextButton(
                        onPressed: _showAddressSelector,
                        child: const Text('Ganti Alamat', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.primary)),
                      ),
                    ],
                  ),
                  if (_isLoadingAddresses)
                    const Center(child: Padding(padding: EdgeInsets.all(12), child: CircularProgressIndicator(strokeWidth: 2)))
                  else if (_selectedAddress == null)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(AppRadius.md),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.location_off_outlined, color: AppColors.secondary),
                          const SizedBox(width: 8),
                          const Expanded(
                            child: Text('Belum ada alamat pengiriman.', style: TextStyle(fontSize: 12, color: AppColors.secondary)),
                          ),
                          ElevatedButton(
                            style: ElevatedButton.styleFrom(minimumSize: const Size(80, 32)),
                            onPressed: _addNewAddress,
                            child: const Text('+ Tambah', style: TextStyle(fontSize: 11)),
                          ),
                        ],
                      ),
                    )
                  else
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(AppRadius.md),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(Icons.location_on_outlined, size: 16, color: AppColors.primary),
                              const SizedBox(width: 6),
                              Text(
                                '${_selectedAddress!['recipientName']} • ${_selectedAddress!['phone']}',
                                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${_selectedAddress!['streetAddress']}, ${_selectedAddress!['districtName']}, ${_selectedAddress!['regencyName']}, ${_selectedAddress!['provinceName']} ${_selectedAddress!['postalCode']}',
                            style: const TextStyle(fontSize: 12, color: AppColors.secondary),
                          ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 16),

                  // Courier Selection (Single Shipping Cost for Entire Bundle)
                  const Text(
                    'PILIHAN KURIR (1x ONGKIR TUNGGAL)',
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 1, color: AppColors.secondary),
                  ),
                  const SizedBox(height: 8),
                  Column(
                    children: _courierOptions.map((courier) {
                      final isSelected = courier.id == _selectedCourier.id;
                      return Container(
                        margin: const EdgeInsets.only(bottom: 6),
                        child: InkWell(
                          onTap: () => setState(() => _selectedCourier = courier),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                            decoration: BoxDecoration(
                              color: isSelected ? AppColors.surface : AppColors.neutral,
                              borderRadius: BorderRadius.circular(AppRadius.md),
                              border: Border.all(
                                color: isSelected ? AppColors.primary : AppColors.border,
                                width: isSelected ? 1.5 : 1.0,
                              ),
                            ),
                            child: Row(
                              children: [
                                Icon(courier.icon, size: 20, color: isSelected ? AppColors.primary : AppColors.secondary),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(courier.name, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                                      Text(courier.estimate, style: const TextStyle(fontSize: 10, color: AppColors.secondary)),
                                    ],
                                  ),
                                ),
                                Text(
                                  CurrencyConverter.format(courier.cost, currency: currency, fxRates: fxRates),
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    fontFamily: 'monospace',
                                    color: isSelected ? AppColors.primary : AppColors.secondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 16),

                  // Price Breakdown
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(AppRadius.md),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'RINCIAN PEMBAYARAN ESCROW BORONGAN',
                          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 1, color: AppColors.secondary),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text('Subtotal (${widget.items.length} Barang):', style: const TextStyle(fontSize: 12, color: AppColors.secondary)),
                            Text(CurrencyConverter.format(totalOriginal, currency: currency, fxRates: fxRates), style: const TextStyle(fontSize: 12, fontFamily: 'monospace')),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Row(
                              children: [
                                Text('Diskon Bundle & Save (10%):', style: TextStyle(fontSize: 12, color: AppColors.tertiary, fontWeight: FontWeight.w600)),
                              ],
                            ),
                            Text(
                              '- ${CurrencyConverter.format(bundleDiscount, currency: currency, fxRates: fxRates)}',
                              style: const TextStyle(fontSize: 12, color: AppColors.tertiary, fontWeight: FontWeight.w700, fontFamily: 'monospace'),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text('Ongkos Kirim Tunggal (${_selectedCourier.name}):', style: const TextStyle(fontSize: 12, color: AppColors.secondary)),
                            Text(CurrencyConverter.format(shippingCost, currency: currency, fxRates: fxRates), style: const TextStyle(fontSize: 12, fontFamily: 'monospace')),
                          ],
                        ),
                        const Divider(height: 16, color: AppColors.border),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text('Total Pembayaran Escrow:', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                            Text(
                              CurrencyConverter.format(netTotal, currency: currency, fxRates: fxRates),
                              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, fontFamily: 'monospace', color: AppColors.primary),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text('Saldo Hearts Pay Anda:', style: TextStyle(fontSize: 11, color: AppColors.secondary)),
                            Text(
                              CurrencyConverter.format(userBalance, currency: currency, fxRates: fxRates),
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                fontFamily: 'monospace',
                                color: userBalance >= netTotal ? AppColors.statusSuccess : AppColors.tertiary,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),

                  if (_errorMessage != null) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: AppColors.tertiary.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(AppRadius.sm),
                        border: Border.all(color: AppColors.tertiary.withValues(alpha: 0.3)),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.error_outline, size: 16, color: AppColors.tertiary),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _errorMessage!,
                              style: const TextStyle(fontSize: 11, color: AppColors.tertiary, height: 1.3),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],

                  const SizedBox(height: 20),
                ],
              ),
            ),
          ),

          // Bottom Action Button
          SafeArea(
            child: SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton(
                key: const Key('btn_confirm_bundle_checkout'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: AppColors.neutral,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.md)),
                ),
                onPressed: _isCheckingOut ? null : _handleBundleCheckout,
                child: _isCheckingOut
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(color: AppColors.neutral, strokeWidth: 2),
                      )
                    : Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          if (auth.biometricEnabled) ...[
                            const Icon(Icons.fingerprint, size: 18),
                            const SizedBox(width: 8),
                          ],
                          Text(
                            'BAYAR BORONGAN (${CurrencyConverter.format(netTotal, currency: currency, fxRates: fxRates)})',
                            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, letterSpacing: 0.8),
                          ),
                        ],
                      ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
