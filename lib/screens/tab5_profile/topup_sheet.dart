import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/services/notification_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/currency_converter.dart';
import '../../providers/auth_provider.dart';
import '../../providers/wallet_order_provider.dart';

class TopupSheet extends StatefulWidget {
  const TopupSheet({super.key});

  @override
  State<TopupSheet> createState() => _TopupSheetState();
}

class _TopupSheetState extends State<TopupSheet> {
  final _amountController = TextEditingController(text: '500000');
  bool _isLoading = false;
  String? _errorMessage;

  final List<double> _presetAmounts = [100000, 250000, 500000, 1000000, 2500000];

  @override
  void dispose() {
    _amountController.dispose();
    super.dispose();
  }

  Future<void> _handleTopup() async {
    final amount = double.tryParse(_amountController.text.trim());
    if (amount == null || amount < 10000 || amount > 10000000) {
      setState(() {
        _errorMessage = 'Nominal top-up minimal Rp10.000 dan maksimal Rp10.000.000';
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final walletOrder = context.read<WalletOrderProvider>();
      final auth = context.read<AuthProvider>();

      await walletOrder.topup(amount);
      await auth.initAuth(); // Refresh profile balance

      await NotificationService.showInstantNotification(
        title: '💳 Top-Up Hearts Pay Berhasil!',
        body: 'Saldo Anda bertambah ${CurrencyConverter.format(amount)}.',
      );

      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppColors.statusSuccess,
            content: Text('Top-Up ${CurrencyConverter.format(amount)} berhasil!'),
          ),
        );
      }
    } catch (e) {
      setState(() {
        _errorMessage = e.toString();
      });
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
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
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'TOP-UP SALDO HEARTS PAY',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, letterSpacing: 1.5, fontFamily: 'serif'),
                ),
                IconButton(icon: const Icon(Icons.close_rounded, size: 20), onPressed: () => Navigator.pop(context)),
              ],
            ),
            const SizedBox(height: 6),
            const Text(
              'Simulasi penambahan dana escrow untuk transaksi peer-to-peer preloved fashion.',
              style: TextStyle(fontSize: 12, color: AppColors.secondary),
            ),
            const SizedBox(height: 16),

            // Amount Input
            TextField(
              controller: _amountController,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Nominal Top-Up (IDR)',
                prefixText: 'Rp ',
              ),
            ),
            const SizedBox(height: 12),

            // Quick Preset Chips
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _presetAmounts.map((amt) {
                return ActionChip(
                  label: Text(CurrencyConverter.format(amt)),
                  onPressed: () {
                    setState(() {
                      _amountController.text = amt.toStringAsFixed(0);
                    });
                  },
                  backgroundColor: AppColors.surface,
                );
              }).toList(),
            ),
            const SizedBox(height: 16),

            if (_errorMessage != null) ...[
              Text(_errorMessage!, style: const TextStyle(fontSize: 12, color: AppColors.tertiary)),
              const SizedBox(height: 12),
            ],

            ElevatedButton(
              onPressed: _isLoading ? null : _handleTopup,
              child: _isLoading
                  ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.neutral))
                  : const Text('PROSES TOP-UP SEKARANG'),
            ),
          ],
        ),
      ),
    );
  }
}
