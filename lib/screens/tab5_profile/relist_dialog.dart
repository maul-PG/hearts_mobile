import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_theme.dart';
import '../../providers/catalog_provider.dart';
import '../../providers/wallet_order_provider.dart';

class RelistDialog extends StatefulWidget {
  final Map<String, dynamic> product;

  const RelistDialog({super.key, required this.product});

  @override
  State<RelistDialog> createState() => _RelistDialogState();
}

class _RelistDialogState extends State<RelistDialog> {
  late TextEditingController _priceController;
  late TextEditingController _descController;
  late String _selectedCondition;
  bool _isSubmitting = false;
  String? _errorMessage;

  final List<String> _conditions = [
    'Mint 99%',
    'Like New',
    'Used - Very Good',
    'Used - Good',
    'Distressed Authentic',
    'Museum Grade',
  ];

  @override
  void initState() {
    super.initState();
    final currentPrice = (widget.product['priceIdr'] as num?)?.toDouble() ?? 0.0;
    _priceController = TextEditingController(text: currentPrice.toStringAsFixed(0));
    _descController = TextEditingController(text: widget.product['description'] ?? '');
    _selectedCondition = widget.product['conditionRating'] ?? 'Used - Very Good';
    if (!_conditions.contains(_selectedCondition)) {
      _selectedCondition = 'Used - Very Good';
    }
  }

  @override
  void dispose() {
    _priceController.dispose();
    _descController.dispose();
    super.dispose();
  }

  Future<void> _handleRelist() async {
    final price = double.tryParse(_priceController.text.trim());
    if (price == null || price <= 0) {
      setState(() => _errorMessage = 'Harga jual kembali harus lebih dari 0.');
      return;
    }

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    try {
      final pid = widget.product['id'] as String;
      final walletOrder = context.read<WalletOrderProvider>();
      final catalog = context.read<CatalogProvider>();

      await walletOrder.relistProduct(
        productId: pid,
        priceIdr: price,
        conditionRating: _selectedCondition,
        description: _descController.text.trim().isNotEmpty ? _descController.text.trim() : null,
      );

      await catalog.loadCatalog(); // Refresh catalog so relisted item appears

      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            backgroundColor: AppColors.statusSuccess,
            content: Text('Barang berhasil direlist (One-Click Relist) dan aktif kembali di katalog!'),
          ),
        );
      }
    } catch (e) {
      setState(() => _errorMessage = e.toString());
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppColors.neutral,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.md)),
      title: const Row(
        children: [
          Icon(Icons.repeat_rounded, size: 22, color: AppColors.primary),
          SizedBox(width: 8),
          Text(
            'ONE-CLICK RELIST',
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, letterSpacing: 1.5, fontFamily: 'serif'),
          ),
        ],
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Jual kembali "${widget.product['title']}". Riwayat rantai kepemilikan blockchain SHA-256 sebelumnya tetap terjaga.',
              style: const TextStyle(fontSize: 12, color: AppColors.secondary, height: 1.4),
            ),
            const SizedBox(height: 14),

            TextField(
              controller: _priceController,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Harga Jual Baru (IDR)',
                prefixText: 'Rp ',
              ),
            ),
            const SizedBox(height: 12),

            DropdownButtonFormField<String>(
              initialValue: _selectedCondition,
              decoration: const InputDecoration(labelText: 'Kondisi Terkini'),
              items: _conditions.map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(),
              onChanged: (val) => setState(() => _selectedCondition = val!),
            ),
            const SizedBox(height: 12),

            TextField(
              controller: _descController,
              maxLines: 2,
              decoration: const InputDecoration(labelText: 'Catatan Deskripsi Terbaru (Opsional)'),
            ),

            if (_errorMessage != null) ...[
              const SizedBox(height: 10),
              Text(_errorMessage!, style: const TextStyle(fontSize: 11, color: AppColors.tertiary)),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Batal', style: TextStyle(color: AppColors.secondary)),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            minimumSize: const Size(120, 42),
            padding: const EdgeInsets.symmetric(horizontal: 16),
          ),
          onPressed: _isSubmitting ? null : _handleRelist,
          child: _isSubmitting
              ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 1.5, color: AppColors.neutral))
              : const Text('Jual Kembali', style: TextStyle(fontSize: 12)),
        ),
      ],
    );
  }
}
