import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/currency_converter.dart';
import '../../core/utils/time_converter.dart';
import '../../providers/catalog_provider.dart';

class CrossBorderSheet extends StatefulWidget {
  final double? initialPriceIdr;

  const CrossBorderSheet({super.key, this.initialPriceIdr});

  @override
  State<CrossBorderSheet> createState() => _CrossBorderSheetState();
}

class _CrossBorderSheetState extends State<CrossBorderSheet> {
  late TextEditingController _priceController;
  DateTime _selectedTime = DateTime.now().toUtc();

  @override
  void initState() {
    super.initState();
    final initial = widget.initialPriceIdr != null
        ? widget.initialPriceIdr!.toStringAsFixed(0)
        : '1500000';
    _priceController = TextEditingController(text: initial);
  }

  @override
  void dispose() {
    _priceController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final catalog = context.watch<CatalogProvider>();
    final fxRates = catalog.fxRates;

    final double priceIdr = double.tryParse(_priceController.text) ?? 0.0;
    final timezones = TimeConverter.formatIn4Timezones(_selectedTime);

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
                  'KALKULATOR LINTAS NEGARA',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.5,
                    fontFamily: 'serif',
                    color: AppColors.primary,
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close_rounded, size: 20),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
            const SizedBox(height: 8),
            const Text(
              'Simulasi konversi harga real-time di 4 mata uang dan jadwal rilis di 4 zona waktu (WIB, WITA, WIT, London).',
              style: TextStyle(fontSize: 12, color: AppColors.secondary, height: 1.4),
            ),
            const SizedBox(height: 16),

            // Input Nominal IDR
            TextField(
              controller: _priceController,
              keyboardType: TextInputType.number,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                labelText: 'Nominal Harga Acuan (IDR)',
                prefixText: 'Rp ',
                prefixStyle: TextStyle(fontWeight: FontWeight.w600, color: AppColors.primary),
              ),
            ),
            const SizedBox(height: 16),

            // 4 Currency Grid
            const Text(
              'KONVERSI 4 MATA UANG',
              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: AppColors.secondary, letterSpacing: 1),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(child: _buildCurrencyBox('IDR', CurrencyConverter.format(priceIdr, currency: 'IDR', fxRates: fxRates))),
                const SizedBox(width: 8),
                Expanded(child: _buildCurrencyBox('USD', CurrencyConverter.format(priceIdr, currency: 'USD', fxRates: fxRates))),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(child: _buildCurrencyBox('GBP', CurrencyConverter.format(priceIdr, currency: 'GBP', fxRates: fxRates))),
                const SizedBox(width: 8),
                Expanded(child: _buildCurrencyBox('EUR', CurrencyConverter.format(priceIdr, currency: 'EUR', fxRates: fxRates))),
              ],
            ),
            const SizedBox(height: 20),

            // 4 Timezone Grid
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'KONVERSI 4 ZONA WAKTU',
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: AppColors.secondary, letterSpacing: 1),
                ),
                TextButton.icon(
                  onPressed: () async {
                    final time = await showTimePicker(
                      context: context,
                      initialTime: TimeOfDay.fromDateTime(DateTime.now()),
                    );
                    if (time != null) {
                      final now = DateTime.now();
                      setState(() {
                        _selectedTime = DateTime.utc(
                          now.year,
                          now.month,
                          now.day,
                          time.hour - 7, // Adjust local WIB to UTC approximation
                          time.minute,
                        );
                      });
                    }
                  },
                  icon: const Icon(Icons.access_time_rounded, size: 14, color: AppColors.primary),
                  label: const Text('Pilih Jam', style: TextStyle(fontSize: 12, color: AppColors.primary)),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(AppRadius.md),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                children: [
                  _buildTimeRow('WIB (Jakarta)', timezones['WIB'] ?? ''),
                  const Divider(height: 12, color: AppColors.border),
                  _buildTimeRow('WITA (Makassar/Bali)', timezones['WITA'] ?? ''),
                  const Divider(height: 12, color: AppColors.border),
                  _buildTimeRow('WIT (Jayapura)', timezones['WIT'] ?? ''),
                  const Divider(height: 12, color: AppColors.border),
                  _buildTimeRow('London (GMT/BST)', timezones['London'] ?? '', isAccent: true),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCurrencyBox(String code, String value) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(code, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: AppColors.secondary)),
          const SizedBox(height: 2),
          Text(
            value,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              fontFamily: 'monospace',
              color: AppColors.primary,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  Widget _buildTimeRow(String label, String time, {bool isAccent = false}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: isAccent ? FontWeight.w600 : FontWeight.w400,
            color: isAccent ? AppColors.tertiary : AppColors.primary,
          ),
        ),
        Text(
          time,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            fontFamily: 'monospace',
            color: isAccent ? AppColors.tertiary : AppColors.primary,
          ),
        ),
      ],
    );
  }
}
