import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../core/constants/api_constants.dart';
import '../core/services/notification_service.dart';
import '../core/theme/app_theme.dart';
import '../core/utils/currency_converter.dart';
import '../core/utils/map_utils.dart';
import '../providers/wallet_order_provider.dart';
import '../screens/catalog/product_detail_screen.dart';
import '../screens/profile/relist_dialog.dart';
import 'countdown_text.dart';

class OrderCard extends StatelessWidget {
  const OrderCard({
    super.key,
    required this.order,
    required this.isBuyer,
    required this.onOpenTracking,
    required this.onShowPackingProof,
    required this.onDispute,
    required this.onComplete,
    required this.onReview,
    required this.onUploadCodProof,
    required this.onUploadDeliveredProof,
    required this.onCancel,
    required this.onSellerCodQr,
    required this.onScanCodQr,
    required this.onShip,
  });

  final Map<String, dynamic> order;
  final bool isBuyer;
  final VoidCallback onOpenTracking;
  final void Function(String packingProofUrl, String trackingNumber)
      onShowPackingProof;
  final VoidCallback onDispute;
  final VoidCallback onComplete;
  final VoidCallback onReview;
  final VoidCallback onUploadCodProof;
  final VoidCallback onUploadDeliveredProof;
  final void Function({bool isCod}) onCancel;
  final VoidCallback onSellerCodQr;
  final VoidCallback onScanCodQr;
  final VoidCallback onShip;

