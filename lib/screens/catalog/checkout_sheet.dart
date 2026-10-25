import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/api_constants.dart';
import '../../core/services/address_service.dart';
import '../../core/services/biometric_service.dart';
import '../../core/services/hive_service.dart';
import '../../core/services/notification_service.dart';
import '../../core/services/api_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/currency_converter.dart';
import '../../providers/auth_provider.dart';
import '../../providers/cart_wishlist_provider.dart';
import '../../providers/catalog_provider.dart';
import '../../providers/wallet_order_provider.dart';
import '../../widgets/app_ui.dart';
import 'address_form_sheet.dart';

class CourierOption {
  final String id;
  final String name;
  final String estimate;
  final double cost;
  final IconData icon;

  const CourierOption({
    required this.id,
    required this.name,
    required this.estimate,
    required this.cost,
    required this.icon,
  });
}

class CheckoutSheet extends StatefulWidget {
  final Map<String, dynamic> product;
  final double? agreedPriceIdr;
  final String? offerId;
  final String? auctionId;
  final double? heldAmountIdr;

  const CheckoutSheet({
    super.key,
    required this.product,
    this.agreedPriceIdr,
    this.offerId,
    this.auctionId,
    this.heldAmountIdr,
  });

  @override
  State<CheckoutSheet> createState() => _CheckoutSheetState();
}

class _CheckoutSheetState extends State<CheckoutSheet> {
  final _voucherController = TextEditingController();
  double _discountIdr = 0.0;
  bool _isCheckingOut = false;
  String? _errorMessage;

  // Voucher state (server-sourced, FR-33)
  List<Map<String, dynamic>> _vouchers = [];
  Map<String, dynamic>? _selectedVoucher;
  bool _isLoadingVouchers = true;
  String? _voucherError;

  // Address State (FR-48)
  List<Map<String, dynamic>> _userAddresses = [];
  Map<String, dynamic>? _selectedAddress;
  bool _isLoadingAddresses = true;
  bool _isCod = false;
  List<Map<String, dynamic>> _codSpots = [];
  Map<String, dynamic>? _selectedCodSpot;

