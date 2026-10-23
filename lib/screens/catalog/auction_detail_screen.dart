import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/api_constants.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/currency_converter.dart';
import '../../core/utils/time_converter.dart';
import '../../providers/auction_provider.dart';
import '../../providers/auth_provider.dart';
import '../../providers/catalog_provider.dart';
import '../../widgets/countdown_text.dart';
import 'bid_sheet.dart';
import 'checkout_sheet.dart';

class AuctionDetailScreen extends StatefulWidget {
  const AuctionDetailScreen({
    super.key,
    required this.auctionId,
    this.initialAuction,
  });

  final String auctionId;
  final Map<String, dynamic>? initialAuction;

  @override
  State<AuctionDetailScreen> createState() => _AuctionDetailScreenState();
}

class _AuctionDetailScreenState extends State<AuctionDetailScreen> {
  Map<String, dynamic>? _auction;
  Timer? _pollTimer;
  bool _isLoading = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _auction = widget.initialAuction;
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
    _pollTimer = Timer.periodic(
      const Duration(seconds: 5),
      (_) => _load(silent: true),
    );
  }

  Future<void> _load({bool silent = false}) async {
    if (!silent) {
      setState(() {
        _isLoading = true;
        _errorMessage = null;
      });
    }
    final auction = await context.read<AuctionProvider>().loadDetail(
      widget.auctionId,
      silent: silent,
    );
    if (!mounted) return;
    setState(() {
      if (auction != null) _auction = auction;
      _isLoading = false;
      if (auction == null && _auction == null) {
        _errorMessage =
            context.read<AuctionProvider>().errorMessage ??
            'Lelang tidak dapat dimuat.';
      }
    });
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    super.dispose();
  }

  DateTime? _parseUtc(dynamic value) {
    if (value == null) return null;
    return DateTime.tryParse(value.toString())?.toUtc();
  }

  String _statusLabel(String? status) {
    switch (status) {
      case 'ACTIVE':
        return 'LELANG BERLANGSUNG';
      case 'SCHEDULED':
        return 'SEGERA DIMULAI';
      case 'PENDING':
        return 'MENUNGGU PERSETUJUAN ADMIN';
      case 'PENDING_PAYMENT':
        return 'MENUNGGU PEMBAYARAN';
      case 'SETTLED':
        return 'SELESAI';
      case 'EXPIRED':
        return 'KEDALUWARSA / GAGAL BAYAR';
      case 'CANCELLED':
        return 'DIBATALKAN';
      default:
        return 'LELANG';
    }
  }

  DateTime _serverNow() => context.read<AuctionProvider>().currentServerTimeUtc;

  Future<void> _openBidSheet(Map<String, dynamic> auction) async {
    final auth = context.read<AuthProvider>();
    if (auth.currentUser == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Masuk terlebih dahulu untuk ikut lelang.'),
        ),
      );
      return;
    }
    if (auth.isAuctionBlacklisted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            auth.auctionBlacklistReason ??
                'Akun Anda diblacklist dari lelang karena gagal bayar.',
          ),
        ),
      );
      return;
    }

    final product = auction['product'] as Map<String, dynamic>?;
    final sellerId = product?['sellerId'];
    if (sellerId != null && sellerId == auth.currentUser?['id']) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Anda tidak dapat menawar barang milik sendiri.'),
        ),
      );
      return;
    }

    final result = await showModalBottomSheet<double>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => BidSheet(auction: auction),
    );
    if (result != null) {
      await auth.refreshProfile();
      if (!mounted) return;
      await context.read<AuctionProvider>().loadMyBids();
      await _load(silent: true);
    }
  }

  Future<void> _openCheckout(Map<String, dynamic> auction) async {
    final product = auction['product'] as Map<String, dynamic>?;
    if (product == null) return;
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => CheckoutSheet(
        product: product,
        agreedPriceIdr: (auction['winningBidIdr'] as num?)?.toDouble(),
        auctionId: auction['id'].toString(),
        heldAmountIdr: (auction['heldAmountIdr'] as num?)?.toDouble(),
      ),
    );
    if (!mounted) return;
    await context.read<AuthProvider>().refreshProfile();
    await _load(silent: true);
  }

  @override
  Widget build(BuildContext context) {
    final auction = _auction;
    final status = auction?['status']?.toString();
    final product = auction?['product'] as Map<String, dynamic>?;
    final auth = context.watch<AuthProvider>();
    final catalog = context.watch<CatalogProvider>();
    final currency = catalog.selectedCurrency;
    final fxRates = catalog.fxRates;

    final isSeller =
        product?['sellerId'] != null &&
        product!['sellerId'] == auth.currentUser?['id'];
    final isWinner =
        auction?['winnerId'] != null &&
        auction!['winnerId'] == auth.currentUser?['id'];
    final isBlacklisted = auth.isAuctionBlacklisted;
    final canBid = status == 'ACTIVE' && !isSeller && !isBlacklisted;

    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        title: const Text(
          'LELANG',
          style: TextStyle(fontSize: 13, letterSpacing: 2),
        ),
      ),
      body: _isLoading && auction == null
          ? const Center(child: CircularProgressIndicator())
          : _errorMessage != null && auction == null
          ? Center(child: Text(_errorMessage!))
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                children: [
                  if (product != null) _buildProductCard(product, auction!),
                  if (isBlacklisted) ...[
                    const SizedBox(height: 12),
                    _buildBlacklistBanner(auth),
                  ],
                  const SizedBox(height: 16),
                  _buildStatusCard(auction!, status, currency, fxRates),
                  const SizedBox(height: 16),
                  _buildScheduleCard(auction, status),
                  const SizedBox(height: 16),
                  _buildBidHistory(auction),
                ],
              ),
            ),
      bottomNavigationBar: auction == null
          ? null
          : _buildBottomBar(
              auction,
              status,
              canBid,
              isWinner,
              isSeller,
              isBlacklisted,
            ),
    );
  }

  Widget _buildProductCard(
    Map<String, dynamic> product,
    Map<String, dynamic> auction,
  ) {
    final seller = product['seller'] as Map<String, dynamic>?;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.md),
          child: AspectRatio(
            aspectRatio: 1.15,
            child: CachedNetworkImage(
              imageUrl: ApiConstants.resolveImageUrl(product['imageUrl']),
              fit: BoxFit.cover,
              errorWidget: (_, _, _) => Container(
                color: AppColors.muted,
                child: const Icon(Icons.broken_image_outlined),
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                product['title']?.toString() ?? '',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '${seller?['username'] ?? 'Penjual'} · ${product['size'] ?? '-'} · ${product['conditionRating'] ?? '-'}',
                style: const TextStyle(
                  fontSize: 11,
                  color: AppColors.secondary,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildBlacklistBanner(AuthProvider auth) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.error.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: AppColors.error.withValues(alpha: 0.35)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.block_rounded, size: 16, color: AppColors.error),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              auth.auctionBlacklistReason ?? 'Akun Anda diblacklist dari lelang karena gagal menyelesaikan pembayaran.',
              style: const TextStyle(
                fontSize: 11,
                height: 1.4,
                color: AppColors.error,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatusCard(
    Map<String, dynamic> auction,
    String? status,
    String currency,
    Map<String, dynamic> fxRates,
  ) {
    final currentBid =
        (auction['currentBidIdr'] as num?)?.toDouble() ??
        (auction['startingPriceIdr'] as num?)?.toDouble() ??
        0;
    final minimumNext = (auction['minimumNextBid'] as num?)?.toDouble() ?? 0;
    final heldAmount = (auction['heldAmountIdr'] as num?)?.toDouble() ?? 0;
    final extensions = (auction['antiSnipingExtensions'] as num?)?.toInt() ?? 0;
    final endsAt = _parseUtc(auction['endsAtUtc']);
    final paymentDeadline = _parseUtc(auction['paymentDeadlineUtc']);

    return Container(
      padding: const EdgeInsets.fromLTRB(0, 14, 0, 6),
      decoration: const BoxDecoration(
        border: Border(
          top: BorderSide(color: AppColors.border),
          bottom: BorderSide(color: AppColors.border),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: status == 'ACTIVE'
                      ? AppColors.tertiary
                      : AppColors.primary,
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
                child: Text(
                  _statusLabel(status),
                  style: const TextStyle(
                    fontSize: 9,
                    color: AppColors.neutral,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.6,
                  ),
                ),
              ),
              const Spacer(),
              if (status == 'ACTIVE' && endsAt != null)
                CountdownText(
                  targetUtc: endsAt,
                  nowProvider: _serverNow,
                  prefix: 'Sisa ',
                  onCompleted: () => _load(silent: true),
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppColors.tertiary,
                    fontFamily: 'monospace',
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            currentBid > 0 ? 'Bid tertinggi' : 'Harga awal',
            style: const TextStyle(fontSize: 11, color: AppColors.secondary),
          ),
          const SizedBox(height: 2),
          Text(
            CurrencyConverter.format(
              currentBid,
              currency: currency,
              fxRates: fxRates,
            ),
            style: const TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.w800,
              color: AppColors.primary,
            ),
          ),
          if (status == 'ACTIVE') ...[
            const SizedBox(height: 4),
            Text(
              'Bid berikutnya minimal ${CurrencyConverter.format(minimumNext)}',
              style: const TextStyle(fontSize: 11, color: AppColors.secondary),
            ),
            if (heldAmount > 0)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(
                  'Dana tertahan penawar tertinggi: ${CurrencyConverter.format(heldAmount)}',
                  style: const TextStyle(
                    fontSize: 10,
                    color: AppColors.secondary,
                  ),
                ),
              ),
            if (extensions > 0)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(
                  'Waktu diperpanjang $extensions kali karena bid mendekati penutupan.',
                  style: const TextStyle(
                    fontSize: 10,
                    color: AppColors.tertiary,
                  ),
                ),
              ),
          ],
          if (status == 'PENDING_PAYMENT' && paymentDeadline != null) ...[
            const SizedBox(height: 8),
            CountdownText(
              targetUtc: paymentDeadline,
              nowProvider: _serverNow,
              prefix: 'Batas bayar ',
              onCompleted: () => _load(silent: true),
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: AppColors.statusWarning,
              ),
            ),
          ],
          if (auction['bidCount'] != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                '${auction['bidCount']} penawaran',
                style: const TextStyle(
                  fontSize: 11,
                  color: AppColors.secondary,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildScheduleCard(Map<String, dynamic> auction, String? status) {
    final startsAt = _parseUtc(auction['startsAtUtc']);
    final endsAt = _parseUtc(auction['endsAtUtc']);
    if (startsAt == null && endsAt == null) return const SizedBox.shrink();

    String formatUtc(DateTime? value) {
      if (value == null) return '-';
      return TimeConverter.formatIn4Timezones(value)['WIB'] ?? '-';
    }

    return Container(
      padding: const EdgeInsets.fromLTRB(0, 14, 0, 6),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.border)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Jadwal Lelang',
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          _scheduleRow('Dibuka', formatUtc(startsAt)),
          const SizedBox(height: 4),
          _scheduleRow('Ditutup', formatUtc(endsAt)),
          if (status == 'SCHEDULED' && startsAt != null) ...[
            const SizedBox(height: 10),
            CountdownText(
              targetUtc: startsAt,
              nowProvider: _serverNow,
              prefix: 'Mulai dalam ',
              onCompleted: () => _load(silent: true),
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: AppColors.tertiary,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _scheduleRow(String label, String value) {
    return Row(
      children: [
        SizedBox(
          width: 70,
          child: Text(
            label,
            style: const TextStyle(fontSize: 11, color: AppColors.secondary),
          ),
        ),
        Expanded(child: Text(value, style: const TextStyle(fontSize: 12))),
      ],
    );
  }

  Widget _buildBidHistory(Map<String, dynamic> auction) {
    final bids = auction['bids'];
    final list = bids is List ? bids : const [];

    return Container(
      padding: const EdgeInsets.fromLTRB(0, 14, 0, 6),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.border)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Riwayat Penawaran',
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          if (list.isEmpty)
            const Text(
              'Belum ada penawaran.',
              style: TextStyle(fontSize: 12, color: AppColors.secondary),
            )
          else
            for (final raw in list) _bidRow(raw),
        ],
      ),
    );
  }

  String _initial(String? value) {
    if (value == null || value.isEmpty) return '?';
    return value.substring(0, 1).toUpperCase();
  }

  Widget _bidRow(dynamic raw) {
    final bid = Map<String, dynamic>.from(raw as Map);
    final bidder = bid['bidder'] as Map<String, dynamic>?;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          CircleAvatar(
            radius: 12,
            backgroundColor: AppColors.muted,
            child: Text(
              _initial(bidder?['username']?.toString()),
              style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              bidder?['username']?.toString() ?? 'Anonim',
              style: const TextStyle(fontSize: 12),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          Text(
            CurrencyConverter.format((bid['amountIdr'] as num).toDouble()),
            style: TextStyle(
              fontSize: 12,
              fontWeight: bid['isWinning'] == true
                  ? FontWeight.w800
                  : FontWeight.w500,
              color: bid['isWinning'] == true
                  ? AppColors.tertiary
                  : AppColors.primary,
            ),
          ),
        ],
      ),
    );
  }

  Widget? _buildBottomBar(
    Map<String, dynamic> auction,
    String? status,
    bool canBid,
    bool isWinner,
    bool isSeller,
    bool isBlacklisted,
  ) {
    final winnerId = auction['winnerId'];
    final showPay = status == 'PENDING_PAYMENT' && isWinner;

    if (status == 'ACTIVE' && isBlacklisted) {
      return _bottomContainer(
        const Text(
          'Penawaran dinonaktifkan karena akun Anda diblacklist dari lelang.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 12, color: AppColors.error),
        ),
      );
    }

    if (!canBid && !showPay) {
      if (status == 'PENDING_PAYMENT' && winnerId != null && !isWinner) {
        return _bottomContainer(
          const Text(
            'Lelang telah ditutup. Menunggu pembayaran pemenang.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: AppColors.secondary),
          ),
        );
      }
      if (isSeller) {
        return _bottomContainer(
          const Text(
            'Anda adalah pemilik barang ini.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: AppColors.secondary),
          ),
        );
      }
      return null;
    }

    return _bottomContainer(
      ElevatedButton(
        key: const Key('btn_place_bid'),
        onPressed: showPay
            ? () => _openCheckout(auction)
            : () => _openBidSheet(auction),
        child: Text(
          showPay ? 'Bayar Sekarang via Hearts Pay' : 'Pasang Penawaran',
        ),
      ),
    );
  }

  Widget _bottomContainer(Widget child) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      decoration: const BoxDecoration(
        color: AppColors.neutral,
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      child: SafeArea(top: false, child: child),
    );
  }
}
