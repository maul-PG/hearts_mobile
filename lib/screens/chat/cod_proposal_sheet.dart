import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/constants/api_constants.dart';
import '../../core/services/api_service.dart';
import '../../core/theme/app_theme.dart';
import '../../providers/wallet_order_provider.dart';

class CodProposalSheet extends StatefulWidget {
  const CodProposalSheet({
    super.key,
    required this.orderId,
    this.deadlineAt,
  });

  final String orderId;
  final DateTime? deadlineAt;

  @override
  State<CodProposalSheet> createState() => _CodProposalSheetState();
}

class _CodProposalSheetState extends State<CodProposalSheet> {
  final _dateFormat = DateFormat('dd MMM yyyy, HH:mm');

  List<Map<String, dynamic>> _spots = [];
  String? _selectedSpotId;
  late DateTime _scheduledAt;
  bool _isLoadingSpots = true;
  bool _isSubmitting = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    final deadline = widget.deadlineAt?.toLocal();
    _scheduledAt = now.add(const Duration(days: 1));
    if (deadline != null && _scheduledAt.isAfter(deadline)) {
      _scheduledAt = deadline.subtract(const Duration(hours: 1));
    }
    _loadSpots();
  }

  Future<void> _loadSpots() async {
    try {
      final res = await ApiService.get(ApiConstants.safeCodSpots) as Map<String, dynamic>?;
      final list = res?['spots'];
      if (!mounted) return;
      setState(() {
        _spots = list is List
            ? list.map((value) => Map<String, dynamic>.from(value as Map)).toList()
            : [];
        _selectedSpotId = _spots.isNotEmpty ? _spots.first['id']?.toString() : null;
        _isLoadingSpots = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _isLoadingSpots = false;
        _errorMessage = error.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  Future<void> _pickSchedule() async {
    final now = DateTime.now();
    final deadline = widget.deadlineAt?.toLocal() ?? now.add(const Duration(days: 3));
    final firstDate = DateTime(now.year, now.month, now.day);
    final lastDate = DateTime(deadline.year, deadline.month, deadline.day);
    final initialDate = _scheduledAt.isAfter(lastDate) ? lastDate : _scheduledAt;

    final date = await showDatePicker(
      context: context,
      initialDate: initialDate.isBefore(firstDate) ? firstDate : initialDate,
      firstDate: firstDate,
      lastDate: lastDate.isBefore(firstDate) ? firstDate : lastDate,
    );
    if (date == null || !mounted) return;

    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_scheduledAt),
    );
    if (time == null) return;

    setState(() {
      _scheduledAt = DateTime(
        date.year,
        date.month,
        date.day,
        time.hour,
        time.minute,
      );
      _errorMessage = null;
    });
  }

  Future<void> _submit() async {
    final selectedSpotId = _selectedSpotId;
    if (selectedSpotId == null) {
      setState(() => _errorMessage = 'Pilih Safe COD Spot terlebih dahulu.');
      return;
    }
    if (!_scheduledAt.isAfter(DateTime.now())) {
      setState(() => _errorMessage = 'Waktu temu harus berada di masa mendatang.');
      return;
    }
    final deadline = widget.deadlineAt?.toLocal();
    if (deadline != null && _scheduledAt.isAfter(deadline)) {
      setState(() => _errorMessage = 'Waktu temu harus dalam batas 3 hari sejak checkout.');
      return;
    }

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    try {
      await context.read<WalletOrderProvider>().proposeCodMeetup(
            widget.orderId,
            selectedSpotId,
            _scheduledAt,
          );
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
          _errorMessage = error.toString().replaceFirst('Exception: ', '');
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final deadline = widget.deadlineAt?.toLocal();
    Map<String, dynamic>? selectedSpot;
    for (final spot in _spots) {
      if (spot['id']?.toString() == _selectedSpotId) {
        selectedSpot = spot;
        break;
      }
    }

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.9,
      ),
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      decoration: const BoxDecoration(
        color: AppColors.neutral,
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.lg)),
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Usulkan Safe COD',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w400,
                    fontFamily: 'PlayfairDisplay',
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close_rounded, size: 20),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
            const SizedBox(height: 6),
            const Text(
              'Pilih titik temu dan waktu. Pembeli akan mengonfirmasi usulan ini lewat chat.',
              style: TextStyle(fontSize: 12, color: AppColors.secondary, height: 1.4),
            ),
            const SizedBox(height: 16),
            if (_isLoadingSpots)
              const Center(child: CircularProgressIndicator(strokeWidth: 2))
            else if (_spots.isEmpty)
              const Text(
                'Belum ada Safe COD Spot aktif. Hubungi admin untuk menambahkan titik temu.',
                style: TextStyle(fontSize: 12, color: AppColors.tertiary),
              )
            else ...[
              DropdownButtonFormField<String>(
                initialValue: _selectedSpotId,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Safe COD Spot'),
                items: _spots
                    .map(
                      (spot) => DropdownMenuItem(
                        value: spot['id']?.toString(),
                        child: Text(
                          spot['name']?.toString() ?? 'Safe COD Spot',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    )
                    .toList(),
                onChanged: (value) => setState(() {
                  _selectedSpotId = value;
                  _errorMessage = null;
                }),
              ),
              if (selectedSpot?['address'] != null) ...[
                const SizedBox(height: 6),
                Text(
                  selectedSpot!['address'].toString(),
                  style: const TextStyle(fontSize: 11, color: AppColors.secondary, height: 1.3),
                ),
              ],
              const SizedBox(height: 14),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(double.infinity, 46),
                  alignment: Alignment.centerLeft,
                ),
                onPressed: _pickSchedule,
                icon: const Icon(Icons.event_outlined, size: 18),
                label: Text(
                  'Waktu temu: ${_dateFormat.format(_scheduledAt)}',
                  style: const TextStyle(fontSize: 12),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                deadline != null
                    ? 'Batas usulan: ${_dateFormat.format(deadline)}'
                    : 'Usulan harus dalam batas 3 hari sejak checkout.',
                style: const TextStyle(fontSize: 10, color: AppColors.secondary),
              ),
            ],
            if (_errorMessage != null) ...[
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.neutral,
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                  border: Border.all(color: AppColors.tertiary),
                ),
                child: Text(
                  _errorMessage!,
                  style: const TextStyle(fontSize: 11, color: AppColors.tertiary),
                ),
              ),
            ],
            const SizedBox(height: 18),
            Center(
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  minimumSize: const Size(double.infinity, 46),
                ),
                onPressed: _isSubmitting || _isLoadingSpots || _spots.isEmpty ? null : _submit,
                icon: _isSubmitting
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: AppColors.neutral,
                        ),
                      )
                    : const Icon(Icons.send_outlined, size: 18),
                label: const Text('Kirim Usulan ke Chat'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
