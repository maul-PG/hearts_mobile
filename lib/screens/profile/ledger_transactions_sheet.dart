import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/currency_converter.dart';
import '../../providers/wallet_order_provider.dart';

class LedgerTransactionsSheet extends StatefulWidget {
  const LedgerTransactionsSheet({super.key});

  @override
  State<LedgerTransactionsSheet> createState() => _LedgerTransactionsSheetState();
}

class _LedgerTransactionsSheetState extends State<LedgerTransactionsSheet> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<WalletOrderProvider>().loadWalletTransactions();
    });
  }

  @override
  Widget build(BuildContext context) {
    final wallet = context.watch<WalletOrderProvider>();
    final txs = wallet.transactions;

    return Container(
      height: MediaQuery.of(context).size.height * 0.75,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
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
                'RIWAYAT MUTASI HEARTS PAY',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, letterSpacing: 1.5, fontFamily: 'PlayfairDisplay'),
              ),
              IconButton(icon: const Icon(Icons.close_rounded, size: 20), onPressed: () => Navigator.pop(context)),
            ],
          ),
          const SizedBox(height: 4),
          const Text(
            'Catatan akuntansi in-app escrow ledger transaksi C2C dan simulasi saldo.',
            style: TextStyle(fontSize: 12, color: AppColors.secondary),
          ),
          const SizedBox(height: 16),

          if (txs.isEmpty)
            const Expanded(
              child: Center(
                child: Text('Belum ada riwayat transaksi.', style: TextStyle(color: AppColors.secondary)),
              ),
            )
          else
            Expanded(
              child: ListView.separated(
                itemCount: txs.length,
                separatorBuilder: (_, _) => const SizedBox(height: 10),
                itemBuilder: (context, index) {
                  final tx = txs[index];
                  final String type = tx['type'] ?? 'TOPUP';
                  final double amount = (tx['amountIdr'] as num?)?.toDouble() ?? 0.0;
                  final double after = (tx['balanceAfter'] as num?)?.toDouble() ?? 0.0;
                  final String desc = tx['description'] ?? '-';
                  final String date = tx['createdAt'] != null
                      ? tx['createdAt'].toString().substring(0, 10)
                      : '';

                  Color typeColor = AppColors.statusSuccess;
                  String typeLabel = type;
                  switch (type) {
                    case 'TOPUP':
                      typeColor = AppColors.statusSuccess;
                      typeLabel = 'TOP-UP';
                    case 'WITHDRAW':
                      typeColor = AppColors.secondary;
                      typeLabel = 'TARIK';
                    case 'ESCROW_HOLD':
                      typeColor = AppColors.statusWarning;
                      typeLabel = 'ESCROW';
                    case 'ESCROW_REFUND':
                      typeColor = Colors.blue.shade700;
                      typeLabel = 'REFUND';
                    case 'AUCTION_HOLD':
                      typeColor = AppColors.tertiary;
                      typeLabel = 'HOLD LELANG';
                    case 'AUCTION_REFUND':
                      typeColor = Colors.blue.shade600;
                      typeLabel = 'REFUND LELANG';
                    case 'AUCTION_RELEASE':
                      typeColor = AppColors.statusSuccess;
                      typeLabel = 'RELEASE HOLD';
                    case 'COMMISSION':
                      typeColor = AppColors.secondary;
                      typeLabel = 'KOMISI';
                    default:
                      typeColor = AppColors.secondary;
                  }

                  return Container(
                    padding: const EdgeInsets.all(12),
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
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: typeColor.withValues(alpha: 0.15),
                                borderRadius: BorderRadius.circular(AppRadius.sm),
                              ),
                              child: Text(
                                typeLabel,
                                style: TextStyle(fontSize: 9, fontWeight: FontWeight.w700, color: typeColor),
                              ),
                            ),
                            Text(date, style: const TextStyle(fontSize: 10, color: AppColors.secondary)),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(child: Text(desc, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500))),
                            Text(
                              (amount >= 0 ? '+ ' : '') + CurrencyConverter.format(amount),
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                fontFamily: 'monospace',
                                color: amount >= 0 ? AppColors.statusSuccess : AppColors.tertiary,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Saldo Akhir: ${CurrencyConverter.format(after)}',
                          style: const TextStyle(fontSize: 10, color: AppColors.secondary, fontFamily: 'monospace'),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}
