import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/services/biometric_service.dart';
import '../../core/services/notification_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/currency_converter.dart';
import '../../providers/auth_provider.dart';
import '../../providers/wallet_order_provider.dart';

/// Modal Bottom Sheet Tarik Saldo Dompet Hearts Pay (FR-67)
class WithdrawSheet extends StatefulWidget {
  const WithdrawSheet({super.key});

  @override
  State<WithdrawSheet> createState() => _WithdrawSheetState();
}

class _WithdrawSheetState extends State<WithdrawSheet> with SingleTickerProviderStateMixin {
  final _amountController = TextEditingController(text: '100000');
  final _accountNumberController = TextEditingController();
  final _accountHolderNameController = TextEditingController();

  late TabController _destinationTabController;
  String _selectedBank = 'BCA';
  String _selectedEWallet = 'GoPay';
  bool _isLoading = false;
  String? _errorMessage;

  final List<String> _banks = const ['BCA', 'Mandiri', 'BRI', 'BNI'];
  final List<String> _eWallets = const ['GoPay', 'OVO', 'DANA'];
  final List<double> _presetAmounts = const [50000, 100000, 500000];

  @override
  void initState() {
    super.initState();
    _destinationTabController = TabController(length: 2, vsync: this);
    _destinationTabController.addListener(() {
      if (mounted) setState(() {});
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      final user = context.read<AuthProvider>().currentUser;
      if (user != null) {
        final name = user['fullName'] ?? user['username'] ?? '';
        if (name.toString().isNotEmpty && _accountHolderNameController.text.isEmpty) {
          _accountHolderNameController.text = name.toString();
        }
        final phone = user['phone'] ?? '';
        if (phone.toString().isNotEmpty && _accountNumberController.text.isEmpty) {
          _accountNumberController.text = phone.toString();
        }
      }
    });
  }

  @override
  void dispose() {
    _destinationTabController.dispose();
    _amountController.dispose();
    _accountNumberController.dispose();
    _accountHolderNameController.dispose();
    super.dispose();
  }

