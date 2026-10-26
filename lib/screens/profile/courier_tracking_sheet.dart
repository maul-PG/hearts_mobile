import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/map_utils.dart';
import '../../widgets/countdown_text.dart';

/// Interactive Courier Tracking Sheet (FR-65)
class CourierTrackingSheet extends StatefulWidget {
  final Map<String, dynamic> order;

  const CourierTrackingSheet({
    super.key,
    required this.order,
  });

  @override
  State<CourierTrackingSheet> createState() => _CourierTrackingSheetState();
}

class _CourierTrackingSheetState extends State<CourierTrackingSheet> {
  bool _isCopied = false;

  void _copyTrackingNumber(String trackingNumber) {
    Clipboard.setData(ClipboardData(text: trackingNumber));
    setState(() => _isCopied = true);
    Future.delayed(const Duration(seconds: 2), () {
      if (mounted) setState(() => _isCopied = false);
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        duration: Duration(seconds: 2),
        content: Text('Nomor resi berhasil disalin ke clipboard!'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final order = widget.order;
    final String status = order['status'] ?? 'SHIPPED';
    final String courierName = order['courierName'] ?? 'JNE Express';
    final String trackingNumber = order['trackingNumber'] ?? 'JNE-HEARTS-EXP';
    final Map<String, dynamic>? address = asStringMapOrNull(order['shippingAddress']);

    DateTime? parseDate(Object? value) =>
        DateTime.tryParse(value?.toString() ?? '')?.toLocal();

    final DateTime? deliveredDate = parseDate(order['deliveredAt']);
    final DateTime? completedDate = parseDate(order['completedAt']);
    final DateTime? deliveredAt = completedDate ?? deliveredDate;

    final rawEvents = order['trackingEvents'];
    final List<Map<String, dynamic>> events = rawEvents is List
        ? rawEvents
              .whereType<Map>()
              .map((event) => asStringMap(event))
              .toList()
        : <Map<String, dynamic>>[];
    Map<String, dynamic>? eventWithStatus(String eventStatus) {
      for (var i = events.length - 1; i >= 0; i--) {
        if (events[i]['status']?.toString().toUpperCase() == eventStatus) {
          return events[i];
        }
      }
      return null;
    }

    final bool isDelivered =
        status == 'DELIVERED_PENDING_CONFIRMATION' || status == 'COMPLETED';

    final dateFormat = DateFormat('dd MMM yyyy, HH:mm');
    String eventTime(Map<String, dynamic>? event) {
      final DateTime? occurredAt = parseDate(event?['occurredAt']);
      return occurredAt != null
          ? dateFormat.format(occurredAt)
          : 'Menunggu update kurir';
    }

    final Map<String, dynamic>? pickupEvent = eventWithStatus('PICKED_UP');
    final Map<String, dynamic>? transitEvent = eventWithStatus('IN_TRANSIT');
    final Map<String, dynamic>? outForDeliveryEvent =
        eventWithStatus('OUT_FOR_DELIVERY');

    final List<Map<String, dynamic>> timelineSteps = [
      {
        'title': 'Drop Point Logistik',
        'subtitle': 'Paket diserahkan oleh penjual ke agen / counter logistik.',
        'location':
            pickupEvent?['location']?.toString() ?? 'Titik pickup seller',
        'time': eventTime(pickupEvent),
        'icon': Icons.inventory_2_outlined,
        'done': pickupEvent != null,
      },
      {
        'title': 'Transit Hub Regional',
        'subtitle': 'Paket sedang diproses dan bergerak antar hub logistik.',
        'location':
            transitEvent?['location']?.toString() ?? 'Transit hub regional',
        'time': eventTime(transitEvent),
        'icon': Icons.hub_outlined,
        'done': transitEvent != null,
      },
      {
        'title': 'Kurir Sedang Mengantar',
        'subtitle': 'Kurir pengantar membawa paket menuju alamat penerima.',
        'location': outForDeliveryEvent?['location']?.toString() ??
            (address != null
                ? '${address['districtName'] ?? 'Kecamatan Tujuan'}'
                : 'Wilayah Pengiriman'),
        'time': eventTime(outForDeliveryEvent),
        'icon': Icons.two_wheeler_outlined,
        'done': outForDeliveryEvent != null,
      },
      {
        'title': 'Paket Diterima (Terkirim)',
        'subtitle': 'Paket berhasil diterima di alamat tujuan. Escrow siap dicairkan.',
        'location': address != null
            ? '${address['recipientName']} (Penerima)'
            : 'Alamat Tujuan',
        'time': isDelivered
            ? (deliveredAt != null ? dateFormat.format(deliveredAt) : 'Terkirim')
            : 'Menunggu konfirmasi penerimaan',
        'icon': Icons.check_circle_outline,
        'done': isDelivered,
      },
    ];

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.9,
      ),
      padding: const EdgeInsets.only(left: 20, right: 20, top: 20, bottom: 28),
      decoration: const BoxDecoration(
        color: AppColors.neutral,
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.lg)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header Bar
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Row(
                children: [
                  Icon(Icons.local_shipping_outlined, size: 20, color: AppColors.primary),
                  SizedBox(width: 8),
                  Text(
                    'Pelacakan Kurir',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w400, fontFamily: 'PlayfairDisplay'),
                  ),
                ],
              ),
              IconButton(
                icon: const Icon(Icons.close_rounded, size: 20),
                onPressed: () => Navigator.pop(context),
              ),
            ],
          ),
          const SizedBox(height: 8),

