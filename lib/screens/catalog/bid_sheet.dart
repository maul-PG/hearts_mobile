import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/currency_converter.dart';
import '../../providers/auction_provider.dart';
import '../../providers/auth_provider.dart';

class BidSheet extends StatefulWidget {
  const BidSheet({super.key, required this.auction});

  final Map<String, dynamic> auction;

  @override
  State<BidSheet> createState() => _BidSheetState();
}

class _BidSheetState extends State<BidSheet> {
  late final TextEditingController _controller;
  String? _errorMessage;

  double get _increment =>
      (widget.auction['bidIncrementIdr'] as num?)?.toDouble() ?? 0;
  double get _minimumBid =>
      (widget.auction['minimumNextBid'] as num?)?.toDouble() ?? 0;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: _minimumBid.round().toString());
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  double? get _parsedAmount {
    final raw = _controller.text.replaceAll(RegExp(r'[^0-9]'), '');
    if (raw.isEmpty) return null;
    return double.tryParse(raw);
  }

  void _applySteps(int steps) {
    final amount = _minimumBid + (_increment * steps);
    setState(() {
      _controller.text = amount.round().toString();
      _errorMessage = null;
    });
  }

  Future<void> _submit() async {
    final auctionProvider = context.read<AuctionProvider>();
    final auth = context.read<AuthProvider>();
    final amount = _parsedAmount;

    if (amount == null || amount < _minimumBid) {
      setState(() {
        _errorMessage =
            'Penawaran minimal ${CurrencyConverter.format(_minimumBid)}.';
      });
      return;
    }

    final balance = (auth.currentUser?['walletBalance'] as num?)?.toDouble() ?? 0;
    final isCurrentLeader =
        widget.auction['winnerId'] != null &&
        widget.auction['winnerId'] == auth.currentUser?['id'];
    final existingHeld = isCurrentLeader
        ? (widget.auction['heldAmountIdr'] as num?)?.toDouble() ?? 0
        : 0.0;
    final availableForBid = balance + existingHeld;

    if (amount > availableForBid) {
      setState(() {
        _errorMessage =
            'Saldo Hearts Pay tidak mencukupi. Tersedia ${CurrencyConverter.format(availableForBid)}${existingHeld > 0 ? ' (termasuk dana lelang tertahan)' : ''}.';
      });
      return;
    }

    try {
      await auctionProvider.placeBid(widget.auction['id'].toString(), amount);
      if (!mounted) return;
      Navigator.pop(context, amount);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppColors.statusSuccess,
          content: Text(
            'Penawaran ${CurrencyConverter.format(amount)} berhasil dipasang.',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _errorMessage = e.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    final auctionProvider = context.watch<AuctionProvider>();
    final auth = context.watch<AuthProvider>();
    final currentBid = (widget.auction['currentBidIdr'] as num?)?.toDouble();
    final balance = (auth.currentUser?['walletBalance'] as num?)?.toDouble() ?? 0;
    final isCurrentLeader =
        widget.auction['winnerId'] != null &&
        widget.auction['winnerId'] == auth.currentUser?['id'];
    final existingHeld = isCurrentLeader
        ? (widget.auction['heldAmountIdr'] as num?)?.toDouble() ?? 0
        : 0.0;
    final availableForBid = balance + existingHeld;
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
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(
                    color: AppColors.border,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const Text(
                'Pasang Penawaran',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                  fontFamily: 'PlayfairDisplay',
                ),
              ),
              const SizedBox(height: 4),
              Text(
                currentBid != null
                    ? 'Bid tertinggi saat ini ${CurrencyConverter.format(currentBid)}'
                    : 'Belum ada penawaran. Jadilah penawar pertama.',
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.secondary,
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _controller,
                      keyboardType: TextInputType.number,
                      style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
                      decoration: InputDecoration(
                        prefixText: 'Rp ',
                        hintText: _minimumBid.round().toString(),
                        errorText: _errorMessage,
                        border: const OutlineInputBorder(),
                      ),
                      onChanged: (_) => setState(() => _errorMessage = null),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                'Kelipatan bid ${CurrencyConverter.format(_increment)}. Minimal ${CurrencyConverter.format(_minimumBid)}.',
                style: const TextStyle(
                  fontSize: 11,
                  color: AppColors.secondary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                existingHeld > 0
                    ? 'Tersedia ${CurrencyConverter.format(availableForBid)} (saldo + dana hold)'
                    : 'Saldo Hearts Pay: ${CurrencyConverter.format(balance)}',
                style: const TextStyle(fontSize: 10, color: AppColors.secondary),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                children: [
                  for (final steps in [0, 1, 2])
                    ActionChip(
                      label: Text(
                        steps == 0 ? 'Minimal' : '+${steps}x',
                        style: const TextStyle(fontSize: 11),
                      ),
                      onPressed: () => _applySteps(steps),
                    ),
                ],
              ),
              const SizedBox(height: 20),
              ElevatedButton(
                key: const Key('btn_submit_bid'),
                onPressed: auctionProvider.isBidding ? null : _submit,
                child: auctionProvider.isBidding
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: AppColors.neutral,
                        ),
                      )
                    : const Text('Konfirmasi Penawaran'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
