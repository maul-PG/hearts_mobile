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

  String _statusLabel(String status, String? rejectionCode) {
    if (status == 'CANCELLED' && rejectionCode != null) {
      return 'Ditolak';
    }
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
        return 'Tanpa pemenang / gagal bayar';
      case 'CANCELLED':
        return 'Dibatalkan';
      default:
        return status;
    }
  }

  String _rejectionLabel(String code) {
    return switch (code) {
      'PRICE_NOT_SUITABLE' => 'Harga belum sesuai',
      'NOT_RARE' => 'Produk bukan rare',
      _ => 'Alasan lain',
    };
  }

  bool _canResubmit(Map<String, dynamic> auction) {
    final status = auction['status']?.toString();
    final rejectionCode = auction['rejectionCode']?.toString();
    final resubmitCount = (auction['resubmitCount'] as num?)?.toInt() ?? 0;
    if (resubmitCount >= 3) return false;
    if (status == 'EXPIRED') return true;
    if (status == 'CANCELLED' && rejectionCode != 'NOT_RARE') return true;
    return false;
  }

  Future<void> _openResubmitDialog(Map<String, dynamic> auction) async {
    final proposedController = TextEditingController(
      text: ((auction['proposedStartPrice'] as num?)?.toDouble() ?? 0)
          .round()
          .toString(),
    );
    final noteController = TextEditingController();
    String? error;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: AppColors.neutral,
          title: const Text(
            'Ajukan Ulang Lelang',
            style: TextStyle(fontSize: 16),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: proposedController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Harga awal usulan (IDR)',
                  prefixText: 'Rp ',
                ),
                onChanged: (_) => setDialogState(() => error = null),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: noteController,
                maxLength: 255,
                decoration: const InputDecoration(
                  labelText: 'Catatan untuk admin (opsional)',
                ),
              ),
              if (error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    error!,
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppColors.error,
                    ),
                  ),
                ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Batal'),
            ),
            TextButton(
              onPressed: () {
                final price = double.tryParse(
                  proposedController.text.replaceAll(RegExp(r'[^0-9]'), ''),
                );
                if (price == null || price <= 0) {
                  setDialogState(() => error = 'Masukkan harga yang valid.');
                  return;
                }
                Navigator.pop(ctx, true);
              },
              child: const Text('Ajukan Ulang'),
            ),
          ],
        ),
      ),
    );

    if (confirmed != true || !mounted) {
      proposedController.dispose();
      noteController.dispose();
      return;
    }

    final price = double.parse(
      proposedController.text.replaceAll(RegExp(r'[^0-9]'), ''),
    );
    final note = noteController.text.trim();
    proposedController.dispose();
    noteController.dispose();

    try {
      await context.read<AuctionProvider>().resubmitAuction(
        auction['id'].toString(),
        proposedStartPrice: price,
        note: note.isEmpty ? null : note,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Lelang berhasil diajukan ulang.')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString())),
      );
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
                  final product =
                      auction['product'] as Map<String, dynamic>?;
                  final startingPrice =
                      (auction['startingPriceIdr'] as num?)?.toDouble() ??
                      (auction['proposedStartPrice'] as num?)?.toDouble() ??
                      0;
                  final rawStatus = auction['status']?.toString() ?? '';
                  final rejectionCode =
                      auction['rejectionCode']?.toString();
                  final resubmitCount =
                      (auction['resubmitCount'] as num?)?.toInt() ?? 0;
                  final canResubmit = _canResubmit(auction);

                  final statusColor = switch (rawStatus) {
                    'ACTIVE' => AppColors.tertiary,
                    'PENDING' => AppColors.statusWarning,
                    'SETTLED' => AppColors.statusSuccess,
                    'CANCELLED' || 'EXPIRED' => AppColors.error,
                    _ => AppColors.secondary,
                  };

                  return Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.neutral,
                      borderRadius: BorderRadius.circular(AppRadius.md),
                      border: Border.all(
                        color: canResubmit
                            ? AppColors.error.withValues(alpha: 0.4)
                            : AppColors.border,
                      ),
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
                          _statusLabel(rawStatus, rejectionCode),
                          style: TextStyle(
                            fontSize: 11,
                            color: statusColor,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        if (rejectionCode != null) ...[
                          const SizedBox(height: 2),
                          Text(
                            'Alasan: ${_rejectionLabel(rejectionCode)}',
                            style: const TextStyle(
                              fontSize: 10,
                              color: AppColors.secondary,
                            ),
                          ),
                        ],
                        const SizedBox(height: 4),
                        Text(
                          'Harga awal: ${CurrencyConverter.format(startingPrice)}',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        if (auction['reviewNote'] != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Text(
                              'Catatan admin: ${auction['reviewNote']}',
                              style: const TextStyle(
                                fontSize: 10,
                                color: AppColors.secondary,
                              ),
                            ),
                          ),
                        if (resubmitCount > 0)
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Text(
                              'Sudah diajukan ulang $resubmitCount/3 kali.',
                              style: const TextStyle(
                                fontSize: 10,
                                color: AppColors.secondary,
                              ),
                            ),
                          ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton(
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
                            ),
                            if (canResubmit) ...[
                              const SizedBox(width: 8),
                              Expanded(
                                child: ElevatedButton(
                                  style: ElevatedButton.styleFrom(
                                    minimumSize:
                                        const Size(double.infinity, 36),
                                  ),
                                  onPressed: () =>
                                      _openResubmitDialog(auction),
                                  child: const Text(
                                    'Ajukan Ulang',
                                    style: TextStyle(fontSize: 11),
                                  ),
                                ),
                              ),
                            ],
                          ],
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
