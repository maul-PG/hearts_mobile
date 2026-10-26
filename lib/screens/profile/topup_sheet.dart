import 'dart:async';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../core/constants/api_constants.dart';
import '../../core/services/biometric_service.dart';
import '../../core/services/notification_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/currency_converter.dart';
import '../../providers/auth_provider.dart';
import '../../providers/wallet_order_provider.dart';

enum PaymentMethodType {
  qris,
  vaBca,
  vaMandiri,
}

class TopupSheet extends StatefulWidget {
  const TopupSheet({super.key});

  @override
  State<TopupSheet> createState() => _TopupSheetState();
}

class _TopupSheetState extends State<TopupSheet> {
  final _amountController = TextEditingController(text: '250000');
  PaymentMethodType _selectedMethod = PaymentMethodType.qris;
  bool _isInSimulatorStep = false;
  bool _isLoading = false;
  String? _errorMessage;

  // 15-minute countdown timer (FR-51)
  Timer? _countdownTimer;
  int _remainingSeconds = 15 * 60; // 900 seconds = 15:00

  final List<double> _presetAmounts = [50000, 100000, 250000, 500000, 1000000, 2500000];

  @override
  void dispose() {
    _countdownTimer?.cancel();
    _amountController.dispose();
    super.dispose();
  }

