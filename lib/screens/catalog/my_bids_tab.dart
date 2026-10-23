import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/api_constants.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/currency_converter.dart';
import '../../providers/auction_provider.dart';
import 'auction_detail_screen.dart';

class MyBidsTab extends StatefulWidget {
  const MyBidsTab({super.key});

  @override
  State<MyBidsTab> createState() => _MyBidsTabState();
}

class _MyBidsTabState extends State<MyBidsTab> {
  String _filter = 'ALL';
  Timer? _refreshTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<AuctionProvider>().loadMyBids();
    });
    _refreshTimer = Timer.periodic(
      const Duration(seconds: 5),
      (_) => context.read<AuctionProvider>().loadMyBids(),
    );
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    super.dispose();
  }

  String _label(String status) => switch (status) {
    'WINNING' => 'SEDANG UNGGUL',
    'PAYMENT_DUE' => 'MENANG · BAYAR',
    'WON' => 'MENANG',
    'OUTBID' => 'KALAH BID',
    'PAYMENT_EXPIRED' => 'GAGAL BAYAR',
    'CANCELLED' => 'DIBATALKAN',
    _ => 'SELESAI',
  };

  Color _color(String status) => switch (status) {
    'WINNING' => AppColors.tertiary,
    'PAYMENT_DUE' || 'WON' => AppColors.statusSuccess,
    'OUTBID' || 'PAYMENT_EXPIRED' => AppColors.error,
    _ => AppColors.secondary,
  };

  List<Map<String, dynamic>> _filtered(List<Map<String, dynamic>> bids) {
    if (_filter == 'ALL') return bids;
    return bids.where((bid) {
      final status = bid['myStatus']?.toString();
      return switch (_filter) {
        'PAYMENT_DUE' => status == 'PAYMENT_DUE' || status == 'WON',
        'WON' =>
          status == 'WON' || status == 'LOST' || status == 'PAYMENT_EXPIRED',
        _ => status == _filter,
      };
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AuctionProvider>();
    final bids = _filtered(provider.myBids);

    return RefreshIndicator(
      onRefresh: provider.loadMyBids,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: [
          SizedBox(
            height: 38,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                _filterChip('ALL', 'Semua'),
                _filterChip('WINNING', 'Unggul'),
                _filterChip('PAYMENT_DUE', 'Menang'),
                _filterChip('OUTBID', 'Kalah Bid'),
                _filterChip('WON', 'Selesai'),
                _filterChip('CANCELLED', 'Dibatalkan'),
              ],
            ),
          ),
          const SizedBox(height: 14),
          if (bids.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 100),
              child: Column(
                children: [
                  if (provider.myBidsErrorMessage != null) ...[
                    const Icon(
                      Icons.cloud_off_rounded,
                      size: 42,
                      color: AppColors.secondary,
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'History bid gagal dimuat',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      provider.myBidsErrorMessage!,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.secondary,
                      ),
                    ),
                    TextButton(
                      onPressed: provider.loadMyBids,
                      child: const Text('Coba lagi'),
                    ),
                  ] else ...[
                    const Icon(
                      Icons.gavel_rounded,
                      size: 42,
                      color: AppColors.secondary,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      _filter == 'ALL'
                          ? 'Belum ada history bid'
                          : 'Belum ada bid di filter ini',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 5),
                    const Text(
                      'Bid lelang yang pernah Anda ikuti akan muncul di sini.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.secondary,
                      ),
                    ),
                  ],
                ],
              ),
            )
          else
            ...bids.map(_bidCard),
        ],
      ),
    );
  }

  Widget _filterChip(String value, String label) {
    final selected = _filter == value;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(label, style: const TextStyle(fontSize: 11)),
        selected: selected,
        selectedColor: AppColors.primary,
        labelStyle: TextStyle(
          color: selected ? AppColors.neutral : AppColors.primary,
        ),
        onSelected: (_) => setState(() => _filter = value),
      ),
    );
  }

  Widget _bidCard(Map<String, dynamic> bid) {
    final product = bid['product'] as Map<String, dynamic>?;
    final status = bid['myStatus']?.toString() ?? 'LOST';
    final title = product?['title']?.toString() ?? 'Barang lelang';
    final myBid = (bid['myBidIdr'] as num?)?.toDouble() ?? 0;
    final current =
        (bid['currentBidIdr'] as num?)?.toDouble() ??
        (bid['startingPriceIdr'] as num?)?.toDouble() ??
        0;
    final auctionId = bid['id']?.toString();

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: AppColors.neutral,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          side: BorderSide(color: _color(status).withValues(alpha: 0.35)),
        ),
        child: InkWell(
          onTap: auctionId == null
              ? null
              : () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => AuctionDetailScreen(
                      auctionId: auctionId,
                      initialAuction: bid,
                    ),
                  ),
                ),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                  child: CachedNetworkImage(
                    imageUrl: ApiConstants.resolveImageUrl(
                      product?['imageUrl'],
                    ),
                    width: 78,
                    height: 92,
                    fit: BoxFit.cover,
                    errorWidget: (_, _, _) =>
                        const Icon(Icons.broken_image_outlined),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: _color(status).withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(AppRadius.sm),
                        ),
                        child: Text(
                          _label(status),
                          style: TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.w800,
                            color: _color(status),
                          ),
                        ),
                      ),
                      const SizedBox(height: 7),
                      Text(
                        title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 7),
                      Text(
                        'Bid Anda  ${CurrencyConverter.format(myBid)}',
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppColors.secondary,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'Bid tertinggi  ${CurrencyConverter.format(current)}',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      if (status == 'PAYMENT_DUE') ...[
                        const SizedBox(height: 7),
                        TextButton(
                          onPressed: auctionId == null
                              ? null
                              : () => Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => AuctionDetailScreen(
                                      auctionId: auctionId,
                                      initialAuction: bid,
                                    ),
                                  ),
                                ),
                          style: TextButton.styleFrom(
                            padding: EdgeInsets.zero,
                            minimumSize: Size.zero,
                          ),
                          child: const Text(
                            'Buka untuk bayar',
                            style: TextStyle(fontSize: 11),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const Icon(
                  Icons.chevron_right_rounded,
                  color: AppColors.secondary,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