          Expanded(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Resi & Courier Card
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(AppRadius.md),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                courierName.toUpperCase(),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.8,
                                  color: AppColors.primary,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: isDelivered
                                    ? AppColors.statusSuccess.withValues(alpha: 0.15)
                                    : const Color(0xFF1D4ED8).withValues(alpha: 0.15),
                                borderRadius: BorderRadius.circular(AppRadius.sm),
                              ),
                              child: Text(
                                isDelivered ? 'DELIVERED' : 'IN TRANSIT',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  color: isDelivered ? AppColors.statusSuccess : const Color(0xFF1D4ED8),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Nomor Resi',
                                    style: TextStyle(fontSize: 9, letterSpacing: 1, color: AppColors.secondary, fontWeight: FontWeight.w600),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    trackingNumber,
                                    style: const TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                      fontFamily: 'monospace',
                                      color: AppColors.primary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                minimumSize: Size.zero,
                                side: const BorderSide(color: AppColors.border),
                              ),
                              onPressed: () => _copyTrackingNumber(trackingNumber),
                              icon: Icon(
                                _isCopied ? Icons.check : Icons.copy_rounded,
                                size: 14,
                                color: _isCopied ? AppColors.statusSuccess : AppColors.primary,
                              ),
                              label: Text(
                                _isCopied ? 'Tersalin' : 'Salin Resi',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: _isCopied ? AppColors.statusSuccess : AppColors.primary,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Auto-Release Escrow Timer Banner (48 jam dihitung dari deliveredAt)
                  if (status == 'SHIPPED' ||
                      (status == 'DELIVERED_PENDING_CONFIRMATION' &&
                          deliveredDate != null)) ...[
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFEF3C7),
                        borderRadius: BorderRadius.circular(AppRadius.md),
                        border: Border.all(color: const Color(0xFFFDE68A)),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(Icons.timer_outlined, size: 20, color: Color(0xFFB45309)),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'AUTO-RELEASE ESCROW 48 JAM',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFFB45309),
                                    letterSpacing: 0.5,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                if (status == 'DELIVERED_PENDING_CONFIRMATION' &&
                                    deliveredDate != null)
                                  Wrap(
                                    crossAxisAlignment: WrapCrossAlignment.center,
                                    children: [
                                      const Text(
                                        'Dana otomatis dicairkan ke penjual dalam ',
                                        style: TextStyle(fontSize: 11, color: Color(0xFF78350F), height: 1.3),
                                      ),
                                      CountdownText(
                                        targetUtc: deliveredDate.toUtc().add(const Duration(hours: 48)),
                                        nowProvider: () => DateTime.now().toUtc(),
                                        completedText: 'batas waktu tercapai',
                                        style: const TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                          fontFamily: 'monospace',
                                          color: Color(0xFFB45309),
                                        ),
                                      ),
                                      const Text(
                                        ' jika tidak ada komplain.',
                                        style: TextStyle(fontSize: 11, color: Color(0xFF78350F), height: 1.3),
                                      ),
                                    ],
                                  )
                                else
                                  const Text(
                                    'Dana otomatis dicairkan ke penjual 48 jam setelah paket dikonfirmasi diterima. Hitung mundur dimulai saat bukti penerimaan diunggah.',
                                    style: TextStyle(fontSize: 11, color: Color(0xFF78350F), height: 1.3),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                  ],

                  // Shipping Address Card
                  if (address != null) ...[
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(AppRadius.md),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Row(
                            children: [
                              Icon(Icons.location_on_outlined, size: 14, color: AppColors.primary),
                              SizedBox(width: 4),
                              Text(
                                'Alamat Tujuan',
                                style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, letterSpacing: 0.8),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            '${address['recipientName']} (${address['phone'] ?? '-'})',
                            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${address['streetAddress'] ?? ''}, ${address['districtName'] ?? ''}, ${address['regencyName'] ?? ''}, ${address['provinceName'] ?? ''} ${address['postalCode'] ?? ''}',
                            style: const TextStyle(fontSize: 11, color: AppColors.secondary, height: 1.3),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),
                  ],

                  // Visual Timeline Steps
                  const Text(
                    'Status Perjalanan',
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 1, color: AppColors.primary),
                  ),
                  const SizedBox(height: 12),

                  ListView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: timelineSteps.length,
                    itemBuilder: (context, index) {
                      final step = timelineSteps[index];
                      final bool isDone = step['done'] == true;
                      final bool isCurrent = !isDone &&
                          (index == 0 ||
                              timelineSteps[index - 1]['done'] == true);
                      final bool isLast = index == timelineSteps.length - 1;

                      final Color stepColor = isDone
                          ? AppColors.statusSuccess
                          : (isCurrent ? const Color(0xFF1D4ED8) : AppColors.border);

                      return IntrinsicHeight(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Indicator column
                            Column(
                              children: [
                                Container(
                                  width: 28,
                                  height: 28,
                                  decoration: BoxDecoration(
                                    color: isDone ? stepColor : AppColors.surface,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: isDone ? stepColor : AppColors.border,
                                      width: 2,
                                    ),
                                  ),
                                  child: Icon(
                                    isDone ? (index == timelineSteps.length - 1 ? Icons.check : step['icon'] as IconData) : step['icon'] as IconData,
                                    size: 14,
                                    color: isDone
                                        ? Colors.white
                                        : (isCurrent ? const Color(0xFF1D4ED8) : AppColors.secondary),
                                  ),
                                ),
                                if (!isLast)
                                  Expanded(
                                    child: Container(
                                      width: 2,
                                      color: isDone &&
                                              timelineSteps[index + 1]['done'] == true
                                          ? AppColors.statusSuccess
                                          : AppColors.border,
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(width: 14),

                            // Text details
                            Expanded(
                              child: Padding(
                                padding: EdgeInsets.only(bottom: isLast ? 0 : 20),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Wrap(
                                      alignment: WrapAlignment.spaceBetween,
                                      crossAxisAlignment: WrapCrossAlignment.center,
                                      spacing: 8,
                                      runSpacing: 2,
                                      children: [
                                        Text(
                                          step['title'] as String,
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: isDone ? FontWeight.w700 : FontWeight.w500,
                                            color: isDone ? AppColors.primary : AppColors.secondary,
                                          ),
                                        ),
                                        Text(
                                          step['time'] as String,
                                          style: TextStyle(
                                            fontSize: 10,
                                            fontFamily: isDone ? 'monospace' : null,
                                            color: isCurrent ? const Color(0xFF1D4ED8) : AppColors.secondary,
                                            fontWeight: isCurrent ? FontWeight.w700 : FontWeight.normal,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      step['subtitle'] as String,
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: isDone ? AppColors.primary : AppColors.secondary,
                                        height: 1.3,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      'Lokasi: ${step['location']}',
                                      style: const TextStyle(fontSize: 10, color: AppColors.secondary, fontStyle: FontStyle.italic),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
