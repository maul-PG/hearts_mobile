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
import '../../core/theme/app_theme.dart';
import '../../core/utils/currency_converter.dart';
import '../../core/utils/image_compress_util.dart';
import '../../core/utils/map_utils.dart';
import '../../providers/auth_provider.dart';
import '../../providers/wallet_order_provider.dart';
import '../../widgets/order_card.dart';
import 'courier_tracking_sheet.dart';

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
          title: 'Pesanan Telah Dikirim!',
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
        content: SingleChildScrollView(
          child: Column(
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
        ),
        actions: [
          Row(
            children: [
              Expanded(
                child: TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Batal'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.tertiary,
                    minimumSize: const Size.fromHeight(42),
                  ),
                  onPressed: () {
                    if (reasonController.text.trim().length >= 3) {
                      Navigator.pop(ctx, reasonController.text.trim());
                    } else {
                      ScaffoldMessenger.of(ctx).showSnackBar(const SnackBar(content: Text('Alasan komplain minimal 3 karakter.')));
                    }
                  },
                  child: const Text(
                    'Kirim Komplain & Bekukan Escrow',
                    style: TextStyle(fontSize: 11),
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );

    if (submitted != null && submitted.isNotEmpty && mounted) {
      try {
        final walletOrder = context.read<WalletOrderProvider>();
        await walletOrder.disputeOrder(orderId, submitted);

        await NotificationService.showInstantNotification(
          title: 'Sengketa Komplain Dibuka',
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
                        child: const Text('Kirim Ulasan'),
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
          title: 'Ulasan Berhasil Dikirim!',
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
          Row(
            children: [
              Expanded(
                child: TextButton(
                  onPressed: () => Navigator.pop(ctx, false),
                  child: const Text('Batal'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.statusSuccess,
                    minimumSize: const Size.fromHeight(42),
                  ),
                  onPressed: () => Navigator.pop(ctx, true),
                  child: const Text(
                    'Ya, Konfirmasi & Cairkan',
                    style: TextStyle(fontSize: 11),
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );

    if (confirm == true && mounted) {
      try {
        final walletOrder = context.read<WalletOrderProvider>();
        final auth = context.read<AuthProvider>();

        final res = await walletOrder.completeOrder(orderId);
        await auth.refreshProfile();

        final blockIndex = res['newBlock']?['blockIndex'] ?? 1;

        await NotificationService.showInstantNotification(
          title: 'Blockchain Block #$blockIndex Dicetak!',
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
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Text('QR pembayaran internal', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            Text('Total ${CurrencyConverter.format((qr['amountIdr'] as num?)?.toDouble() ?? 0)} · berlaku untuk order ini · demo internal, bukan QRIS bank.', textAlign: TextAlign.center, style: const TextStyle(fontSize: 12, color: AppColors.secondary)),
            const SizedBox(height: 14),
            QrImageView(data: token, size: min(220.0, MediaQuery.of(ctx).size.width * 0.6)),
            SelectableText(token, textAlign: TextAlign.center, style: const TextStyle(fontFamily: 'monospace', fontSize: 11)),
            const SizedBox(height: 16),
            const Text('Buyer memindai QR ini dari perangkatnya untuk mengotorisasi dana held.', textAlign: TextAlign.center, style: TextStyle(fontSize: 11, color: AppColors.secondary)),
          ]),
        ),
      ),
    );
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error.toString())));
    }
  }

  Future<void> _scanCodQr(Map<String, dynamic> order) async {
    final scanned = await Navigator.push<String>(context, MaterialPageRoute(builder: (_) => const _CodQrScannerScreen()));
    if (!mounted) return;
    var token = scanned;
    if (token == null || token.isEmpty) {
      final controller = TextEditingController();
      token = await showModalBottomSheet<String>(context: context, isScrollControlled: true, showDragHandle: true, builder: (ctx) => SafeArea(child: Padding(
        padding: EdgeInsets.fromLTRB(20, 12, 20, MediaQuery.of(ctx).viewInsets.bottom + 20),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Text('Pindai QR pembayaran', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
          const Text('Kamera tidak tersedia? Masukkan token dari QR seller secara manual. Token sekali pakai, berlaku 5 menit.', style: TextStyle(fontSize: 11)),
          TextField(controller: controller, decoration: const InputDecoration(labelText: 'Token QR'), autocorrect: false),
          ElevatedButton(onPressed: () => Navigator.pop(ctx, controller.text.trim()), child: const Text('Verifikasi pembayaran')),
        ]),
      )));
    }
    if (token == null || token.isEmpty || !mounted) return;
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
    final walletOrder = context.read<WalletOrderProvider>();
    try {
      final image = await ImageCompressUtil.compressImage(File(picked.path));
      await walletOrder.uploadCodProof(order['id'].toString(), image);
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Bukti COD terkirim. Menunggu konfirmasi seller.')));
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error.toString())));
    }
  }

  Future<void> _uploadDeliveredProof(Map<String, dynamic> order) async {
    final picked = await ImagePicker().pickImage(source: ImageSource.camera);
    if (picked == null || !mounted) return;
    final walletOrder = context.read<WalletOrderProvider>();
    try {
      final file = await ImageCompressUtil.compressImage(File(picked.path));
      await walletOrder.uploadDeliveredProof(order['id'].toString(), file);
      await NotificationService.showInstantNotification(title: 'Bukti penerimaan tersimpan', body: 'Dana tetap di escrow selama masa komplain 48 jam.');
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Bukti penerimaan tersimpan. Masa komplain 48 jam dimulai.')));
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
          Row(
            children: [
              Expanded(
                child: TextButton(
                  onPressed: () => Navigator.pop(ctx, false),
                  child: const Text('Kembali'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.tertiary,
                    minimumSize: const Size.fromHeight(42),
                  ),
                  onPressed: () => Navigator.pop(ctx, true),
                  child: const Text(
                    'Batalkan & Refund',
                    style: TextStyle(fontSize: 11),
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );

    if (confirm == true && mounted) {
      try {
        final walletOrder = context.read<WalletOrderProvider>();
        final auth = context.read<AuthProvider>();

        await walletOrder.cancelOrder(orderId, isCod: isCod);
        await auth.refreshProfile();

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
        final String title =
            asStringMapOrNull(order['product'])?['title'] ?? 'Preloved Garment';
        return OrderCard(
          order: order,
          isBuyer: isBuyer,
          onOpenTracking: () => _openCourierTracking(order),
          onShowPackingProof: _showPackingProof,
          onDispute: () => _handleDisputeOrder(orderId, title),
          onComplete: () => _handleCompleteOrder(orderId, title),
          onReview: () => _handleReviewOrder(orderId, title),
          onUploadCodProof: () => _uploadCodProof(order),
          onUploadDeliveredProof: () => _uploadDeliveredProof(order),
          onCancel: ({bool isCod = false}) =>
              _handleCancelOrder(orderId, isCod: isCod),
          onSellerCodQr: () => _showSellerCodQr(order),
          onScanCodQr: () => _scanCodQr(order),
          onShip: () => _handleShipOrder(orderId, title),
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
