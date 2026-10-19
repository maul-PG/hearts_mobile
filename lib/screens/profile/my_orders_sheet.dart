import 'dart:io';
import 'dart:math';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import '../../core/constants/api_constants.dart';
import '../../core/services/notification_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/currency_converter.dart';
import '../../core/utils/image_compress_util.dart';
import '../../providers/auth_provider.dart';
import '../../providers/wallet_order_provider.dart';
import '../catalog/product_detail_screen.dart';
import 'courier_tracking_sheet.dart';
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

  /// FR-65: Interactive Courier Tracking Timeline Sheet
  void _openCourierTracking(Map<String, dynamic> order) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => CourierTrackingSheet(order: order),
    );
  }

  /// FR-50 & FR-59: Seller Ships Order with Mandatory Packing Proof & Tracking Number
  Future<void> _handleShipOrder(String orderId, String productTitle) async {
    final resiController = TextEditingController();
    final randomSuffix = (1000000000 + Random().nextInt(900000000)).toString();
    resiController.text = 'JNE-$randomSuffix';

    File? proofImageFile;
    String? proofImageUrl;
    final picker = ImagePicker();

    final bool? confirmed = await showDialog<bool>(
      context: context,
      barrierDismissible: true,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (dialogCtx, setDialogState) => Dialog(
          backgroundColor: AppColors.neutral,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.lg)),
          insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
          child: Container(
            constraints: const BoxConstraints(maxWidth: 420),
            padding: const EdgeInsets.all(20),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.inventory_2_outlined, color: AppColors.primary, size: 22),
                      const SizedBox(width: 8),
                      const Expanded(
                        child: Text(
                          'Bukti Pengepakan & Input Resi',
                          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close, size: 20),
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                        onPressed: () => Navigator.pop(dialogCtx, false),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Wajib menyertakan 1 foto kemasan paket yang rapi beserta label nomor resi sebelum pesanan "$productTitle" dapat dikirimkan.',
                    style: const TextStyle(fontSize: 12, color: AppColors.secondary, height: 1.4),
                  ),
                  const SizedBox(height: 16),

                  // Photo Proof Section
                  const Text(
                    'FOTO BUKTI PAKET (WAJIB)',
                    style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, letterSpacing: 1, color: AppColors.primary),
                  ),
                  const SizedBox(height: 8),
                  if (proofImageFile != null)
                    Stack(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(AppRadius.md),
                          child: Image.file(proofImageFile!, height: 130, width: double.infinity, fit: BoxFit.cover),
                        ),
                        Positioned(
                          top: 4,
                          right: 4,
                          child: GestureDetector(
                            onTap: () => setDialogState(() => proofImageFile = null),
                            child: Container(
                              padding: const EdgeInsets.all(4),
                              decoration: const BoxDecoration(color: Colors.black54, shape: BoxShape.circle),
                              child: const Icon(Icons.close, size: 14, color: Colors.white),
                            ),
                          ),
                        ),
                      ],
                    )
                  else if (proofImageUrl != null)
                    Stack(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(AppRadius.md),
                          child: CachedNetworkImage(
                            imageUrl: ApiConstants.resolveImageUrl(proofImageUrl!),
                            height: 130,
                            width: double.infinity,
                            fit: BoxFit.cover,
                          ),
                        ),
                        Positioned(
                          top: 4,
                          right: 4,
                          child: GestureDetector(
                            onTap: () => setDialogState(() => proofImageUrl = null),
                            child: Container(
                              padding: const EdgeInsets.all(4),
                              decoration: const BoxDecoration(color: Colors.black54, shape: BoxShape.circle),
                              child: const Icon(Icons.close, size: 14, color: Colors.white),
                            ),
                          ),
                        ),
                      ],
                    )
                  else
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(AppRadius.md),
                        border: Border.all(color: AppColors.tertiary.withValues(alpha: 0.6)),
                      ),
                      child: Column(
                        children: [
                          const Icon(Icons.add_a_photo_outlined, size: 28, color: AppColors.secondary),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton.icon(
                                  style: OutlinedButton.styleFrom(
                                    minimumSize: const Size(0, 36),
                                    padding: const EdgeInsets.symmetric(horizontal: 8),
                                  ),
                                  onPressed: () async {
                                    final picked = await picker.pickImage(source: ImageSource.camera);
                                    if (picked != null) {
                                      final compressed = await ImageCompressUtil.compressImage(File(picked.path));
                                      setDialogState(() {
                                        proofImageFile = compressed;
                                        proofImageUrl = null;
                                      });
                                    }
                                  },
                                  icon: const Icon(Icons.camera_alt, size: 14),
                                  label: const Text('Kamera', style: TextStyle(fontSize: 11)),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: OutlinedButton.icon(
                                  style: OutlinedButton.styleFrom(
                                    minimumSize: const Size(0, 36),
                                    padding: const EdgeInsets.symmetric(horizontal: 8),
                                  ),
                                  onPressed: () async {
                                    final picked = await picker.pickImage(source: ImageSource.gallery);
                                    if (picked != null) {
                                      final compressed = await ImageCompressUtil.compressImage(File(picked.path));
                                      setDialogState(() {
                                        proofImageFile = compressed;
                                        proofImageUrl = null;
                                      });
                                    }
                                  },
                                  icon: const Icon(Icons.photo_library, size: 14),
                                  label: const Text('Galeri', style: TextStyle(fontSize: 11)),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          TextButton(
                            style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                            onPressed: () {
                              setDialogState(() {
                                proofImageUrl = 'https://images.unsplash.com/photo-1549465220-1a8b9238cd48?w=800';
                                proofImageFile = null;
                              });
                            },
                            child: const Text('Gunakan Foto Paket Simulator', style: TextStyle(fontSize: 11, color: AppColors.secondary)),
                          ),
                        ],
                      ),
                    ),

                  const SizedBox(height: 16),
                  const Text(
                    'NOMOR RESI PENGIRIMAN',
                    style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, letterSpacing: 1, color: AppColors.primary),
                  ),
                  const SizedBox(height: 6),
                  TextField(
                    controller: resiController,
                    textCapitalization: TextCapitalization.characters,
                    decoration: InputDecoration(
                      labelText: 'Nomor Resi Kurir',
                      prefixIcon: const Icon(Icons.qr_code, size: 18),
                      suffixIcon: IconButton(
                        icon: const Icon(Icons.refresh, size: 18),
                        tooltip: 'Generate Resi Acak',
                        onPressed: () {
                          final rand = (1000000000 + Random().nextInt(900000000)).toString();
                          resiController.text = 'JNE-$rand';
                        },
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),

                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          style: OutlinedButton.styleFrom(minimumSize: const Size(0, 44)),
                          onPressed: () => Navigator.pop(dialogCtx, false),
                          child: const Text('Batal'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        flex: 2,
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(minimumSize: const Size(0, 44)),
                          onPressed: () {
                            if (resiController.text.trim().isEmpty) {
                              ScaffoldMessenger.of(dialogCtx).showSnackBar(
                                const SnackBar(content: Text('Nomor resi wajib diisi.')),
                              );
                              return;
                            }
                            if (proofImageFile == null && (proofImageUrl == null || proofImageUrl!.isEmpty)) {
                              ScaffoldMessenger.of(dialogCtx).showSnackBar(
                                const SnackBar(content: Text('Foto bukti packing wajib diunggah.')),
                              );
                              return;
                            }
                            Navigator.pop(dialogCtx, true);
                          },
                          child: const Text('Kirim Paket Sekarang', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    if (confirmed == true && mounted) {
      try {
        final tracking = resiController.text.trim();
        final walletOrder = context.read<WalletOrderProvider>();

        await walletOrder.shipOrder(
          orderId,
          tracking,
          packingProofFile: proofImageFile,
          packingProofUrl: proofImageUrl,
        );

        await NotificationService.showInstantNotification(
          title: '📦 Pesanan Telah Dikirim!',
          body: 'Resi $tracking untuk "$productTitle" berhasil disimpan dengan bukti pengepakan. Menunggu konfirmasi pembeli.',
        );

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              backgroundColor: AppColors.statusSuccess,
              content: Text('Pesanan berhasil dikirim dengan nomor resi $tracking & bukti pengepakan!'),
            ),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Gagal mengirim pesanan: $e')),
          );
        }
      }
    }
  }

  /// FR-52: Buyer Files a Complaint & Freezes Escrow
  Future<void> _handleDisputeOrder(String orderId, String productTitle) async {
    final reasonController = TextEditingController();

    final submitted = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.neutral,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.lg)),
        title: const Row(
          children: [
            Icon(Icons.report_problem_outlined, color: AppColors.tertiary, size: 22),
            SizedBox(width: 8),
            Text('Ajukan Komplain Pesanan', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Jika "$productTitle" cacat tersembunyi, palsu, atau rusak di perjalanan, Anda dapat mengajukan sengketa. Status pesanan akan berubah menjadi DISPUTED dan pencairan dana escrow dibekukan seketika.',
              style: const TextStyle(fontSize: 12, color: AppColors.secondary, height: 1.4),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: reasonController,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Jelaskan Alasan Komplain',
                hintText: 'Contoh: Ada sobekan pada jahitan kerah yang tidak dijelaskan di deskripsi...',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Batal')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.tertiary),
            onPressed: () {
              if (reasonController.text.trim().length >= 3) {
                Navigator.pop(ctx, reasonController.text.trim());
              } else {
                ScaffoldMessenger.of(ctx).showSnackBar(const SnackBar(content: Text('Alasan komplain minimal 3 karakter.')));
              }
            },
            child: const Text('Kirim Komplain & Bekukan Escrow'),
          ),
        ],
      ),
    );

    if (submitted != null && submitted.isNotEmpty && mounted) {
      try {
        final walletOrder = context.read<WalletOrderProvider>();
        await walletOrder.disputeOrder(orderId, submitted);

        await NotificationService.showInstantNotification(
          title: '🛡️ Sengketa Komplain Dibuka',
          body: 'Pesanan #${orderId.substring(0, 8)} kini berstatus DISPUTED. Dana escrow dibekukan dari pencairan otomatis.',
        );

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              backgroundColor: AppColors.statusError,
              content: Text('Komplain berhasil dikirim. Dana escrow otomatis dibekukan dari pencairan.'),
            ),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Gagal mengajukan komplain: $e')),
          );
        }
      }
    }
  }

  /// FR-53: Two-Way C2C Review System (Rating 1-5 + Comment)
  Future<void> _handleReviewOrder(String orderId, String productTitle) async {
    int selectedRating = 5;
    final commentController = TextEditingController();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setRatingState) => AlertDialog(
          backgroundColor: AppColors.neutral,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.lg)),
          title: const Row(
            children: [
              Icon(Icons.star_rounded, color: Colors.amber, size: 24),
              SizedBox(width: 8),
              Text('Beri Ulasan Penjual', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Bagikan testimoni kondisi pakaian preloved "$productTitle" dan pengalaman bertransaksi dengan penjual.',
                style: const TextStyle(fontSize: 12, color: AppColors.secondary, height: 1.4),
              ),
              const SizedBox(height: 16),

              // Star Selector
              Center(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: List.generate(5, (index) {
                    final starIndex = index + 1;
                    return IconButton(
                      icon: Icon(
                        starIndex <= selectedRating ? Icons.star_rounded : Icons.star_outline_rounded,
                        color: Colors.amber,
                        size: 32,
                      ),
                      onPressed: () => setRatingState(() => selectedRating = starIndex),
                    );
                  }),
                ),
              ),
              Center(
                child: Text(
                  '$selectedRating dari 5 Bintang',
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: AppColors.primary),
                ),
              ),
              const SizedBox(height: 14),

              TextField(
                controller: commentController,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Ulasan / Catatan Kondisi',
                  hintText: 'Contoh: Kondisi sangat terawat, packing rapi, dan respon penjual sangat ramah!',
                ),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Nanti Saja')),
            ElevatedButton(
              onPressed: () {
                if (commentController.text.trim().length < 3) {
                  ScaffoldMessenger.of(ctx).showSnackBar(const SnackBar(content: Text('Komentar ulasan minimal 3 karakter.')));
                  return;
                }
                Navigator.pop(ctx, true);
              },
              child: const Text('Kirim Ulasan ⭐'),
            ),
          ],
        ),
      ),
    );

    if (confirmed == true && mounted) {
      try {
        final walletOrder = context.read<WalletOrderProvider>();
        await walletOrder.submitReview(
          orderId: orderId,
          rating: selectedRating,
          comment: commentController.text.trim(),
        );

        await NotificationService.showInstantNotification(
          title: '⭐ Ulasan Berhasil Dikirim!',
          body: 'Terima kasih atas ulasan bintang $selectedRating Anda untuk "$productTitle".',
        );

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              backgroundColor: AppColors.statusSuccess,
              content: Text('Ulasan bintang $selectedRating berhasil dikirim!'),
            ),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Gagal mengirim ulasan: $e')),
          );
        }
      }
    }
  }

  /// Show Packing Proof Image Preview Dialog
  void _showPackingProof(String packingProofUrl, String trackingNumber) {
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: AppColors.neutral,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.lg)),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('BUKTI PENGEMASAN BARANG', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 1.2)),
                  IconButton(icon: const Icon(Icons.close, size: 20), onPressed: () => Navigator.pop(ctx)),
                ],
              ),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(AppRadius.md),
                child: CachedNetworkImage(
                  imageUrl: ApiConstants.resolveImageUrl(packingProofUrl),
                  fit: BoxFit.cover,
                  errorWidget: (_, _, _) => Container(
                    height: 200,
                    color: AppColors.surface,
                    child: const Center(child: Icon(Icons.broken_image, size: 40)),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Text(
                'Label Resi Terverifikasi: $trackingNumber',
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, fontFamily: 'monospace', color: AppColors.primary),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// FR-50: Buyer Confirms Receipt (Only when SHIPPED)
  Future<void> _handleCompleteOrder(String orderId, String productTitle) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.neutral,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.lg)),
        title: const Text('Konfirmasi Penerimaan Barang'),
        content: Text(
          'Apakah Anda sudah menerima "$productTitle" dalam kondisi sesuai deskripsi? Dana escrow akan dicairkan ke penjual dan blok kepemilikan baru akan dicetak ke blockchain.',
        ),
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
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.lg)),
        title: const Text('Batalkan Pesanan Escrow?'),
        content: const Text(
          'Pesanan akan dibatalkan, dana akan otomatis di-refund penuh ke saldo Hearts Pay Anda, dan status barang kembali menjadi tersedia.',
        ),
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
      height: MediaQuery.of(context).size.height * 0.88,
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
        final double shippingCost = (order['shippingCostIdr'] as num?)?.toDouble() ?? 0.0;
        final String? courierName = order['courierName'];
        final String? trackingNumber = order['trackingNumber'];
        final Map<String, dynamic>? address = order['shippingAddress'] as Map<String, dynamic>?;

        final product = order['product'] as Map<String, dynamic>? ?? {};
        final String title = product['title'] ?? 'Preloved Garment';
        final String imageUrl = ApiConstants.resolveImageUrl(product['imageUrl']);

        Color statusColor = AppColors.statusWarning;
        String statusLabel = 'IN ESCROW (DIPROSES PENJUAL)';
        if (status == 'SHIPPED') {
          statusColor = const Color(0xFF1D4ED8); // Blue for Shipped
          statusLabel = 'DALAM PENGIRIMAN (SHIPPED)';
        } else if (status == 'COMPLETED') {
          statusColor = AppColors.statusSuccess;
          statusLabel = 'SELESAI (COMPLETED)';
        } else if (status == 'CANCELLED') {
          statusColor = AppColors.tertiary;
          statusLabel = 'DIBATALKAN & REFUND';
        } else if (status == 'DISPUTED') {
          statusColor = AppColors.statusError;
          statusLabel = 'SENGKETA / KOMPLAIN AKTIF (DISPUTED)';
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
                          'Total: ${CurrencyConverter.format(netPaid)}',
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, fontFamily: 'monospace'),
                        ),
                        if (courierName != null) ...[
                          const SizedBox(height: 2),
                          Text(
                            '$courierName ${shippingCost > 0 ? "(${CurrencyConverter.format(shippingCost)})" : ""}',
                            style: const TextStyle(fontSize: 10, color: AppColors.secondary),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),

              // Bundle & Save badge (FR-58)
              if (order['bundleDiscountIdr'] != null && (order['bundleDiscountIdr'] as num) > 0) ...[
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: AppColors.statusSuccess.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                    border: Border.all(color: AppColors.statusSuccess.withValues(alpha: 0.3)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.loyalty_rounded, size: 12, color: AppColors.statusSuccess),
                      const SizedBox(width: 4),
                      Text(
                        'Bundle & Save: Diskon 10% (-${CurrencyConverter.format((order['bundleDiscountIdr'] as num).toDouble())})',
                        style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: AppColors.statusSuccess),
                      ),
                    ],
                  ),
                ),
              ],

              // Tracking badge & Packing Proof Safeguard (FR-50 & FR-59 & FR-65)
              if (trackingNumber != null && trackingNumber.isNotEmpty) ...[
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: InkWell(
                        onTap: () => _openCourierTracking(order),
                        borderRadius: BorderRadius.circular(AppRadius.sm),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: const Color(0xFFEFF6FF),
                            borderRadius: BorderRadius.circular(AppRadius.sm),
                            border: Border.all(color: const Color(0xFFBFDBFE)),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.local_shipping, size: 14, color: Color(0xFF1D4ED8)),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  'Resi: $trackingNumber',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFF1D4ED8),
                                    fontFamily: 'monospace',
                                    decoration: TextDecoration.underline,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              const SizedBox(width: 4),
                              const Icon(Icons.arrow_forward_ios_rounded, size: 10, color: Color(0xFF1D4ED8)),
                            ],
                          ),
                        ),
                      ),
                    ),
                    if (order['packingProofUrl'] != null && order['packingProofUrl'].toString().isNotEmpty) ...[
                      const SizedBox(width: 6),
                      InkWell(
                        onTap: () => _showPackingProof(order['packingProofUrl'], trackingNumber),
                        borderRadius: BorderRadius.circular(AppRadius.sm),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                          decoration: BoxDecoration(
                            color: AppColors.surface,
                            borderRadius: BorderRadius.circular(AppRadius.sm),
                            border: Border.all(color: AppColors.border),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.inventory_2_outlined, size: 13, color: AppColors.primary),
                              SizedBox(width: 4),
                              Text('Bukti Pengepakan', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: AppColors.primary)),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ],

              // Auto-Release Escrow Timer (FR-65)
              if (status == 'SHIPPED') ...[
                () {
                  final DateTime shippedDate = DateTime.tryParse(order['shippedAt']?.toString() ?? '') ??
                      DateTime.tryParse(order['createdAt']?.toString() ?? '') ??
                      DateTime.now();
                  final autoReleaseDeadline = shippedDate.add(const Duration(hours: 48));
                  final remaining = autoReleaseDeadline.difference(DateTime.now());
                  final timerText = remaining.isNegative
                      ? 'Masa tunggu 48 jam berakhir. Dana otomatis siap dicairkan ke penjual.'
                      : 'Dana otomatis dicairkan ke penjual dalam ${remaining.inHours} jam ${remaining.inMinutes.remainder(60)} menit jika tidak ada komplain.';

                  return Column(
                    children: [
                      const SizedBox(height: 8),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFEF3C7),
                          borderRadius: BorderRadius.circular(AppRadius.sm),
                          border: Border.all(color: const Color(0xFFFDE68A)),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.timer_outlined, size: 15, color: Color(0xFFB45309)),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'AUTO-RELEASE ESCROW 48 JAM',
                                    style: TextStyle(
                                      fontSize: 9,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: 0.8,
                                      color: Color(0xFFB45309),
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    timerText,
                                    style: const TextStyle(fontSize: 10, color: Color(0xFF78350F), height: 1.2),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  );
                }(),
              ],

              // Dispute banner if status is DISPUTED (FR-52)
              if (status == 'DISPUTED') ...[
                const SizedBox(height: 8),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.statusError.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                    border: Border.all(color: AppColors.statusError.withValues(alpha: 0.3)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          Icon(Icons.shield_outlined, size: 14, color: AppColors.statusError),
                          SizedBox(width: 6),
                          Text(
                            'ESCROW DIBEKUKAN DARI PENCAIRAN',
                            style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: AppColors.statusError, letterSpacing: 0.8),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Alasan Komplain: "${order['disputeReason'] ?? 'Menunggu mediasi penjual/pembeli'}"',
                        style: const TextStyle(fontSize: 11, color: AppColors.primary, height: 1.3),
                      ),
                    ],
                  ),
                ),
              ],

              // Address snapshot if available
              if (address != null && !isBuyer) ...[
                const SizedBox(height: 6),
                Text(
                  'Tujuan: ${address['recipientName']} • ${address['districtName']}, ${address['regencyName']}',
                  style: const TextStyle(fontSize: 10, color: AppColors.secondary),
                ),
              ],

              const SizedBox(height: 10),

              // ACTIONS: BUYER VIEW
              if (isBuyer) ...[
                if (status == 'PAID_IN_ESCROW') ...[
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
                      const Expanded(
                        child: Padding(
                          padding: EdgeInsets.symmetric(horizontal: 4),
                          child: Text(
                            'Menunggu penjual kirim & input nomor resi.',
                            style: TextStyle(fontSize: 10, color: AppColors.secondary, fontStyle: FontStyle.italic),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],

                if (status == 'SHIPPED') ...[
                  Row(
                    children: [
                      Expanded(
                        flex: 4,
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(double.infinity, 38),
                            side: const BorderSide(color: AppColors.tertiary),
                            foregroundColor: AppColors.tertiary,
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                          ),
                          onPressed: () => _handleDisputeOrder(orderId, title),
                          icon: const Icon(Icons.report_problem_outlined, size: 14),
                          label: const Text('Ajukan Komplain', style: TextStyle(fontSize: 11)),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        flex: 6,
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            minimumSize: const Size(double.infinity, 38),
                            backgroundColor: AppColors.statusSuccess,
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                          ),
                          onPressed: () => _handleCompleteOrder(orderId, title),
                          icon: const Icon(Icons.check_circle_outline, size: 16),
                          label: const Text('Konfirmasi Diterima', style: TextStyle(fontSize: 11)),
                        ),
                      ),
                    ],
                  ),
                ],

                if (status == 'DISPUTED') ...[
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: AppColors.neutral,
                      borderRadius: BorderRadius.circular(AppRadius.sm),
                    ),
                    child: const Text(
                      'Pusat Resolusi sedang menangani komplain Anda. Dana aman di Escrow.',
                      style: TextStyle(fontSize: 10, color: AppColors.secondary),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ],

                if (status == 'COMPLETED') ...[
                  // Review badge or Review button (FR-53)
                  if (order['review'] == null) ...[
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        minimumSize: const Size(double.infinity, 36),
                        backgroundColor: Colors.amber.shade800,
                        foregroundColor: Colors.white,
                      ),
                      onPressed: () => _handleReviewOrder(orderId, title),
                      icon: const Icon(Icons.star_rounded, size: 16),
                      label: const Text('Beri Ulasan Penjual ⭐', style: TextStyle(fontSize: 12)),
                    ),
                    const SizedBox(height: 8),
                  ] else ...[
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: Colors.amber.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(AppRadius.sm),
                        border: Border.all(color: Colors.amber.withValues(alpha: 0.3)),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.star_rounded, size: 16, color: Colors.amber),
                          const SizedBox(width: 4),
                          Text(
                            '${order['review']['rating']}/5',
                            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.primary),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              '"${order['review']['comment']}"',
                              style: const TextStyle(fontSize: 11, fontStyle: FontStyle.italic, color: AppColors.secondary),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],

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

              // ACTIONS: SELLER VIEW
              if (!isBuyer) ...[
                if (status == 'PAID_IN_ESCROW') ...[
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      minimumSize: const Size(double.infinity, 38),
                      backgroundColor: AppColors.primary,
                    ),
                    onPressed: () => _handleShipOrder(orderId, title),
                    icon: const Icon(Icons.inventory_2_outlined, size: 16),
                    label: const Text('Bukti Packing & Input Resi', style: TextStyle(fontSize: 12)),
                  ),
                ],

                if (status == 'SHIPPED') ...[
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(double.infinity, 38),
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            side: const BorderSide(color: Color(0xFF1D4ED8)),
                            foregroundColor: const Color(0xFF1D4ED8),
                          ),
                          onPressed: () => _openCourierTracking(order),
                          icon: const Icon(Icons.local_shipping_outlined, size: 15),
                          label: const Text('Lacak Pengiriman', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(double.infinity, 38),
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            side: const BorderSide(color: AppColors.border),
                            foregroundColor: AppColors.primary,
                          ),
                          onPressed: () {
                            final proof = order['packingProofUrl']?.toString();
                            if (proof != null && proof.isNotEmpty) {
                              _showPackingProof(proof, trackingNumber ?? '');
                            } else {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(content: Text('Foto bukti packing tidak tersedia.')),
                              );
                            }
                          },
                          icon: const Icon(Icons.inventory_2_outlined, size: 15),
                          label: const Text('Bukti Pengepakan', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
                        ),
                      ),
                    ],
                  ),
                ],

                if (status == 'DISPUTED') ...[
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: AppColors.statusError.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(AppRadius.sm),
                    ),
                    child: const Text(
                      'Komplain sedang aktif. Hubungi pembeli via Chat C2C untuk mencapai kesepakatan damai.',
                      style: TextStyle(fontSize: 10, color: AppColors.statusError, fontWeight: FontWeight.w600),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ],

                if (status == 'COMPLETED') ...[
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: AppColors.statusSuccess.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(AppRadius.sm),
                    ),
                    child: Text(
                      'Pencairan Escrow Selesai: ${CurrencyConverter.format(amount + shippingCost)} masuk ke saldo Anda.',
                      style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: AppColors.statusSuccess),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ],
              ],
            ],
          ),
        );
      },
    );
  }
}