  Future<void> _handleWithdraw(double currentBalance) async {
    final amount = double.tryParse(_amountController.text.trim()) ?? 0.0;

    if (amount < 10000) {
      setState(() => _errorMessage = 'Nominal penarikan minimal Rp10.000');
      return;
    }
    if (amount > currentBalance) {
      setState(() => _errorMessage = 'Saldo aktif tidak mencukupi untuk menarik ${CurrencyConverter.format(amount)}.');
      return;
    }
    final accountNumber = _accountNumberController.text.trim();
    if (accountNumber.isEmpty) {
      setState(() => _errorMessage = 'Nomor rekening atau nomor telepon tujuan wajib diisi.');
      return;
    }
    final accountHolder = _accountHolderNameController.text.trim();
    if (accountHolder.isEmpty) {
      setState(() => _errorMessage = 'Nama pemilik rekening wajib diisi.');
      return;
    }

    final walletOrder = context.read<WalletOrderProvider>();
    final auth = context.read<AuthProvider>();

    if (auth.biometricEnabled) {
      final bioSuccess = await BiometricService.authenticate(
        reason: 'Otorisasi penarikan saldo Hearts Pay sebesar ${CurrencyConverter.format(amount)}',
      );
      if (!bioSuccess) {
        if (mounted) {
          setState(() => _errorMessage = 'Verifikasi biometrik dibatalkan atau gagal. Penarikan belum diproses.');
        }
        return;
      }
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final isBank = _destinationTabController.index == 0;
      final destinationType = isBank ? 'BANK' : 'EWALLET';
      final destinationName = isBank ? _selectedBank : _selectedEWallet;

      await walletOrder.withdraw(
        amountIdr: amount,
        destinationType: destinationType,
        destinationName: destinationName,
        accountNumber: accountNumber,
        accountHolderName: accountHolder,
      );

      await auth.refreshProfile(); // Refresh profile balance

      await NotificationService.showInstantNotification(
        title: '💸 Penarikan Saldo Berhasil!',
        body: 'Dana sebesar ${CurrencyConverter.format(amount)} telah dicairkan ke $destinationName ($accountNumber) a.n. $accountHolder.',
      );

      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppColors.statusSuccess,
            content: Text('Penarikan ${CurrencyConverter.format(amount)} ke $destinationName berhasil diproses!'),
          ),
        );
      }
    } catch (e) {
      setState(() {
        _errorMessage = e.toString().replaceAll('Exception: ', '');
      });
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final double walletBalance = (auth.currentUser?['walletBalance'] as num?)?.toDouble() ?? 0.0;
    final amount = double.tryParse(_amountController.text.trim()) ?? 0.0;
    final isBank = _destinationTabController.index == 0;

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
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            // Header
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Tarik Saldo',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w400, fontFamily: 'PlayfairDisplay'),
                ),
                IconButton(
                  icon: const Icon(Icons.close_rounded, size: 20),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
            const SizedBox(height: 4),
            const Text(
              'Cairkan hasil penjualan preloved Anda ke rekening bank atau e-wallet tanpa potongan.',
              style: TextStyle(fontSize: 12, color: AppColors.secondary),
            ),
            const SizedBox(height: 16),

            // Active Balance Card
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.primary,
                borderRadius: BorderRadius.circular(AppRadius.md),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Saldo Aktif',
                        style: TextStyle(fontSize: 10, letterSpacing: 1.2, fontWeight: FontWeight.w600, color: AppColors.muted),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(AppRadius.sm),
                        ),
                        child: const Text('Bisa Ditarik', style: TextStyle(fontSize: 9, color: AppColors.neutral)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    CurrencyConverter.format(walletBalance),
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                      color: AppColors.neutral,
                      fontFamily: 'monospace',
                      letterSpacing: -0.5,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),

            // Nominal Input
            const Text(
              'NOMINAL PENARIKAN (IDR)',
              style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, letterSpacing: 1, color: AppColors.primary),
            ),
            const SizedBox(height: 6),
            TextField(
              controller: _amountController,
              keyboardType: TextInputType.number,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, fontFamily: 'monospace'),
              decoration: InputDecoration(
                prefixText: 'Rp ',
                prefixStyle: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: AppColors.primary),
                hintText: '10.000',
                filled: true,
                fillColor: AppColors.surface,
                contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(AppRadius.md), borderSide: const BorderSide(color: AppColors.border)),
                enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(AppRadius.md), borderSide: const BorderSide(color: AppColors.border)),
              ),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 10),

            // Quick Preset Buttons
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ..._presetAmounts.map((preset) {
                  final isSelected = amount == preset;
                  return ChoiceChip(
                    label: Text(
                      CurrencyConverter.format(preset),
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: isSelected ? AppColors.neutral : AppColors.primary,
                      ),
                    ),
                    selected: isSelected,
                    selectedColor: AppColors.primary,
                    backgroundColor: AppColors.surface,
                    onSelected: (val) {
                      if (val) {
                        setState(() {
                          _amountController.text = preset.toInt().toString();
                        });
                      }
                    },
                  );
                }),
                // Tarik Semua Preset
                ChoiceChip(
                  label: const Text(
                    'Tarik Semua',
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.neutral),
                  ),
                  selected: amount == walletBalance && walletBalance > 0,
                  selectedColor: AppColors.tertiary,
                  backgroundColor: AppColors.primary,
                  onSelected: (_) {
                    setState(() {
                      _amountController.text = walletBalance.toInt().toString();
                    });
                  },
                ),
              ],
            ),
            const SizedBox(height: 20),

            // Pilihan Tujuan Penarikan: Tab Bank vs E-Wallet
            const Text(
              'Tujuan Penarikan',
              style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, letterSpacing: 1, color: AppColors.primary),
            ),
            const SizedBox(height: 8),

            TabBar(
              controller: _destinationTabController,
              labelColor: AppColors.primary,
              unselectedLabelColor: AppColors.secondary,
              indicatorColor: AppColors.primary,
              indicatorSize: TabBarIndicatorSize.tab,
              tabs: const [
                Tab(text: 'Rekening Bank'),
                Tab(text: 'Dompet Digital / E-Wallet'),
              ],
            ),
            const SizedBox(height: 12),

            // Selector bank atau e-wallet
            if (isBank) ...[
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _banks.map((b) {
                  final isSel = _selectedBank == b;
                  return ChoiceChip(
                    avatar: Icon(Icons.account_balance_outlined, size: 16, color: isSel ? AppColors.neutral : AppColors.primary),
                    label: Text(
                      b,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: isSel ? AppColors.neutral : AppColors.primary,
                      ),
                    ),
                    selected: isSel,
                    selectedColor: AppColors.primary,
                    backgroundColor: AppColors.surface,
                    onSelected: (val) {
                      if (val) setState(() => _selectedBank = b);
                    },
                  );
                }).toList(),
              ),
            ] else ...[
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _eWallets.map((w) {
                  final isSel = _selectedEWallet == w;
                  return ChoiceChip(
                    avatar: Icon(Icons.phone_android_rounded, size: 16, color: isSel ? AppColors.neutral : AppColors.primary),
                    label: Text(
                      w,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: isSel ? AppColors.neutral : AppColors.primary,
                      ),
                    ),
                    selected: isSel,
                    selectedColor: AppColors.primary,
                    backgroundColor: AppColors.surface,
                    onSelected: (val) {
                      if (val) setState(() => _selectedEWallet = w);
                    },
                  );
                }).toList(),
              ),
            ],
            const SizedBox(height: 16),

            // Nomor Rekening / Nomor Telepon
            Text(
              isBank ? 'NOMOR REKENING TUJUAN' : 'NOMOR HANDPHONE TERDAFTAR',
              style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700, letterSpacing: 1, color: AppColors.primary),
            ),
            const SizedBox(height: 6),
            TextField(
              controller: _accountNumberController,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                hintText: isBank ? 'Contoh: 1234567890' : 'Contoh: 081234567890',
                filled: true,
                fillColor: AppColors.surface,
                contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(AppRadius.md), borderSide: const BorderSide(color: AppColors.border)),
                enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(AppRadius.md), borderSide: const BorderSide(color: AppColors.border)),
              ),
            ),
            const SizedBox(height: 14),

            // Nama Pemilik Rekening
            const Text(
              'Nama Lengkap Pemilik',
              style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, letterSpacing: 1, color: AppColors.primary),
            ),
            const SizedBox(height: 6),
            TextField(
              controller: _accountHolderNameController,
              decoration: InputDecoration(
                hintText: 'Sesuai buku tabungan / kartu identitas',
                filled: true,
                fillColor: AppColors.surface,
                contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(AppRadius.md), borderSide: const BorderSide(color: AppColors.border)),
                enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(AppRadius.md), borderSide: const BorderSide(color: AppColors.border)),
              ),
            ),
            const SizedBox(height: 16),

            // Error Message
            if (_errorMessage != null) ...[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.statusError.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                  border: Border.all(color: AppColors.statusError.withValues(alpha: 0.3)),
                ),
                child: Text(
                  _errorMessage!,
                  style: const TextStyle(color: AppColors.statusError, fontSize: 12, fontWeight: FontWeight.w500),
                ),
              ),
              const SizedBox(height: 16),
            ],

            // Submit Button
            SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: AppColors.neutral,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.md)),
                ),
                onPressed: _isLoading || walletBalance < 10000 ? null : () => _handleWithdraw(walletBalance),
                child: _isLoading
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(color: AppColors.neutral, strokeWidth: 2),
                      )
                    : Text(
                        'Konfirmasi Penarikan ${amount > 0 ? CurrencyConverter.format(amount) : ""}',
                        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
