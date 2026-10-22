import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../providers/admin_provider.dart';

class AdminAuctionFormSheet extends StatefulWidget {
  const AdminAuctionFormSheet({super.key, required this.auction});

  final Map<String, dynamic> auction;

  @override
  State<AdminAuctionFormSheet> createState() => _AdminAuctionFormSheetState();
}

class _AdminAuctionFormSheetState extends State<AdminAuctionFormSheet> {
  late final TextEditingController _startingPriceController;
  late final TextEditingController _incrementController;
  late DateTime _startsAtUtc;
  late DateTime _endsAtUtc;
  bool _isSubmitting = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    final proposed = (widget.auction['proposedStartPrice'] as num?)?.toDouble() ?? 0;
    final existingStart = _parseUtc(widget.auction['startingPriceIdr']);
    final existingIncrement = _parseUtc(widget.auction['bidIncrementIdr']);
    _startingPriceController = TextEditingController(
      text: (existingStart ?? proposed).round().toString(),
    );
    _incrementController = TextEditingController(
      text: (existingIncrement ?? 50000).round().toString(),
    );

    final now = DateTime.now().toUtc();
    _startsAtUtc = _parseDate(widget.auction['startsAtUtc']) ?? now.add(const Duration(minutes: 10));
    _endsAtUtc = _parseDate(widget.auction['endsAtUtc']) ?? now.add(const Duration(days: 1));
  }

  DateTime? _parseDate(dynamic value) {
    if (value == null) return null;
    return DateTime.tryParse(value.toString())?.toUtc();
  }

  double? _parseUtc(dynamic value) {
    if (value is num) return value.toDouble();
    return null;
  }

  @override
  void dispose() {
    _startingPriceController.dispose();
    _incrementController.dispose();
    super.dispose();
  }

  double? get _startingPrice => double.tryParse(
        _startingPriceController.text.replaceAll(RegExp(r'[^0-9]'), ''),
      );
  double? get _increment => double.tryParse(
        _incrementController.text.replaceAll(RegExp(r'[^0-9]'), ''),
      );

  Future<void> _pickDateTime({required bool isStart}) async {
    final current = (isStart ? _startsAtUtc : _endsAtUtc).toLocal();
    final date = await showDatePicker(
      context: context,
      initialDate: current,
      firstDate: DateTime.now().subtract(const Duration(days: 1)),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(current),
    );
    if (time == null) return;
    final local = DateTime(date.year, date.month, date.day, time.hour, time.minute);
    setState(() {
      if (isStart) {
        _startsAtUtc = local.toUtc();
      } else {
        _endsAtUtc = local.toUtc();
      }
    });
  }

  String _formatLocal(DateTime utc) {
    final local = utc.toLocal();
    final d = local.day.toString().padLeft(2, '0');
    final m = local.month.toString().padLeft(2, '0');
    final h = local.hour.toString().padLeft(2, '0');
    final min = local.minute.toString().padLeft(2, '0');
    return '$d/$m/${local.year} $h:$min';
  }

  Future<void> _approve() async {
    final startingPrice = _startingPrice;
    final increment = _increment;

    if (startingPrice == null || startingPrice <= 0) {
      setState(() => _errorMessage = 'Harga awal harus lebih dari 0.');
      return;
    }
    if (increment == null || increment <= 0) {
      setState(() => _errorMessage = 'Kelipatan bid harus lebih dari 0.');
      return;
    }
    if (!_endsAtUtc.isAfter(_startsAtUtc)) {
      setState(() => _errorMessage = 'Waktu tutup harus setelah waktu buka.');
      return;
    }

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    try {
      await context.read<AdminProvider>().approveAuction(
            widget.auction['id'].toString(),
            startingPriceIdr: startingPrice,
            bidIncrementIdr: increment,
            startsAtUtc: _startsAtUtc,
            endsAtUtc: _endsAtUtc,
          );
      if (!mounted) return;
      Navigator.pop(context, true);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Lelang disetujui dan dijadwalkan.')),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isSubmitting = false;
        _errorMessage = e.toString();
      });
    }
  }

  Future<void> _reject() async {
    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });
    try {
      await context.read<AdminProvider>().rejectAuction(
            widget.auction['id'].toString(),
            note: 'Pengajuan lelang ditolak admin.',
          );
      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isSubmitting = false;
        _errorMessage = e.toString();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final product = widget.auction['product'] as Map<String, dynamic>?;
    final seller = product?['seller'] as Map<String, dynamic>?;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: Container(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
        decoration: const BoxDecoration(
          color: AppColors.neutral,
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 14),
                    decoration: BoxDecoration(
                      color: AppColors.border,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const Text(
                  'Review Pengajuan Lelang',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                    fontFamily: 'PlayfairDisplay',
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${product?['title'] ?? '-'} · ${seller?['username'] ?? 'penjual'}',
                  style: const TextStyle(fontSize: 12, color: AppColors.secondary),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _startingPriceController,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Harga Awal Final (IDR)',
                    prefixText: 'Rp ',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _incrementController,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Kelipatan Bid (IDR)',
                    prefixText: 'Rp ',
                  ),
                ),
                const SizedBox(height: 12),
                _dateRow('Dibuka', _startsAtUtc, () => _pickDateTime(isStart: true)),
                const SizedBox(height: 8),
                _dateRow('Ditutup', _endsAtUtc, () => _pickDateTime(isStart: false)),
                if (_errorMessage != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    _errorMessage!,
                    style: const TextStyle(fontSize: 12, color: AppColors.error),
                  ),
                ],
                const SizedBox(height: 20),
                ElevatedButton(
                  key: const Key('btn_approve_auction'),
                  onPressed: _isSubmitting ? null : _approve,
                  child: _isSubmitting
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: AppColors.neutral,
                          ),
                        )
                      : const Text('Setujui & Jadwalkan'),
                ),
                const SizedBox(height: 8),
                TextButton(
                  onPressed: _isSubmitting ? null : _reject,
                  child: const Text(
                    'Tolak Pengajuan',
                    style: TextStyle(color: AppColors.error),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _dateRow(String label, DateTime utc, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          border: Border.all(color: AppColors.border),
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
        child: Row(
          children: [
            SizedBox(
              width: 64,
              child: Text(
                label,
                style: const TextStyle(fontSize: 12, color: AppColors.secondary),
              ),
            ),
            Expanded(
              child: Text(
                _formatLocal(utc),
                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
              ),
            ),
            const Icon(Icons.event_rounded, size: 16),
          ],
        ),
      ),
    );
  }
}
