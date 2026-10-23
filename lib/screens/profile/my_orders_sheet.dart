import 'dart:io';
import 'dart:math';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../../core/constants/api_constants.dart';
import '../../core/services/notification_service.dart';
import '../../core/services/api_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/currency_converter.dart';
import '../../core/utils/image_compress_util.dart';
import '../../core/utils/map_utils.dart';
import '../../providers/auth_provider.dart';
import '../../providers/wallet_order_provider.dart';
import '../catalog/product_detail_screen.dart';
import 'courier_tracking_sheet.dart';
import 'relist_dialog.dart';
import 'public_profile_screen.dart';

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
                              SizedBox(
                                width: double.infinity,
                                child: OutlinedButton.icon(
                                  style: OutlinedButton.styleFrom(minimumSize: const Size(0, 42)),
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
                                  icon: const Icon(Icons.camera_alt, size: 16),
                                  label: const Text('Ambil foto dengan kamera'),
                                ),
                              ),
                          const SizedBox(height: 6),
                        ],
                      ),
                    ),

                  const SizedBox(height: 16),
                  const Text(
                    'Nomor Resi',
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
              content: Text('Komplain terkirim. Dana escrow dibekukan.'),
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

    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setRatingState) => SafeArea(
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(20, 12, 20, MediaQuery.of(ctx).viewInsets.bottom + 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(Icons.star_rounded, color: Colors.amber, size: 24),
                    SizedBox(width: 8),
                    Text('Beri Ulasan Penjual', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                  ],
                ),
                const SizedBox(height: 14),
                Text(
                  'Bagikan testimoni kondisi pakaian preloved "$productTitle" dan pengalaman bertransaksi dengan penjual.',
                  style: const TextStyle(fontSize: 12, color: AppColors.secondary, height: 1.4),
                ),
                const SizedBox(height: 16),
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
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(child: OutlinedButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Nanti Saja'))),
                    const SizedBox(width: 8),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () {
                          if (commentController.text.trim().length < 3) {
                            ScaffoldMessenger.of(ctx).showSnackBar(const SnackBar(content: Text('Komentar ulasan minimal 3 karakter.')));
                            return;
                          }
                          Navigator.pop(ctx, true);
                        },
                        child: const Text('Kirim Ulasan ⭐'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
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
                  const Text('Bukti Pengemasan', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 1.2)),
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
              content: Text('Pesanan selesai. Sertifikat blockchain baru diterbitkan.'),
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

  Future<void> _showSellerCodQr(Map<String, dynamic> order) async {
    try {
    final qr = await context.read<WalletOrderProvider>().getCodPaymentQr(order['id'].toString());
    final token = qr['paymentToken']?.toString();
    if (token == null || token.isEmpty || !mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Text('QR pembayaran internal', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          Text('Total ${CurrencyConverter.format((qr['amountIdr'] as num?)?.toDouble() ?? 0)} · berlaku untuk order ini · demo internal, bukan QRIS bank.', textAlign: TextAlign.center, style: const TextStyle(fontSize: 12, color: AppColors.secondary)),
          const SizedBox(height: 14),
          QrImageView(data: token, size: 220),
          SelectableText(token, textAlign: TextAlign.center, style: const TextStyle(fontFamily: 'monospace', fontSize: 11)),
          const SizedBox(height: 16),
          const Text('Buyer memindai QR ini dari perangkatnya untuk mengotorisasi dana held.', textAlign: TextAlign.center, style: TextStyle(fontSize: 11, color: AppColors.secondary)),
        ]),
      )),
    );
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error.toString())));
    }
  }

  Future<void> _scanCodQr(Map<String, dynamic> order) async {
    final controller = TextEditingController();
    final token = await showModalBottomSheet<String>(context: context, isScrollControlled: true, showDragHandle: true, builder: (ctx) => SafeArea(child: Padding(
      padding: EdgeInsets.fromLTRB(20, 12, 20, MediaQuery.of(ctx).viewInsets.bottom + 20),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        const Text('Pindai QR pembayaran', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
        const Text('Demo: masukkan token dari QR seller. Token sekali pakai, berlaku 5 menit.', style: TextStyle(fontSize: 11)),
        TextField(controller: controller, decoration: const InputDecoration(labelText: 'Token QR'), autocorrect: false),
        ElevatedButton(onPressed: () => Navigator.pop(ctx, controller.text.trim()), child: const Text('Verifikasi pembayaran')),
      ]),
    )));
    if (token == null || !mounted) return;
    try {
      await context.read<WalletOrderProvider>().scanCodPayment(order['id'].toString(), token);
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Dana hold ditandai dibayar. Seller dapat menyerahkan barang.')));
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error.toString())));
    }
  }

  Future<void> _uploadCodProof(Map<String, dynamic> order) async {
    final picked = await ImagePicker().pickImage(source: ImageSource.camera);
    if (picked == null || !mounted) return;
    try {
      final image = await ImageCompressUtil.compressImage(File(picked.path));
      await context.read<WalletOrderProvider>().uploadCodProof(order['id'].toString(), image);
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Bukti COD terkirim. Menunggu konfirmasi seller.')));
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error.toString())));
    }
  }

  Future<void> _uploadDeliveredProof(Map<String, dynamic> order) async {
    final picked = await ImagePicker().pickImage(source: ImageSource.camera);
    if (picked == null || !mounted) return;
    try {
      final file = await ImageCompressUtil.compressImage(File(picked.path));
      await context.read<WalletOrderProvider>().uploadDeliveredProof(order['id'].toString(), file);
      await NotificationService.showInstantNotification(title: 'Bukti penerimaan tersimpan', body: 'Dana tetap di escrow selama masa komplain 48 jam.');
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Bukti penerimaan tersimpan. Masa komplain 48 jam dimulai.')));
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error.toString())));
    }
  }

  Future<void> _scanCodToken(Map<String, dynamic> order) async {
    final token = await Navigator.push<String>(context, MaterialPageRoute(builder: (_) => const _CodQrScannerScreen()));
    if (token == null || token.isEmpty || !mounted) return;
    try {
      await context.read<WalletOrderProvider>().scanCodPayment(order['id'].toString(), token);
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Dana hold ditandai dibayar untuk COD.')));
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error.toString())));
    }
  }

  Future<void> _proposeCodMeetup(Map<String, dynamic> order) async {
    final spots = await ApiService.get(ApiConstants.safeCodSpots) as Map<String, dynamic>?;
    final list = spots?['spots'];
    if (!mounted || list is! List || list.isEmpty) return;
    final selected = await showModalBottomSheet<Map<String, dynamic>>(context: context, showDragHandle: true, builder: (ctx) => ListView(shrinkWrap: true, children: [
      const ListTile(title: Text('Pilih Safe COD Spot')),
      for (final value in list) ListTile(title: Text(value['name'].toString()), subtitle: Text(value['address'].toString()), onTap: () => Navigator.pop(ctx, Map<String, dynamic>.from(value as Map))),
    ]));
    if (selected == null || !mounted) return;
    final now = DateTime.now().add(const Duration(hours: 24));
    try {
      await ApiService.post('${ApiConstants.orders}/${order['id']}/cod/meetup', body: {'codSpotId': selected['id'], 'scheduledAt': now.toUtc().toIso8601String()});
      await context.read<WalletOrderProvider>().loadOrders();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Usulan Safe COD dikirim ke chat system.')));
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error.toString())));
    }
  }

  Future<void> _handleCancelOrder(String orderId, {bool isCod = false}) async {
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

        await walletOrder.cancelOrder(orderId, isCod: isCod);
        await auth.initAuth();

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Pesanan dibatalkan. Dana dikembalikan ke Hearts Pay.')),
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
       padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.md),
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
                'Pesanan & Transaksi',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, letterSpacing: 1.5, fontFamily: 'PlayfairDisplay'),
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
       separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.md),
      itemBuilder: (context, index) {
        final order = orders[index];
        final String orderId = order['id'] ?? '';
        final String status = order['status'] ?? 'PAID_IN_ESCROW';
        final bool isCod = order['fulfillmentMethod'] == 'COD';
        final double amount = (order['amountIdr'] as num?)?.toDouble() ?? 0.0;
        final double netPaid = (order['netPaidIdr'] as num?)?.toDouble() ?? amount;
        final double shippingCost = (order['shippingCostIdr'] as num?)?.toDouble() ?? 0.0;
        final String? courierName = order['courierName'];
        final String? trackingNumber = order['trackingNumber'];
        final Map<String, dynamic>? address = asStringMapOrNull(order['shippingAddress']);

        final product = asStringMapOrNull(order['product']) ?? {};
        final String title = product['title'] ?? 'Preloved Garment';
        final String imageUrl = ApiConstants.resolveImageUrl(product['imageUrl']);

        Color statusColor = AppColors.statusWarning;
        String statusLabel = 'IN ESCROW (DIPROSES PENJUAL)';
        if (status == 'COD_PAID') {
          statusColor = const Color(0xFF1D4ED8);
          statusLabel = 'COD DIBAYAR · MENUNGGU BUKTI';
        } else if (status == 'COD_PROOF_UPLOADED') {
          statusColor = AppColors.statusWarning;
          statusLabel = 'BUKTI COD · MENUNGGU KONFIRMASI';
        } else if (status == 'SHIPPED') {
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
           padding: const EdgeInsets.all(AppSpacing.md),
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
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: () {
                    final person = isBuyer ? asStringMapOrNull(order['seller']) : asStringMapOrNull(order['buyer']);
                    final userId = person?['id']?.toString();
                    if (userId != null) {
                      Navigator.push(context, MaterialPageRoute(builder: (_) => PublicProfileScreen(userId: userId)));
                    }
                  },
                  icon: const Icon(Icons.person_outline, size: 15),
                  label: Text(isBuyer ? 'Profil penjual' : 'Profil pembeli', style: const TextStyle(fontSize: 11)),
                ),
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
              if (status == 'SHIPPED' || status == 'DELIVERED_PENDING_CONFIRMATION') ...[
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
                if (isCod && status == 'PAID_IN_ESCROW') ...[
                  Text('Safe COD: ${order['codSpot']?['name'] ?? 'Titik temu disepakati lewat chat'} · batas 3 hari', style: const TextStyle(fontSize: 11, color: AppColors.secondary)),
                  const SizedBox(height: 6),
                  if (order['codMeetupStatus'] == 'ACCEPTED')
                    Text('Titik dan waktu disetujui · ${order['codMeetupAt'] ?? ''}', style: const TextStyle(fontSize: 11, color: AppColors.statusSuccess)),
                  if (order['codMeetupStatus'] != 'ACCEPTED')
                    OutlinedButton.icon(onPressed: () => _proposeCodMeetup(order), icon: const Icon(Icons.place_outlined), label: const Text('Usulkan Safe COD & waktu temu')),
                  if (order['codMeetupStatus'] == 'PROPOSED')
                    TextButton(onPressed: () async {
                      try {
                        await ApiService.post('${ApiConstants.orders}/$orderId/cod/meetup/accept');
                        await context.read<WalletOrderProvider>().loadOrders();
                      } catch (error) {
                        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error.toString())));
                      }
                    }, child: const Text('Setujui usulan titik & waktu')),
                  if (order['codMeetupStatus'] == 'ACCEPTED')
                    ElevatedButton.icon(onPressed: () => _uploadCodProof(order), icon: const Icon(Icons.camera_alt_outlined), label: const Text('Foto barang + buyer dari kamera')),
                  const SizedBox(height: 6),
                  OutlinedButton(onPressed: () => _handleCancelOrder(orderId, isCod: true), child: const Text('Batalkan COD & kembalikan dana')),
                ],
                if (isCod && status == 'COD_PAID' && order['codMeetupStatus'] == 'ACCEPTED')
                  ElevatedButton.icon(onPressed: () => _uploadCodProof(order), icon: const Icon(Icons.camera_alt_outlined), label: const Text('Foto barang + buyer dari kamera')),
                if (!isCod && status == 'SHIPPED')
                  ElevatedButton.icon(onPressed: () => _uploadDeliveredProof(order), icon: const Icon(Icons.camera_alt_outlined), label: const Text('Foto barang diterima')),
                if (isCod && status == 'COD_PROOF_UPLOADED')
                  const Text('Foto diterima. Menunggu konfirmasi seller atau system.', style: TextStyle(fontSize: 11, color: AppColors.secondary)),
                if (status == 'PAID_IN_ESCROW' && !isCod) ...[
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

                if (status == 'SHIPPED' || status == 'DELIVERED_PENDING_CONFIRMATION') ...[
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
                if (isCod && status == 'PAID_IN_ESCROW')
                  ElevatedButton.icon(onPressed: () => _showSellerCodQr(order), icon: const Icon(Icons.qr_code_2), label: const Text('Tampilkan QR pembayaran')),
                if (isCod && status == 'PAID_IN_ESCROW')
                  ElevatedButton.icon(onPressed: () => _scanCodQr(order), icon: const Icon(Icons.qr_code_scanner), label: const Text('Pindai QR seller')),
                if (isCod && status == 'COD_PAID')
                  const Text('Pembayaran dikonfirmasi buyer. Serahkan barang, lalu tunggu foto bukti buyer.', style: TextStyle(fontSize: 11, color: AppColors.secondary)),
                if (isCod && status == 'COD_PROOF_UPLOADED')
                  ElevatedButton.icon(onPressed: () async { await context.read<WalletOrderProvider>().confirmCod(orderId); }, icon: const Icon(Icons.verified_outlined), label: const Text('Konfirmasi COD & cairkan dana')),
                if (isCod && status == 'PAID_IN_ESCROW' && order['codMeetupStatus'] == 'PROPOSED')
                  TextButton(onPressed: () async {
                    try {
                      await ApiService.post('${ApiConstants.orders}/$orderId/cod/meetup/accept');
                      await context.read<WalletOrderProvider>().loadOrders();
                    } catch (error) {
                      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error.toString())));
                    }
                  }, child: const Text('Setujui usulan titik & waktu COD')),
                if (!isCod && status == 'PAID_IN_ESCROW' && order['sellerAcceptedAt'] == null)
                  ElevatedButton.icon(onPressed: () async {
                    try {
                      await context.read<WalletOrderProvider>().acceptDeliveryOrder(orderId);
                      await NotificationService.showInstantNotification(title: 'Pesanan diterima seller', body: 'Pesanan "$title" diterima dan wajib dikirim dalam 3 hari.');
                      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Pesanan diterima. Kirim paket dalam 3 hari.')));
                    } catch (error) {
                      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error.toString())));
                    }
                  }, icon: const Icon(Icons.check_circle_outline), label: const Text('Terima pesanan')),
                if (isCod && status == 'PAID_IN_ESCROW')
                  TextButton.icon(onPressed: () async {
                    try {
                      await context.read<WalletOrderProvider>().reportCodNoShow(orderId);
                      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Laporan dikirim ke admin. Dana tetap ditahan sampai ditinjau.')));
                    } catch (error) {
                      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error.toString())));
                    }
                  }, icon: const Icon(Icons.report_gmailerrorred_outlined), label: const Text('Laporkan buyer tidak hadir')),
                if (!isCod && status == 'PAID_IN_ESCROW' && order['sellerAcceptedAt'] != null) ...[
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

class _CodQrScannerScreen extends StatefulWidget {
  const _CodQrScannerScreen();

  @override
  State<_CodQrScannerScreen> createState() => _CodQrScannerScreenState();
}

class _CodQrScannerScreenState extends State<_CodQrScannerScreen> {
  bool _handled = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Scan QR COD')),
      body: MobileScanner(
        onDetect: (capture) {
          if (_handled) return;
          final value = capture.barcodes.isEmpty ? null : capture.barcodes.first.rawValue;
          if (value == null || value.isEmpty) return;
          _handled = true;
          Navigator.pop(context, value);
        },
      ),
    );
  }
}