  // Courier Options (FR-49)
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
    CourierOption(
      id: 'cod_spot',
      name: 'Safe COD Spot (LBS)',
      estimate: 'Ambil di Spot Terverifikasi',
      cost: 0.0,
      icon: Icons.handshake_outlined,
    ),
  ];

  late CourierOption _selectedCourier;

  @override
  void initState() {
    super.initState();
    _selectedCourier = _courierOptions.first;
    _loadAddresses();
    _loadCodSpots();
    _loadVouchers();
  }

  Future<void> _loadVouchers() async {
    try {
      final data = await ApiService.get(ApiConstants.gameVouchers) as Map<String, dynamic>?;
      final vouchers = data?['vouchers'];
      if (vouchers is! List) return;
      if (!mounted) return;
      setState(() {
        _vouchers = vouchers
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
        _isLoadingVouchers = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isLoadingVouchers = false;
        _voucherError = 'Daftar voucher tidak dapat dimuat. Periksa koneksi Anda.';
      });
    }
  }

  String _voucherTierLabel(Map<String, dynamic> voucher) {
    final tier = voucher['rarityTier']?.toString().toUpperCase();
    if (tier == 'GRAIL') return 'GRAIL';
    if (tier == 'RARE') return 'RARE';
    if (tier == 'STYLE') return 'STYLE';
    return 'COMMON';
  }

  void _selectVoucher(Map<String, dynamic> voucher) {
    final code = voucher['voucherCode']?.toString() ?? '';
    _voucherController.text = code;
    _applyVoucherPreview();
  }

  Future<void> _loadCodSpots() async {
    try {
      final data = await ApiService.get(ApiConstants.safeCodSpots) as Map<String, dynamic>?;
      final spots = data?['spots'];
      if (!mounted || spots is! List) return;
      setState(() => _codSpots = spots.map((e) => Map<String, dynamic>.from(e as Map)).toList());
    } catch (_) {}
  }

  @override
  void dispose() {
    _voucherController.dispose();
    super.dispose();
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
                      'Pilih Alamat Pengiriman',
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.w400, fontFamily: 'PlayfairDisplay'),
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

  void _applyVoucherPreview() {
    if (_isLoadingVouchers) {
      setState(() => _voucherError = 'Memuat daftar voucher, coba lagi sebentar.');
      return;
    }
    final code = _voucherController.text.trim();
    if (code.isEmpty) {
      setState(() {
        _discountIdr = 0.0;
        _selectedVoucher = null;
        _voucherError = null;
      });
      return;
    }

    final match = _vouchers.where(
      (v) => (v['voucherCode']?.toString() ?? '').toUpperCase() == code.toUpperCase(),
    );
    if (match.isEmpty) {
      setState(() {
        _discountIdr = 0.0;
        _selectedVoucher = null;
        _voucherError = 'Kode voucher tidak ditemukan atau sudah dipakai.';
      });
      return;
    }

    final voucher = match.first;
    final double originalPrice = (widget.product['priceIdr'] as num?)?.toDouble() ?? 0.0;
    final double basePrice = widget.agreedPriceIdr != null && widget.agreedPriceIdr! > 0
        ? widget.agreedPriceIdr!
        : originalPrice;
    final double amount = (voucher['discountAmount'] as num?)?.toDouble() ?? 0.0;

    setState(() {
      _selectedVoucher = voucher;
      _voucherController.text = voucher['voucherCode']?.toString() ?? code;
      _discountIdr = amount > basePrice * 0.25 ? basePrice * 0.25 : amount;
      _voucherError = null;
    });
  }

  Future<void> _handlePayment() async {
    if (_isCod && _selectedCodSpot == null) {
      setState(() => _errorMessage = 'Pilih Safe COD Spot untuk melanjutkan.');
      return;
    }
    if (!_isCod && _selectedAddress == null) {
      setState(() {
        _errorMessage = 'Silakan pilih atau tambahkan alamat pengiriman terlebih dahulu.';
      });
      return;
    }

    final auth = context.read<AuthProvider>();
    final walletOrder = context.read<WalletOrderProvider>();
    final cartProvider = context.read<CartWishlistProvider>();
    final catalog = context.read<CatalogProvider>();

    final double originalPrice = (widget.product['priceIdr'] as num?)?.toDouble() ?? 0.0;
    final double effectivePrice = widget.agreedPriceIdr != null && widget.agreedPriceIdr! > 0
        ? widget.agreedPriceIdr!
        : originalPrice;
    final double shippingCost = _isCod ? 0.0 : _selectedCourier.cost;
    const double codServiceFee = 5000.0;
    final double netPaidIdr = effectivePrice - _discountIdr + shippingCost + (_isCod ? codServiceFee : 0);
    final double currentBalance = (auth.currentUser?['walletBalance'] as num?)?.toDouble() ?? 0.0;
    final double availableBalance =
        currentBalance + (widget.heldAmountIdr ?? 0.0);

    if (availableBalance < netPaidIdr) {
      setState(() {
        _errorMessage = 'Saldo Hearts Pay tidak mencukupi (Kurang ${CurrencyConverter.format(netPaidIdr - availableBalance)}). Silakan top-up terlebih dahulu di tab Profil.';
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

      if (widget.auctionId != null) {
        if (_isCod) throw StateError('COD tidak tersedia untuk lelang.');
        await walletOrder.checkoutAuction(
          auctionId: widget.auctionId!,
          currencyUsed: catalog.selectedCurrency,
          shippingAddressId: _isCod ? null : _selectedAddress!['id'] as String?,
          courierName: '${_selectedCourier.name} (${_selectedCourier.estimate})',
          shippingCostIdr: shippingCost,
        );
      } else {
        await walletOrder.checkoutOrder(
          productId: productId,
          voucherCode: voucherCode.isNotEmpty ? voucherCode : null,
          currencyUsed: catalog.selectedCurrency,
          shippingAddressId: _isCod ? null : _selectedAddress!['id'] as String?,
          courierName: _isCod ? null : '${_selectedCourier.name} (${_selectedCourier.estimate})',
          shippingCostIdr: shippingCost,
          offerId: widget.offerId,
          fulfillmentMethod: _isCod ? 'COD' : 'DELIVERY',
          codSpotId: _selectedCodSpot?['id']?.toString(),
        );

        // Remove from offline cart if present
        await cartProvider.removeFromCart(productId);
      }

      // Refresh fresh balance in AuthProvider
      await auth.refreshProfile();

      // Refresh catalog status
      await catalog.loadCatalog();

      final appliedVoucher = _selectedVoucher;
      if (appliedVoucher != null) {
        await HiveService.markVoucherUsed(
          auth.currentUserId ?? '',
          appliedVoucher['voucherCode']?.toString() ?? '',
        );
      }

      // Instant Notification (FR-36)
      await NotificationService.showInstantNotification(
        title: '🛡️ Pembayaran Escrow Berhasil!',
        body: 'Dana sebesar ${CurrencyConverter.format(netPaidIdr)} ditahan di Hearts Pay Escrow untuk "${widget.product['title']}". Penjual akan segera mengirimkan resi.',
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

    final double originalPriceIdr = (widget.product['priceIdr'] as num?)?.toDouble() ?? 0.0;
    final bool hasAgreedOffer = widget.agreedPriceIdr != null && widget.agreedPriceIdr! > 0;
    final double negotiatedPriceIdr = hasAgreedOffer ? widget.agreedPriceIdr! : originalPriceIdr;
    final double negotiatedDiscountIdr = (hasAgreedOffer && originalPriceIdr > negotiatedPriceIdr)
        ? (originalPriceIdr - negotiatedPriceIdr)
        : 0.0;
    final double shippingCost = _isCod ? 0.0 : _selectedCourier.cost;
    final double netPaidIdr = negotiatedPriceIdr - _discountIdr + shippingCost + (_isCod ? 5000 : 0);
    final double walletBalance = (auth.currentUser?['walletBalance'] as num?)?.toDouble() ?? 0.0;
    final double heldAmount = widget.heldAmountIdr ?? 0.0;
    final double balance = walletBalance + heldAmount;

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.92,
      ),
       padding: EdgeInsets.only(
         left: AppSpacing.md,
         right: AppSpacing.md,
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
                  'Checkout Hearts Pay',
                  style: TextStyle(fontSize: 15, color: AppColors.primary, fontWeight: FontWeight.w400, fontFamily: 'PlayfairDisplay'),
                ),
                IconButton(
                  icon: const Icon(Icons.close_rounded, size: 20),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
          const SizedBox(height: 8),
          if (_isCod) const Text('QR pembayaran dalam aplikasi, bukan QRIS. Pemindaian demo melepas dana dari hold setelah buyer dan seller menyelesaikan COD.', style: TextStyle(fontSize: 10, color: AppColors.secondary)),
          if (_isCod) const SizedBox(height: 8),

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
                        if (hasAgreedOffer) ...[
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: AppColors.statusSuccess.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(AppRadius.sm),
                                ),
                                child: const Text('Harga Nego Terkunci', style: TextStyle(fontSize: 9, fontWeight: FontWeight.w700, color: AppColors.statusSuccess)),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                CurrencyConverter.format(negotiatedPriceIdr, currency: currency, fxRates: fxRates),
                                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, fontFamily: 'monospace', color: AppColors.statusSuccess),
                              ),
                            ],
                          ),
                        ] else ...[
                          const SizedBox(height: 2),
                          Text(
                            CurrencyConverter.format(originalPriceIdr, currency: currency, fxRates: fxRates),
                            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, fontFamily: 'monospace'),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
             const SizedBox(height: AppSpacing.lg),

            SegmentedButton<bool>(
              segments: const [
                ButtonSegment(value: false, label: Text('Kirim ke alamat'), icon: Icon(Icons.local_shipping_outlined)),
                ButtonSegment(value: true, label: Text('COD Safe Spot'), icon: Icon(Icons.handshake_outlined)),
              ],
              selected: {_isCod},
              onSelectionChanged: widget.auctionId != null || widget.product['isTimedDrop'] == true
                  ? null
                  : (selection) => setState(() => _isCod = selection.first),
            ),
            if (_isCod) ...[
              const SizedBox(height: 10),
              const Text('Safe COD Spot', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              ..._codSpots.map((spot) => RadioListTile<String>(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    value: spot['id'].toString(),
                    groupValue: _selectedCodSpot?['id']?.toString(),
                    title: Text(spot['name']?.toString() ?? '', style: const TextStyle(fontSize: 12)),
                    subtitle: Text('${spot['city'] ?? ''} · ${spot['address'] ?? ''}', maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 10)),
                    onChanged: (id) => setState(() => _selectedCodSpot = _codSpots.firstWhere((s) => s['id'].toString() == id)),
                  )),
              const Text('Biaya layanan COD Rp5.000 termasuk dalam total. Batas temu 3 hari sejak checkout.', style: TextStyle(fontSize: 10, color: AppColors.secondary)),
            ],
             const SizedBox(height: AppSpacing.md),

            // 1. SECTION: Alamat Pengiriman (FR-48)
            if (!_isCod) const Text(
              'Alamat Pengiriman',
              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 1.2, color: AppColors.primary),
            ),
            const SizedBox(height: 6),
            if (!_isCod && _isLoadingAddresses)
              const Center(child: Padding(padding: EdgeInsets.all(12), child: CircularProgressIndicator(strokeWidth: 2)))
            else if (!_isCod && _selectedAddress == null)
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  border: Border.all(color: AppColors.border, style: BorderStyle.solid),
                ),
                child: Column(
                  children: [
                    const Row(
                      children: [
                        Icon(Icons.location_off_outlined, size: 20, color: AppColors.tertiary),
                        SizedBox(width: 8),
                        Text('Belum ada alamat pengiriman', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                      ],
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      onPressed: _addNewAddress,
                      icon: const Icon(Icons.add_location_alt_outlined, size: 16),
                      label: const Text('Tambah Alamat (API Wilayah Indonesia)'),
                    ),
                  ],
                ),
              )
            else if (!_isCod)
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  border: Border.all(color: AppColors.border),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.location_on_outlined, size: 20, color: AppColors.primary),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Text(
                                _selectedAddress!['recipientName'] ?? '',
                                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                '(${_selectedAddress!['phone'] ?? ''})',
                                style: const TextStyle(fontSize: 11, color: AppColors.secondary),
                              ),
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${_selectedAddress!['streetAddress']}, ${_selectedAddress!['districtName']}, ${_selectedAddress!['regencyName']}, ${_selectedAddress!['provinceName']} ${_selectedAddress!['postalCode']}',
                            style: const TextStyle(fontSize: 11, color: AppColors.secondary),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    TextButton(
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        visualDensity: VisualDensity.compact,
                      ),
                      onPressed: _userAddresses.length > 1 ? _showAddressSelector : _addNewAddress,
                      child: Text(_userAddresses.length > 1 ? 'Ubah' : 'Ganti', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
                    ),
                  ],
                ),
              ),
             const SizedBox(height: AppSpacing.lg),

            // 2. SECTION: Opsi Kurir Logistik (FR-49)
            if (!_isCod) const Text(
              'Pilih Kurir Pengiriman',
              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 1.2, color: AppColors.primary),
            ),
            const SizedBox(height: 6),
            if (!_isCod) ..._courierOptions.where((courier) => courier.id != 'cod_spot').map((courier) {
              final isSelected = courier.id == _selectedCourier.id;
              return Container(
                margin: const EdgeInsets.only(bottom: 6),
                decoration: BoxDecoration(
                  color: isSelected ? AppColors.surface : AppColors.neutral,
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  border: Border.all(
                    color: isSelected ? AppColors.primary : AppColors.border,
                    width: isSelected ? 1.5 : 1.0,
                  ),
                ),
                child: InkWell(
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  onTap: () => setState(() => _selectedCourier = courier),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    child: Row(
                      children: [
                        Icon(courier.icon, size: 20, color: isSelected ? AppColors.primary : AppColors.secondary),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                courier.name,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 1),
                              Text(
                                courier.estimate,
                                style: const TextStyle(fontSize: 10, color: AppColors.secondary),
                              ),
                            ],
                          ),
                        ),
                        Text(
                          courier.cost == 0 ? 'GRATIS' : CurrencyConverter.format(courier.cost, currency: currency, fxRates: fxRates),
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            fontFamily: 'monospace',
                            color: courier.cost == 0 ? AppColors.statusSuccess : AppColors.primary,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Icon(
                          isSelected ? Icons.radio_button_checked : Icons.radio_button_off,
                          size: 18,
                          color: isSelected ? AppColors.primary : AppColors.border,
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }),
             const SizedBox(height: AppSpacing.md),

            // Voucher Input Field
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _voucherController,
                    textCapitalization: TextCapitalization.characters,
                    onChanged: (_) {
                      if (_selectedVoucher != null || _voucherError != null) {
                        setState(() {
                          _selectedVoucher = null;
                          _discountIdr = 0.0;
                          _voucherError = null;
                        });
                      }
                    },
                    decoration: const InputDecoration(
                      labelText: 'Kode Voucher Mini-Game',
                      hintText: 'Pilih voucher di bawah atau ketik kodenya',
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
            if (_isLoadingVouchers)
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: Text(
                  'Memuat voucher...',
                  style: TextStyle(fontSize: 11, color: AppColors.secondary),
                ),
              )
            else if (_vouchers.isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(
                'Voucher mini-game Anda (${_vouchers.length})',
                style: const TextStyle(fontSize: 11, color: AppColors.secondary),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: _vouchers.map((v) {
                  final String code = v['voucherCode']?.toString() ?? '';
                  final double disc = (v['discountAmount'] as num?)?.toDouble() ?? 0.0;
                  final bool isSelected =
                      _selectedVoucher?['voucherCode'] == code;
                  return InkWell(
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                    onTap: () => _selectVoucher(v),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? AppColors.statusSuccess.withValues(alpha: 0.12)
                            : AppColors.surface,
                        borderRadius: BorderRadius.circular(AppRadius.sm),
                        border: Border.all(
                          color: isSelected ? AppColors.statusSuccess : AppColors.border,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            isSelected
                                ? Icons.check_circle_rounded
                                : Icons.confirmation_number_outlined,
                            size: 14,
                            color: AppColors.statusSuccess,
                          ),
                          const SizedBox(width: 6),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                '${_voucherTierLabel(v)} · ${CurrencyConverter.format(disc)}',
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              Text(
                                code,
                                style: const TextStyle(
                                  fontSize: 9,
                                  color: AppColors.secondary,
                                  fontFamily: 'monospace',
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              ),
            ],
            if (_voucherError != null) ...[
              const SizedBox(height: 6),
              Text(
                _voucherError!,
                style: const TextStyle(fontSize: 11, color: AppColors.statusError),
              ),
            ],
             const SizedBox(height: AppSpacing.lg),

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
                      const Expanded(
                        child: Text('Harga Produk Asli', style: TextStyle(fontSize: 12, color: AppColors.secondary), maxLines: 1, overflow: TextOverflow.ellipsis),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(CurrencyConverter.format(originalPriceIdr, currency: currency, fxRates: fxRates), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500)),
                      ),
                    ],
                  ),
                  if (hasAgreedOffer && negotiatedDiscountIdr > 0) ...[
                    const SizedBox(height: 4),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Expanded(
                          child: Text('Potongan Negosiasi', style: TextStyle(fontSize: 12, color: AppColors.statusSuccess), maxLines: 1, overflow: TextOverflow.ellipsis),
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text('- ${CurrencyConverter.format(negotiatedDiscountIdr, currency: currency, fxRates: fxRates)}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.statusSuccess)),
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 4),
                  if (_isCod)
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Expanded(
                          child: Text('Biaya Layanan COD (tanpa ongkir)', style: TextStyle(fontSize: 12, color: AppColors.secondary), maxLines: 1, overflow: TextOverflow.ellipsis),
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            CurrencyConverter.format(5000, currency: currency, fxRates: fxRates),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.primary),
                          ),
                        ),
                      ],
                    )
                  else
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text('Ongkos Kirim (${_selectedCourier.name})', style: const TextStyle(fontSize: 12, color: AppColors.secondary), maxLines: 1, overflow: TextOverflow.ellipsis),
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            shippingCost == 0 ? 'Gratis (Rp 0)' : CurrencyConverter.format(shippingCost, currency: currency, fxRates: fxRates),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: shippingCost == 0 ? AppColors.statusSuccess : AppColors.primary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  if (_discountIdr > 0) ...[
                    const SizedBox(height: 4),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Expanded(
                          child: Text('Diskon Voucher Mini-Game', style: TextStyle(fontSize: 12, color: AppColors.statusSuccess), maxLines: 1, overflow: TextOverflow.ellipsis),
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text('- ${CurrencyConverter.format(_discountIdr, currency: currency, fxRates: fxRates)}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.statusSuccess)),
                        ),
                      ],
                    ),
                  ],
                  const Divider(height: 14, color: AppColors.border),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Expanded(
                        child: Text(
                          'Total Pembayaran Escrow:',
                          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          CurrencyConverter.format(netPaidIdr, currency: currency, fxRates: fxRates),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, fontFamily: 'monospace', color: AppColors.primary),
                        ),
                      ),
                    ],
                  ),
                  if (heldAmount > 0) ...[
                    const SizedBox(height: 6),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Expanded(
                          child: Text(
                            'Dana lelang ditahan:',
                            style: TextStyle(
                              fontSize: 11,
                              color: AppColors.secondary,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            CurrencyConverter.format(
                              heldAmount,
                              currency: currency,
                              fxRates: fxRates,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: AppColors.secondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          heldAmount > 0
                              ? 'Dana tersedia (saldo + hold):'
                              : 'Saldo Hearts Pay Anda:',
                          style: const TextStyle(
                            fontSize: 11,
                            color: AppColors.secondary,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          CurrencyConverter.format(balance, currency: currency, fxRates: fxRates),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: balance >= netPaidIdr ? AppColors.statusSuccess : AppColors.tertiary,
                          ),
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

            PressableScale(
              onTap: _isCheckingOut ? null : _handlePayment,
              child: ElevatedButton(
                key: const Key('btn_confirm_checkout'),
                onPressed: _isCheckingOut ? null : _handlePayment,
                child: _isCheckingOut
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.neutral),
                      )
                    : const Text('Konfirmasi Bayar via Escrow'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