  void _startTimer() {
    _countdownTimer?.cancel();
    _remainingSeconds = 15 * 60;
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_remainingSeconds > 0) {
        setState(() => _remainingSeconds--);
      } else {
        timer.cancel();
      }
    });
  }

  String _formatTimer(int totalSeconds) {
    final minutes = totalSeconds ~/ 60;
    final seconds = totalSeconds % 60;
    return '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
  }

  String _getVaNumber(String phone) {
    // Deterministic 16-digit VA based on user phone or default
    final digits = phone.replaceAll(RegExp(r'\D'), '');
    final suffix = (digits.length >= 10 ? digits.substring(digits.length - 10) : '0812345678');
    if (_selectedMethod == PaymentMethodType.vaBca) {
      return '12808$suffix'; // BCA company code + user suffix
    } else {
      return '88708$suffix'; // Mandiri company code + user suffix
    }
  }

  String _getQrisPayload(double amount) {
    // Generate valid scannable QR payload containing Heartspay order data
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final amt = amount.toStringAsFixed(0);
    return '00020101021226680016ID.CO.HEARTS.WWW0118936009990000000001520458125303360540$amt-ORDER-$timestamp';
  }

  void _proceedToPayment() {
    final amount = double.tryParse(_amountController.text.trim());
    if (amount == null || amount < 10000 || amount > 10000000) {
      setState(() {
        _errorMessage = 'Nominal top-up minimal Rp10.000 dan maksimal Rp10.000.000';
      });
      return;
    }

    setState(() {
      _errorMessage = null;
      _isInSimulatorStep = true;
    });
    _startTimer();
  }

  Future<void> _handleSimulateSuccess() async {
    final amount = double.tryParse(_amountController.text.trim()) ?? 0.0;
    if (amount <= 0) return;

    final walletOrder = context.read<WalletOrderProvider>();
    final auth = context.read<AuthProvider>();

    if (auth.biometricEnabled) {
      final bioSuccess = await BiometricService.authenticate(
        reason: 'Otorisasi top-up Hearts Pay sebesar ${CurrencyConverter.format(amount)}',
      );
      if (!bioSuccess) {
        if (mounted) {
          setState(() {
            _errorMessage = 'Verifikasi biometrik dibatalkan atau gagal. Saldo belum ditambahkan.';
          });
        }
        return;
      }
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      await walletOrder.topup(amount);
      await auth.refreshProfile();

      final methodName = _selectedMethod == PaymentMethodType.qris
          ? 'QRIS'
          : (_selectedMethod == PaymentMethodType.vaBca ? 'BCA Virtual Account' : 'Mandiri Virtual Account');

      await NotificationService.showInstantNotification(
        title: '💳 Pembayaran Top-Up Diterima!',
        body: 'Dana sebesar ${CurrencyConverter.format(amount)} berhasil masuk ke saldo Hearts Pay via $methodName.',
      );

      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppColors.statusSuccess,
            content: Text('Pembayaran Berhasil! Saldo bertambah ${CurrencyConverter.format(amount)}.'),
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
    final auth = context.watch<AuthProvider>();
    final userPhone = auth.currentUser?['phone'] ?? '08123456789';
    final amount = double.tryParse(_amountController.text.trim()) ?? 0.0;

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
        child: _isInSimulatorStep
            ? _buildPaymentSimulator(amount, userPhone)
            : _buildNominalAndMethodSelector(),
      ),
    );
  }

  /// Step 1: Input Amount & Select Payment Method
  Widget _buildNominalAndMethodSelector() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'Top Up Saldo',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w400, fontFamily: 'PlayfairDisplay'),
            ),
            IconButton(icon: const Icon(Icons.close_rounded, size: 20), onPressed: () => Navigator.pop(context)),
          ],
        ),
        const SizedBox(height: 6),
        const Text(
          'Pilih nominal dan metode pembayaran resmi untuk simulasi payment gateway.',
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
            final isSelected = _amountController.text == amt.toStringAsFixed(0);
            return ChoiceChip(
              label: Text(CurrencyConverter.format(amt)),
              selected: isSelected,
              selectedColor: AppColors.primary,
              labelStyle: TextStyle(
                color: isSelected ? AppColors.neutral : AppColors.primary,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                fontSize: 12,
              ),
              backgroundColor: AppColors.surface,
              onSelected: (_) {
                setState(() {
                  _amountController.text = amt.toStringAsFixed(0);
                });
              },
            );
          }).toList(),
        ),
        const SizedBox(height: 18),

        // Payment Method Header
        const Text(
          'Metode Pembayaran',
          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 1.2, color: AppColors.primary),
        ),
        const SizedBox(height: 8),

        // QRIS Method
        _buildMethodTile(
          type: PaymentMethodType.qris,
          title: 'QRIS (Semua E-Wallet & Mobile Banking)',
          subtitle: 'GoPay, OVO, DANA, BCA, Mandiri, ShopeePay',
          icon: Icons.qr_code_scanner,
        ),
        const SizedBox(height: 8),

        // BCA Virtual Account
        _buildMethodTile(
          type: PaymentMethodType.vaBca,
          title: 'BCA Virtual Account',
          subtitle: 'Verifikasi instan via m-BCA / KlikBCA',
          icon: Icons.account_balance,
        ),
        const SizedBox(height: 8),

        // Mandiri Virtual Account
        _buildMethodTile(
          type: PaymentMethodType.vaMandiri,
          title: 'Mandiri Virtual Account',
          subtitle: 'Verifikasi instan via Livin\' by Mandiri',
          icon: Icons.account_balance_wallet_outlined,
        ),
        const SizedBox(height: 16),

        if (_errorMessage != null) ...[
          Text(_errorMessage!, style: const TextStyle(fontSize: 12, color: AppColors.tertiary)),
          const SizedBox(height: 12),
        ],

        ElevatedButton(
          onPressed: _proceedToPayment,
          child: const Text('Lanjut ke Pembayaran'),
        ),
      ],
    );
  }

  Widget _buildMethodTile({
    required PaymentMethodType type,
    required String title,
    required String subtitle,
    required IconData icon,
  }) {
    final isSelected = _selectedMethod == type;
    return InkWell(
      onTap: () => setState(() => _selectedMethod = type),
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.surface : AppColors.neutral,
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: Border.all(
            color: isSelected ? AppColors.primary : AppColors.border,
            width: isSelected ? 1.5 : 1.0,
          ),
        ),
        child: Row(
          children: [
            Icon(icon, size: 22, color: isSelected ? AppColors.primary : AppColors.secondary),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: TextStyle(fontSize: 12, fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600)),
                  Text(subtitle, style: const TextStyle(fontSize: 10, color: AppColors.secondary)),
                ],
              ),
            ),
            Icon(
              isSelected ? Icons.radio_button_checked : Icons.radio_button_off,
              size: 20,
              color: isSelected ? AppColors.primary : AppColors.border,
            ),
          ],
        ),
      ),
    );
  }

  /// Step 2: Payment Simulator Screen (QRIS & Virtual Account)
  Widget _buildPaymentSimulator(double amount, String userPhone) {
    final isQris = _selectedMethod == PaymentMethodType.qris;
    final vaNumber = _getVaNumber(userPhone);
    final bankName = _selectedMethod == PaymentMethodType.vaBca ? 'BCA Virtual Account' : 'Mandiri Virtual Account';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              isQris ? 'QRIS' : 'Virtual Account',
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w400, fontFamily: 'PlayfairDisplay'),
            ),
            IconButton(
              icon: const Icon(Icons.close_rounded, size: 20),
              onPressed: () => Navigator.pop(context),
            ),
          ],
        ),
        const SizedBox(height: 8),

        // Countdown Timer Indicator
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          decoration: BoxDecoration(
            color: _remainingSeconds < 180 ? AppColors.tertiary.withValues(alpha: 0.1) : AppColors.surface,
            borderRadius: BorderRadius.circular(AppRadius.full),
            border: Border.all(color: _remainingSeconds < 180 ? AppColors.tertiary : AppColors.border),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.timer_outlined,
                size: 16,
                color: _remainingSeconds < 180 ? AppColors.tertiary : AppColors.primary,
              ),
              const SizedBox(width: 6),
              Text(
                'Sisa Waktu Bayar: ${_formatTimer(_remainingSeconds)}',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  fontFamily: 'monospace',
                  color: _remainingSeconds < 180 ? AppColors.tertiary : AppColors.primary,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // Total Tag
        Text(
          'Total Pembayaran',
          style: TextStyle(fontSize: 11, color: AppColors.secondary.withValues(alpha: 0.8)),
        ),
        const SizedBox(height: 2),
        Text(
          CurrencyConverter.format(amount),
          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, fontFamily: 'monospace', color: AppColors.primary),
        ),
        const SizedBox(height: 16),

        if (isQris) ...[
          // Scannable Real QR Code generated via QRServer API
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(AppRadius.lg),
              border: Border.all(color: AppColors.border, width: 1.5),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.05),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Column(
              children: [
                CachedNetworkImage(
                  imageUrl: ApiConstants.qrCodeUrl(_getQrisPayload(amount), size: 220),
                  width: 200,
                  height: 200,
                  fit: BoxFit.contain,
                  placeholder: (_, _) => const SizedBox(
                    width: 200,
                    height: 200,
                    child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
                  ),
                  errorWidget: (_, _, _) => const Icon(Icons.qr_code, size: 100),
                ),
                const SizedBox(height: 8),
                const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.qr_code_2, size: 16, color: AppColors.secondary),
                    SizedBox(width: 4),
                    Text(
                      'QRIS Nasional',
                      style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, letterSpacing: 1.0, color: AppColors.secondary),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            'Scan QR code di atas menggunakan m-BCA, GoPay, OVO, Dana, ShopeePay, atau aplikasi bank apa pun.',
            style: TextStyle(fontSize: 11, color: AppColors.secondary),
            textAlign: TextAlign.center,
          ),
        ] else ...[
          // Virtual Account View
          Container(
            padding: const EdgeInsets.all(16),
            width: double.infinity,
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
                    Text(bankName, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: AppColors.primary.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(AppRadius.sm),
                      ),
                      child: const Text('AUTO CHECK', style: TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: AppColors.primary)),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                const Text('Nomor Virtual Account:', style: TextStyle(fontSize: 11, color: AppColors.secondary)),
                const SizedBox(height: 4),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      vaNumber,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        fontFamily: 'monospace',
                        letterSpacing: 1.2,
                        color: AppColors.primary,
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.copy, size: 18, color: AppColors.primary),
                      tooltip: 'Salin Nomor VA',
                      onPressed: () {
                        Clipboard.setData(ClipboardData(text: vaNumber));
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            duration: Duration(seconds: 2),
                            content: Text('Nomor Virtual Account berhasil disalin ke clipboard!'),
                          ),
                        );
                      },
                    ),
                  ],
                ),
                const Divider(height: 16, color: AppColors.border),
                const Text('Petunjuk Transfer Virtual Account:', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
                const SizedBox(height: 4),
                const Text(
                  '1. Buka m-Banking atau ATM bank pilihan Anda.\n'
                  '2. Pilih menu Transfer > Virtual Account.\n'
                  '3. Tempelkan nomor VA di atas dan konfirmasi nama Hearts Collective.\n'
                  '4. Saldo akan otomatis bertambah secara real-time.',
                  style: TextStyle(fontSize: 11, color: AppColors.secondary, height: 1.4),
                ),
              ],
            ),
          ),
        ],

        const SizedBox(height: 16),

        if (_errorMessage != null) ...[
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppColors.neutral,
              borderRadius: BorderRadius.circular(AppRadius.sm),
              border: Border.all(color: AppColors.tertiary),
            ),
            child: Text(_errorMessage!, style: const TextStyle(fontSize: 12, color: AppColors.tertiary)),
          ),
          const SizedBox(height: 12),
        ],

        // Action Buttons
        ElevatedButton.icon(
          onPressed: _isLoading ? null : _handleSimulateSuccess,
          icon: _isLoading
              ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.neutral))
              : const Icon(Icons.check_circle_outline, size: 18),
          label: const Text('Saya Sudah Bayar'),
        ),
        const SizedBox(height: 8),

        OutlinedButton(
          onPressed: () {
            _countdownTimer?.cancel();
            setState(() {
              _isInSimulatorStep = false;
            });
          },
          child: const Text('Ubah Metode / Nominal'),
        ),
      ],
    );
  }
}