  @override
  Widget build(BuildContext context) {
    final String orderId = order['id'] ?? '';
    final String status = order['status'] ?? 'PAID_IN_ESCROW';
    final bool isCod = order['fulfillmentMethod'] == 'COD';
    final double amount = (order['amountIdr'] as num?)?.toDouble() ?? 0.0;
    final double netPaid =
        (order['netPaidIdr'] as num?)?.toDouble() ?? amount;
    final double shippingCost =
        (order['shippingCostIdr'] as num?)?.toDouble() ?? 0.0;
    final String? courierName = order['courierName'];
    final String? trackingNumber = order['trackingNumber'];
    final DateTime? deliveredDate =
        DateTime.tryParse(order['deliveredAt']?.toString() ?? '')?.toLocal();
    final DateTime? autoReleaseDeadline =
        deliveredDate?.add(const Duration(hours: 48));
    final DateTime? codMeetupAt =
        DateTime.tryParse(order['codMeetupAt']?.toString() ?? '')?.toLocal();
    final String codMeetupLabel = codMeetupAt != null
        ? DateFormat('dd MMM yyyy, HH:mm').format(codMeetupAt)
        : 'waktu menunggu konfirmasi';
    final Map<String, dynamic>? address =
        asStringMapOrNull(order['shippingAddress']);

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
      statusColor = const Color(0xFF1D4ED8);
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
                padding:
                    const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                ),
                child: Text(
                  statusLabel,
                  style: TextStyle(
                    fontSize: 9,
                    fontWeight: FontWeight.w700,
                    color: statusColor,
                  ),
                ),
              ),
              Text(
                '#${orderId.substring(0, 8)}',
                style: const TextStyle(
                  fontSize: 10,
                  fontFamily: 'monospace',
                  color: AppColors.secondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          InkWell(
            borderRadius: BorderRadius.circular(AppRadius.sm),
            onTap: () {
              final productId = product['id']?.toString();
              if (productId == null || productId.isEmpty) return;
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => ProductDetailScreen(product: product),
                ),
              );
            },
            child: Row(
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
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Total: ${CurrencyConverter.format(netPaid)}',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        fontFamily: 'monospace',
                      ),
                    ),
                    if (courierName != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        '$courierName ${shippingCost > 0 ? "(${CurrencyConverter.format(shippingCost)})" : ""}',
                        style: const TextStyle(
                          fontSize: 10,
                          color: AppColors.secondary,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          ),

          // Bundle & Save badge (FR-58)
          if (order['bundleDiscountIdr'] != null &&
              (order['bundleDiscountIdr'] as num) > 0) ...[
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: AppColors.statusSuccess.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(AppRadius.sm),
                border: Border.all(
                  color: AppColors.statusSuccess.withValues(alpha: 0.3),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.loyalty_rounded,
                    size: 12,
                    color: AppColors.statusSuccess,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    'Bundle & Save: Diskon 10% (-${CurrencyConverter.format((order['bundleDiscountIdr'] as num).toDouble())})',
                    style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: AppColors.statusSuccess,
                    ),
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
                    onTap: onOpenTracking,
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFEFF6FF),
                        borderRadius: BorderRadius.circular(AppRadius.sm),
                        border: Border.all(color: const Color(0xFFBFDBFE)),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.local_shipping,
                            size: 14,
                            color: Color(0xFF1D4ED8),
                          ),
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
                          const Icon(
                            Icons.arrow_forward_ios_rounded,
                            size: 10,
                            color: Color(0xFF1D4ED8),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                if (order['packingProofUrl'] != null &&
                    order['packingProofUrl'].toString().isNotEmpty) ...[
                  const SizedBox(width: 6),
                  InkWell(
                    onTap: () => onShowPackingProof(
                      order['packingProofUrl'],
                      trackingNumber,
                    ),
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(AppRadius.sm),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.inventory_2_outlined,
                            size: 13,
                            color: AppColors.primary,
                          ),
                          SizedBox(width: 4),
                          Text(
                            'Bukti Pengepakan',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              color: AppColors.primary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ],

          // Auto-Release Escrow Timer (48 jam dihitung dari deliveredAt)
          if (status == 'SHIPPED' ||
              (status == 'DELIVERED_PENDING_CONFIRMATION' &&
                  autoReleaseDeadline != null)) ...[
            Column(
              children: [
                const SizedBox(height: 8),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEF3C7),
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                    border: Border.all(color: const Color(0xFFFDE68A)),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.timer_outlined,
                        size: 15,
                        color: Color(0xFFB45309),
                      ),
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
                            if (status == 'DELIVERED_PENDING_CONFIRMATION' &&
                                autoReleaseDeadline != null)
                              Wrap(
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  const Text(
                                    'Dana otomatis dicairkan ke penjual dalam ',
                                    style: TextStyle(
                                      fontSize: 10,
                                      color: Color(0xFF78350F),
                                      height: 1.2,
                                    ),
                                  ),
                                  CountdownText(
                                    targetUtc: autoReleaseDeadline.toUtc(),
                                    nowProvider: () => DateTime.now().toUtc(),
                                    completedText: 'batas waktu tercapai',
                                    style: const TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w700,
                                      fontFamily: 'monospace',
                                      color: Color(0xFFB45309),
                                    ),
                                  ),
                                  const Text(
                                    ' jika tidak ada komplain.',
                                    style: TextStyle(
                                      fontSize: 10,
                                      color: Color(0xFF78350F),
                                      height: 1.2,
                                    ),
                                  ),
                                ],
                              )
                            else
                              const Text(
                                'Dana otomatis dicairkan ke penjual 48 jam setelah paket dikonfirmasi diterima.',
                                style: TextStyle(
                                  fontSize: 10,
                                  color: Color(0xFF78350F),
                                  height: 1.2,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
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
                border: Border.all(
                  color: AppColors.statusError.withValues(alpha: 0.3),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    children: [
                      Icon(
                        Icons.shield_outlined,
                        size: 14,
                        color: AppColors.statusError,
                      ),
                      SizedBox(width: 6),
                      Text(
                        'ESCROW DIBEKUKAN DARI PENCAIRAN',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: AppColors.statusError,
                          letterSpacing: 0.8,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Alasan Komplain: "${order['disputeReason'] ?? 'Menunggu mediasi penjual/pembeli'}"',
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppColors.primary,
                      height: 1.3,
                    ),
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
              style: const TextStyle(
                fontSize: 10,
                color: AppColors.secondary,
              ),
            ),
          ],

          const SizedBox(height: 10),

          // ACTIONS: BUYER VIEW
          if (isBuyer) ...[
            if (isCod && status == 'PAID_IN_ESCROW') ...[
              Text(
                'Safe COD: ${order['codSpot']?['name'] ?? 'Titik temu disepakati lewat chat'} · batas 3 hari',
                style: const TextStyle(
                  fontSize: 11,
                  color: AppColors.secondary,
                ),
              ),
              const SizedBox(height: 6),
              if (order['codMeetupStatus'] == 'ACCEPTED') ...[
                Text(
                  'Titik dan waktu disetujui · $codMeetupLabel',
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppColors.statusSuccess,
                  ),
                ),
                const SizedBox(height: 8),
                ElevatedButton.icon(
                  onPressed: onScanCodQr,
                  icon: const Icon(Icons.qr_code_scanner),
                  label: const Text('Pindai QR pembayaran seller'),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Minta seller menampilkan QR, lalu pindai untuk membayar di tempat.',
                  style: TextStyle(fontSize: 10, color: AppColors.secondary),
                ),
              ] else ...[
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: AppColors.neutral,
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: const Text(
                    'Titik & waktu temu diatur lewat Chat C2C. Buka chat untuk melihat usulan seller dan mengonfirmasinya.',
                    style: TextStyle(fontSize: 10, color: AppColors.secondary, height: 1.35),
                  ),
                ),
              ],
              const SizedBox(height: 6),
              OutlinedButton(
                onPressed: () => onCancel(isCod: true),
                child: const Text('Batalkan COD & kembalikan dana'),
              ),
            ],
            if (isCod &&
                status == 'COD_PAID' &&
                order['codMeetupStatus'] == 'ACCEPTED')
              ElevatedButton.icon(
                onPressed: onUploadCodProof,
                icon: const Icon(Icons.camera_alt_outlined),
                label: const Text('Foto barang + buyer dari kamera'),
              ),
            if (!isCod && status == 'SHIPPED') ...[
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  minimumSize: const Size(double.infinity, 40),
                ),
                onPressed: onUploadDeliveredProof,
                icon: const Icon(Icons.camera_alt_outlined, size: 16),
                label: const Text(
                  'Foto barang diterima',
                  style: TextStyle(fontSize: 12),
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'Konfirmasi penerimaan tersedia setelah foto bukti barang diterima diunggah.',
                style: TextStyle(
                  fontSize: 10,
                  color: AppColors.secondary,
                  fontStyle: FontStyle.italic,
                ),
              ),
              const SizedBox(height: 8),
            ],
            if (isCod && status == 'COD_PROOF_UPLOADED')
              const Text(
                'Foto diterima. Menunggu konfirmasi seller atau system.',
                style: TextStyle(fontSize: 11, color: AppColors.secondary),
              ),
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
                      onPressed: () => onCancel(isCod: false),
                      child: const Text(
                        'Batalkan & Refund',
                        style: TextStyle(fontSize: 11),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Padding(
                      padding: EdgeInsets.symmetric(horizontal: 4),
                      child: Text(
                        'Menunggu penjual kirim & input nomor resi.',
                        style: TextStyle(
                          fontSize: 10,
                          color: AppColors.secondary,
                          fontStyle: FontStyle.italic,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ),
                ],
              ),
            ],

            if (status == 'SHIPPED') ...[
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(double.infinity, 38),
                  side: const BorderSide(color: AppColors.tertiary),
                  foregroundColor: AppColors.tertiary,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                ),
                onPressed: onDispute,
                icon: const Icon(Icons.report_problem_outlined, size: 14),
                label: const Text(
                  'Ajukan Komplain',
                  style: TextStyle(fontSize: 11),
                ),
              ),
            ],

            if (status == 'DELIVERED_PENDING_CONFIRMATION') ...[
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
                      onPressed: onDispute,
                      icon: const Icon(Icons.report_problem_outlined, size: 14),
                      label: const Text(
                        'Ajukan Komplain',
                        style: TextStyle(fontSize: 11),
                      ),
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
                      onPressed: onComplete,
                      icon: const Icon(Icons.check_circle_outline, size: 16),
                      label: const Text(
                        'Konfirmasi Diterima',
                        style: TextStyle(fontSize: 11),
                      ),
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
                  onPressed: onReview,
                  icon: const Icon(Icons.star_rounded, size: 16),
                  label: const Text(
                    'Beri Ulasan Penjual ⭐',
                    style: TextStyle(fontSize: 12),
                  ),
                ),
                const SizedBox(height: 8),
              ] else ...[
                Container(
                  width: double.infinity,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.amber.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                    border: Border.all(
                      color: Colors.amber.withValues(alpha: 0.3),
                    ),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.star_rounded,
                        size: 16,
                        color: Colors.amber,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '${order['review']['rating']}/5',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: AppColors.primary,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          '"${order['review']['comment']}"',
                          style: const TextStyle(
                            fontSize: 11,
                            fontStyle: FontStyle.italic,
                            color: AppColors.secondary,
                          ),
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
                          MaterialPageRoute(
                            builder: (_) =>
                                ProductDetailScreen(product: product),
                          ),
                        );
                      },
                      icon: const Icon(Icons.verified_outlined, size: 14),
                      label: const Text(
                        'Lihat Passport',
                        style: TextStyle(fontSize: 11),
                      ),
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
                      label: const Text(
                        'One-Click Relist',
                        style: TextStyle(fontSize: 11),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ],

          // ACTIONS: SELLER VIEW
          if (!isBuyer) ...[
            if (isCod && status == 'PAID_IN_ESCROW') ...[
              if (order['codMeetupStatus'] == 'ACCEPTED') ...[
                ElevatedButton.icon(
                  onPressed: onSellerCodQr,
                  icon: const Icon(Icons.qr_code_2),
                  label: const Text('Tampilkan QR pembayaran'),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Tampilkan QR agar buyer dapat memindai dan membayar di tempat.',
                  style: TextStyle(fontSize: 10, color: AppColors.secondary),
                ),
              ] else
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: AppColors.neutral,
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: const Text(
                    'Titik & waktu temu belum disetujui. Usulkan lewat Chat C2C, lalu tunggu konfirmasi buyer.',
                    style: TextStyle(fontSize: 10, color: AppColors.secondary, height: 1.35),
                  ),
                ),
            ],
            if (isCod && status == 'COD_PAID')
              const Text(
                'Pembayaran dikonfirmasi buyer. Serahkan barang, lalu tunggu foto bukti buyer.',
                style: TextStyle(fontSize: 11, color: AppColors.secondary),
              ),
            if (isCod && status == 'COD_PROOF_UPLOADED')
              ElevatedButton.icon(
                onPressed: () async {
                  await context.read<WalletOrderProvider>().confirmCod(orderId);
                },
                icon: const Icon(Icons.verified_outlined),
                label: const Text('Konfirmasi COD & cairkan dana'),
              ),
            if (!isCod &&
                status == 'PAID_IN_ESCROW' &&
                order['sellerAcceptedAt'] == null)
              ElevatedButton.icon(
                onPressed: () async {
                  try {
                    await context
                        .read<WalletOrderProvider>()
                        .acceptDeliveryOrder(orderId);
                    await NotificationService.showInstantNotification(
                      title: 'Pesanan diterima seller',
                      body:
                          'Pesanan "$title" diterima dan wajib dikirim dalam 3 hari.',
                    );
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Pesanan diterima. Kirim paket dalam 3 hari.',
                          ),
                        ),
                      );
                    }
                  } catch (error) {
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text(error.toString())),
                      );
                    }
                  }
                },
                icon: const Icon(Icons.check_circle_outline),
                label: const Text('Terima pesanan'),
              ),
            if (isCod && status == 'PAID_IN_ESCROW')
              Align(
                alignment: Alignment.centerRight,
                child: PopupMenuButton<String>(
                  tooltip: 'Opsi lain',
                  onSelected: (value) async {
                    if (value != 'no_show') return;
                    final confirmed = await showDialog<bool>(
                      context: context,
                      builder: (dialogContext) => AlertDialog(
                        title: const Text('Laporkan buyer tidak hadir?'),
                        content: const Text(
                          'Laporan akan ditinjau admin. Dana tetap ditahan di escrow sampai keputusan keluar.',
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(dialogContext, false),
                            child: const Text('Batal'),
                          ),
                          TextButton(
                            onPressed: () => Navigator.pop(dialogContext, true),
                            child: const Text('Laporkan'),
                          ),
                        ],
                      ),
                    );
                    if (confirmed != true || !context.mounted) return;
                    try {
                      await context
                          .read<WalletOrderProvider>()
                          .reportCodNoShow(orderId);
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(
                              'Laporan dikirim ke admin. Dana tetap ditahan sampai ditinjau.',
                            ),
                          ),
                        );
                      }
                    } catch (error) {
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text(error.toString())),
                        );
                      }
                    }
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem<String>(
                      value: 'no_show',
                      child: Text('Laporkan buyer tidak hadir'),
                    ),
                  ],
                  child: const Padding(
                    padding: EdgeInsets.symmetric(vertical: 6, horizontal: 4),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.more_horiz,
                          size: 18,
                          color: AppColors.secondary,
                        ),
                        SizedBox(width: 4),
                        Text(
                          'Opsi lain',
                          style: TextStyle(
                            fontSize: 11,
                            color: AppColors.secondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            if (!isCod &&
                status == 'PAID_IN_ESCROW' &&
                order['sellerAcceptedAt'] != null) ...[
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  minimumSize: const Size(double.infinity, 38),
                  backgroundColor: AppColors.primary,
                ),
                onPressed: onShip,
                icon: const Icon(Icons.inventory_2_outlined, size: 16),
                label: const Text(
                  'Bukti Packing & Input Resi',
                  style: TextStyle(fontSize: 12),
                ),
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
                  style: TextStyle(
                    fontSize: 10,
                    color: AppColors.statusError,
                    fontWeight: FontWeight.w600,
                  ),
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
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: AppColors.statusSuccess,
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }
}
