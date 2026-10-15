import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/api_constants.dart';
import '../../core/services/notification_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/currency_converter.dart';
import '../../providers/auth_provider.dart';
import '../../providers/wallet_order_provider.dart';
import '../tab1_explore/product_detail_screen.dart';
import 'relist_dialog.dart';

class MyOrdersSheet extends StatefulWidget {
  const MyOrdersSheet({super.key});

  @override
  State<MyOrdersSheet> createState() => _MyOrdersSheetState();
}

class _MyOrdersSheetState extends State<MyOrdersSheet> with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<WalletOrderProvider>().loadOrders();
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _handleCompleteOrder(String orderId, String productTitle) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.neutral,
        title: const Text('Konfirmasi Penerimaan Barang'),
        content: Text('Apakah Anda sudah menerima "$productTitle" dalam kondisi sesuai deskripsi? Dana escrow akan dicairkan ke penjual dan blok kepemilikan baru akan dicetak ke blockchain.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.statusSuccess),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Ya, Konfirmasi & Cairkan'),
          ),
        ],
      ),
    );

    if (confirm == true && mounted) {
      try {
        final walletOrder = context.read<WalletOrderProvider>();
        final auth = context.read<AuthProvider>();

        final res = await walletOrder.completeOrder(orderId);
        await auth.initAuth();

        final blockIndex = res['newBlock']?['blockIndex'] ?? 1;

        await NotificationService.showInstantNotification(
          title: '📜 Blockchain Block #$blockIndex Dicetak!',
          body: 'Pesanan selesai. Hak kepemilikan "$productTitle" resmi berpindah ke akun Anda di blockchain.',
        );

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              backgroundColor: AppColors.statusSuccess,
              content: Text('Pesanan Selesai! Sertifikat Blockchain kepemilikan baru telah diterbitkan.'),
            ),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Gagal menyelesaikan pesanan: $e')),
          );
        }
      }
    }
  }

  Future<void> _handleCancelOrder(String orderId) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.neutral,
        title: const Text('Batalkan Pesanan Escrow?'),
        content: const Text('Pesanan akan dibatalkan, dana akan otomatis di-refund penuh ke saldo Hearts Pay Anda, dan status barang kembali menjadi tersedia.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Kembali')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.tertiary),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Batalkan & Refund'),
          ),
        ],
      ),
    );

    if (confirm == true && mounted) {
      try {
        final walletOrder = context.read<WalletOrderProvider>();
        final auth = context.read<AuthProvider>();

        await walletOrder.cancelOrder(orderId);
        await auth.initAuth();

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Pesanan dibatalkan. Dana telah di-refund ke Hearts Pay Anda.')),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Gagal membatalkan pesanan: $e')),
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final wallet = context.watch<WalletOrderProvider>();
    final buyerOrders = wallet.buyerOrders;
    final sellerOrders = wallet.sellerOrders;

    return Container(
      height: MediaQuery.of(context).size.height * 0.82,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      decoration: const BoxDecoration(
        color: AppColors.neutral,
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.lg)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'PESANAN & TRANSAKSI ESCROW',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, letterSpacing: 1.5, fontFamily: 'serif'),
              ),
              IconButton(icon: const Icon(Icons.close_rounded, size: 20), onPressed: () => Navigator.pop(context)),
            ],
          ),
          const SizedBox(height: 8),

          TabBar(
            controller: _tabController,
            labelColor: AppColors.primary,
            unselectedLabelColor: AppColors.secondary,
            indicatorColor: AppColors.primary,
            indicatorSize: TabBarIndicatorSize.tab,
            tabs: [
              Tab(text: 'Pembelian Saya (${buyerOrders.length})'),
              Tab(text: 'Penjualan Saya (${sellerOrders.length})'),
            ],
          ),
          const SizedBox(height: 12),

          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                _buildOrdersList(buyerOrders, isBuyer: true),
                _buildOrdersList(sellerOrders, isBuyer: false),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOrdersList(List<Map<String, dynamic>> orders, {required bool isBuyer}) {
    if (orders.isEmpty) {
      return const Center(
        child: Text('Belum ada pesanan.', style: TextStyle(color: AppColors.secondary)),
      );
    }

    return ListView.separated(
      itemCount: orders.length,
      separatorBuilder: (_, _) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        final order = orders[index];
        final String orderId = order['id'] ?? '';
        final String status = order['status'] ?? 'PAID_IN_ESCROW';
        final double amount = (order['amountIdr'] as num?)?.toDouble() ?? 0.0;
        final double netPaid = (order['netPaidIdr'] as num?)?.toDouble() ?? amount;
        final product = order['product'] as Map<String, dynamic>? ?? {};
        final String title = product['title'] ?? 'Preloved Garment';
        final String imageUrl = ApiConstants.resolveImageUrl(product['imageUrl']);

        Color statusColor = AppColors.statusWarning;
        String statusLabel = 'IN ESCROW (DANA DITAHAN)';
        if (status == 'COMPLETED') {
          statusColor = AppColors.statusSuccess;
          statusLabel = 'SELESAI (COMPLETED)';
        } else if (status == 'CANCELLED') {
          statusColor = AppColors.tertiary;
          statusLabel = 'DIBATALKAN & REFUND';
        }

        return Container(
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
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: statusColor.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(AppRadius.sm),
                    ),
                    child: Text(
                      statusLabel,
                      style: TextStyle(fontSize: 9, fontWeight: FontWeight.w700, color: statusColor),
                    ),
                  ),
                  Text('#${orderId.substring(0, 8)}', style: const TextStyle(fontSize: 10, fontFamily: 'monospace', color: AppColors.secondary)),
                ],
              ),
              const SizedBox(height: 8),

              Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                    child: CachedNetworkImage(
                      imageUrl: imageUrl,
                      width: 50,
                      height: 50,
                      fit: BoxFit.cover,
                      errorWidget: (_, _, _) => const Icon(Icons.broken_image),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(title, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600), maxLines: 1, overflow: TextOverflow.ellipsis),
                        const SizedBox(height: 2),
                        Text(
                          'Net Bayar: ${CurrencyConverter.format(netPaid)}',
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, fontFamily: 'monospace'),
                        ),
                      ],
                    ),
                  ),
                ],
              ),

              if (isBuyer) ...[
                const SizedBox(height: 10),
                if (status == 'PAID_IN_ESCROW')
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(double.infinity, 36),
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            side: const BorderSide(color: AppColors.tertiary),
                            foregroundColor: AppColors.tertiary,
                          ),
                          onPressed: () => _handleCancelOrder(orderId),
                          child: const Text('Batalkan & Refund', style: TextStyle(fontSize: 11)),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            minimumSize: const Size(double.infinity, 36),
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            backgroundColor: AppColors.statusSuccess,
                          ),
                          onPressed: () => _handleCompleteOrder(orderId, title),
                          child: const Text('Pesanan Diterima', style: TextStyle(fontSize: 11)),
                        ),
                      ),
                    ],
                  ),

                if (status == 'COMPLETED')
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(double.infinity, 36),
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                          ),
                          onPressed: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(builder: (_) => ProductDetailScreen(product: product)),
                            );
                          },
                          icon: const Icon(Icons.verified_outlined, size: 14),
                          label: const Text('Lihat Passport', style: TextStyle(fontSize: 11)),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            minimumSize: const Size(double.infinity, 36),
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                          ),
                          onPressed: () {
                            showDialog(
                              context: context,
                              builder: (_) => RelistDialog(product: product),
                            );
                          },
                          icon: const Icon(Icons.repeat_rounded, size: 14),
                          label: const Text('One-Click Relist', style: TextStyle(fontSize: 11)),
                        ),
                      ),
                    ],
                  ),
              ],
            ],
          ),
        );
      },
    );
  }
}
