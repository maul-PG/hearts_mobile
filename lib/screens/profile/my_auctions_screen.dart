import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/currency_converter.dart';
import '../../providers/auction_provider.dart';
import '../catalog/auction_detail_screen.dart';

class MyAuctionsScreen extends StatefulWidget {
  const MyAuctionsScreen({super.key});

  @override
  State<MyAuctionsScreen> createState() => _MyAuctionsScreenState();
}

class _MyAuctionsScreenState extends State<MyAuctionsScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<AuctionProvider>().loadMyAuctions();
    });
  }

  String _statusLabel(String status) {
    switch (status) {
      case 'PENDING':
        return 'Menunggu review admin';
      case 'SCHEDULED':
        return 'Terjadwal';
      case 'ACTIVE':
        return 'Sedang berlangsung';
      case 'PENDING_PAYMENT':
        return 'Menunggu pembayaran pemenang';
      case 'SETTLED':
        return 'Selesai';
      case 'EXPIRED':
        return 'Tanpa pemenang';
      case 'CANCELLED':
        return 'Dibatalkan';
      default:
        return status;
    }
  }

  @override
  Widget build(BuildContext context) {
    final auctions = context.watch<AuctionProvider>();

    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        title: const Text(
          'LELANG SAYA',
          style: TextStyle(fontSize: 13, letterSpacing: 2),
        ),
      ),
      body: RefreshIndicator(
        onRefresh: auctions.loadMyAuctions,
        child: auctions.myAuctions.isEmpty
            ? ListView(
                padding: const EdgeInsets.all(24),
                children: const [
                  SizedBox(height: 80),
                  Center(
                    child: Text(
                      'Belum ada pengajuan lelang.\nAktifkan opsi lelang saat menjual Timed Drop.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 12, color: AppColors.secondary),
                    ),
                  ),
                ],
              )
            : ListView.builder(
                padding: const EdgeInsets.all(16),
                itemCount: auctions.myAuctions.length,
                itemBuilder: (context, index) {
                  final auction = auctions.myAuctions[index];
                  final product = auction['product'] as Map<String, dynamic>?;
                  final startingPrice =
                      (auction['startingPriceIdr'] as num?)?.toDouble() ??
                      (auction['proposedStartPrice'] as num?)?.toDouble() ??
                      0;

                  return Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.neutral,
                      borderRadius: BorderRadius.circular(AppRadius.md),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          product?['title']?.toString() ?? '-',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _statusLabel(auction['status']?.toString() ?? ''),
                          style: const TextStyle(
                            fontSize: 11,
                            color: AppColors.secondary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          CurrencyConverter.format(startingPrice),
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        if (auction['reviewNote'] != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Text(
                              auction['reviewNote'].toString(),
                              style: const TextStyle(
                                fontSize: 10,
                                color: AppColors.secondary,
                              ),
                            ),
                          ),
                        const SizedBox(height: 8),
                        OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(double.infinity, 36),
                          ),
                          onPressed: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => AuctionDetailScreen(
                                  auctionId: auction['id'].toString(),
                                  initialAuction: auction,
                                ),
                              ),
                            );
                          },
                          child: const Text(
                            'Lihat Lelang',
                            style: TextStyle(fontSize: 11),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
      ),
    );
  }
}
