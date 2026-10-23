import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/map_utils.dart';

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

    // Parse shipped / creation time
    DateTime shippedDate = DateTime.tryParse(order['shippedAt']?.toString() ?? '') ??
        DateTime.tryParse(order['createdAt']?.toString() ?? '') ??
        DateTime.now().subtract(const Duration(hours: 8));

    final autoReleaseDeadline = shippedDate.add(const Duration(hours: 48));
    final remainingEscrow = autoReleaseDeadline.difference(DateTime.now());
    final hoursElapsed = DateTime.now().difference(shippedDate).inHours;

    // Determine current active timeline step (0..4)
    int currentStep = 0;
    if (status == 'COMPLETED') {
      currentStep = 4;
    } else if (status == 'DELIVERED_PENDING_CONFIRMATION') {
      currentStep = 4;
    } else if (status == 'SHIPPED') {
      if (hoursElapsed < 4) {
        currentStep = 1;
      } else if (hoursElapsed < 16) {
        currentStep = 2;
      } else if (hoursElapsed < 32) {
        currentStep = 3;
      } else {
        currentStep = 4;
      }
    }

    final dateFormat = DateFormat('dd MMM yyyy, HH:mm');

    final List<Map<String, dynamic>> timelineSteps = [
      {
        'title': 'Drop Point Logistik',
        'subtitle': 'Paket diserahkan oleh penjual ke agen / counter logistik.',
        'location': 'Jakarta Selatan',
        'time': dateFormat.format(shippedDate),
        'icon': Icons.inventory_2_outlined,
      },
      {
        'title': 'Sorting Center Jakarta Hub',
        'subtitle': 'Paket telah tiba di fasilitas penyortiran utama dan diproses transit.',
        'location': 'Jakarta Sorting Facility',
        'time': dateFormat.format(shippedDate.add(const Duration(hours: 4))),
        'icon': Icons.hub_outlined,
      },
      {
        'title': 'Hub Gudang Tujuan',
        'subtitle': 'Paket tiba di hub gateway transit kota penerima.',
        'location': address != null ? '${address['regencyName'] ?? 'Kota Tujuan'}' : 'Hub Kota Tujuan',
        'time': dateFormat.format(shippedDate.add(const Duration(hours: 18))),
        'icon': Icons.warehouse_outlined,
      },
      {
        'title': 'Kurir Sedang Mengantar',
        'subtitle': 'Kurir pengantar membawa paket menuju alamat penerima.',
        'location': address != null ? '${address['districtName'] ?? 'Kecamatan Tujuan'}' : 'Wilayah Pengiriman',
        'time': dateFormat.format(shippedDate.add(const Duration(hours: 28))),
        'icon': Icons.two_wheeler_outlined,
      },
      {
        'title': 'Paket Diterima (Terkirim)',
        'subtitle': 'Paket berhasil diterima di alamat tujuan. Escrow siap dicairkan.',
        'location': address != null ? '${address['recipientName']} (Penerima)' : 'Alamat Tujuan',
        'time': status == 'COMPLETED'
            ? dateFormat.format(DateTime.tryParse(order['completedAt']?.toString() ?? '') ?? shippedDate.add(const Duration(hours: 36)))
            : 'Estimasi Hari Ini',
        'icon': Icons.check_circle_outline,
      },
    ];
    final events = order['trackingEvents'];
    if (events is List && events.isNotEmpty) {
      for (var i = 0; i < events.length && i < timelineSteps.length - 1; i++) {
        final event = asStringMap(events[i]);
        timelineSteps[i] = {
          ...timelineSteps[i],
          'title': event['status']?.toString() ?? timelineSteps[i]['title'],
          'subtitle': event['location']?.toString() ?? timelineSteps[i]['subtitle'],
          'location': event['location']?.toString() ?? timelineSteps[i]['location'],
          'time': event['occurredAt'] != null
              ? dateFormat.format(DateTime.tryParse(event['occurredAt'].toString())?.toLocal() ?? shippedDate)
              : timelineSteps[i]['time'],
        };
      }
    }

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
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              courierName.toUpperCase(),
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.8,
                                color: AppColors.primary,
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: status == 'COMPLETED'
                                    ? AppColors.statusSuccess.withValues(alpha: 0.15)
                                    : const Color(0xFF1D4ED8).withValues(alpha: 0.15),
                                borderRadius: BorderRadius.circular(AppRadius.sm),
                              ),
                              child: Text(
                                status == 'COMPLETED' ? 'DELIVERED' : 'IN TRANSIT',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  color: status == 'COMPLETED' ? AppColors.statusSuccess : const Color(0xFF1D4ED8),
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

                  // Auto-Release Escrow Timer Banner
                  if (status == 'SHIPPED') ...[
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
                                Text(
                                  remainingEscrow.isNegative
                                      ? 'Masa tunggu 48 jam telah berakhir. Dana escrow siap dicairkan otomatis ke penjual.'
                                      : 'Dana otomatis dicairkan ke penjual dalam ${remainingEscrow.inHours} jam ${remainingEscrow.inMinutes.remainder(60)} menit jika tidak ada komplain.',
                                  style: const TextStyle(fontSize: 11, color: Color(0xFF78350F), height: 1.3),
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
                      final bool isDone = index <= currentStep;
                      final bool isCurrent = index == currentStep;
                      final bool isLast = index == timelineSteps.length - 1;

                      final Color stepColor = isDone
                          ? (isCurrent && status == 'SHIPPED' ? const Color(0xFF1D4ED8) : AppColors.statusSuccess)
                          : AppColors.border;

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
                                    color: isDone ? Colors.white : AppColors.secondary,
                                  ),
                                ),
                                if (!isLast)
                                  Expanded(
                                    child: Container(
                                      width: 2,
                                      color: index < currentStep ? AppColors.statusSuccess : AppColors.border,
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
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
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
                                            fontFamily: 'monospace',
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
