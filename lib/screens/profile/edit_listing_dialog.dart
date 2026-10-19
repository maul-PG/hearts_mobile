import 'package:flutter/material.dart';
import '../../core/constants/api_constants.dart';
import '../../core/services/api_service.dart';
import '../../core/theme/app_theme.dart';

class EditListingDialog extends StatefulWidget {
  final Map<String, dynamic> product;

  const EditListingDialog({super.key, required this.product});

  static Future<Map<String, dynamic>?> show(BuildContext context, Map<String, dynamic> product) {
    return showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => EditListingDialog(product: product),
    );
  }

  @override
  State<EditListingDialog> createState() => _EditListingDialogState();
}

class _EditListingDialogState extends State<EditListingDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleController;
  late final TextEditingController _priceController;
  late final TextEditingController _descController;
  String _conditionRating = '9/10 Like New';

  bool _isSaving = false;
  String? _errorMessage;

  final List<String> _conditionOptions = [
    '10/10 Brand New',
    '9/10 Like New',
    '8/10 Great Condition',
    '7/10 Vintage Wear',
    '6/10 Well Worn',
  ];

  @override
  void initState() {
    super.initState();
    final p = widget.product;
    _titleController = TextEditingController(text: p['title'] ?? '');
    _priceController = TextEditingController(
      text: ((p['priceIdr'] as num?)?.toInt() ?? 0).toString(),
    );
    _descController = TextEditingController(text: p['description'] ?? '');

    final existingRating = p['conditionRating'] as String?;
    if (existingRating != null && _conditionOptions.contains(existingRating)) {
      _conditionRating = existingRating;
    } else if (existingRating != null && existingRating.isNotEmpty) {
      _conditionOptions.insert(0, existingRating);
      _conditionRating = existingRating;
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _priceController.dispose();
    _descController.dispose();
    super.dispose();
  }

  Future<void> _handleSave() async {
    if (!_formKey.currentState!.validate()) return;

    final price = double.tryParse(_priceController.text.trim());
    if (price == null || price <= 0) {
      setState(() => _errorMessage = 'Harga harus berupa angka lebih dari 0.');
      return;
    }

    setState(() {
      _isSaving = true;
      _errorMessage = null;
    });

    try {
      final productId = widget.product['id'];
      final res = await ApiService.put(
        '${ApiConstants.products}/$productId',
        body: {
          'title': _titleController.text.trim(),
          'priceIdr': price,
          'description': _descController.text.trim(),
          'conditionRating': _conditionRating,
        },
      ) as Map<String, dynamic>?;

      if (mounted) {
        Navigator.pop(context, res?['product'] as Map<String, dynamic>? ?? res);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isSaving = false;
          _errorMessage = e.toString().replaceAll('Exception: ', '');
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.88,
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
      child: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Edit Barang',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.5,
                      fontFamily: 'PlayfairDisplay',
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded, size: 20),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              const Text(
                'Perbarui harga listing atau deskripsi detail untuk menarik minat calon pembeli.',
                style: TextStyle(fontSize: 11, color: AppColors.secondary),
              ),
              const SizedBox(height: 18),

              // Title
              TextFormField(
                controller: _titleController,
                decoration: const InputDecoration(
                  labelText: 'Judul Barang / Item Name',
                  prefixIcon: Icon(Icons.title_rounded, size: 18),
                ),
                validator: (val) =>
                    (val == null || val.trim().length < 3) ? 'Judul minimal 3 karakter' : null,
              ),
              const SizedBox(height: 14),

              // Price
              TextFormField(
                controller: _priceController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Harga Listing (IDR)',
                  prefixIcon: Icon(Icons.payments_outlined, size: 18),
                  prefixText: 'Rp ',
                ),
                validator: (val) {
                  if (val == null || val.trim().isEmpty) return 'Harga wajib diisi';
                  final numVal = double.tryParse(val.trim());
                  if (numVal == null || numVal <= 0) return 'Harga tidak valid';
                  return null;
                },
              ),
              const SizedBox(height: 14),

              // Condition Dropdown
              InputDecorator(
                decoration: const InputDecoration(
                  labelText: 'Kondisi Pakaian',
                  prefixIcon: Icon(Icons.verified_outlined, size: 18),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    value: _conditionRating,
                    isExpanded: true,
                    items: _conditionOptions.map((c) {
                      return DropdownMenuItem<String>(
                        value: c,
                        child: Text(c, style: const TextStyle(fontSize: 13)),
                      );
                    }).toList(),
                    onChanged: (val) {
                      if (val != null) setState(() => _conditionRating = val);
                    },
                  ),
                ),
              ),
              const SizedBox(height: 14),

              // Description
              TextFormField(
                controller: _descController,
                maxLines: 4,
                decoration: const InputDecoration(
                  labelText: 'Deskripsi & Kondisi Realistis',
                  alignLabelWithHint: true,
                  prefixIcon: Padding(
                    padding: EdgeInsets.only(bottom: 50),
                    child: Icon(Icons.description_outlined, size: 18),
                  ),
                ),
                validator: (val) =>
                    (val == null || val.trim().length < 5) ? 'Deskripsi minimal 5 karakter' : null,
              ),

              if (_errorMessage != null) ...[
                const SizedBox(height: 10),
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
                    style: const TextStyle(fontSize: 12, color: AppColors.tertiary),
                  ),
                ),
              ],
              const SizedBox(height: 18),

              ElevatedButton(
                onPressed: _isSaving ? null : _handleSave,
                style: ElevatedButton.styleFrom(
                  minimumSize: const Size(double.infinity, 44),
                  backgroundColor: AppColors.primary,
                  foregroundColor: AppColors.neutral,
                ),
                child: _isSaving
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.neutral),
                      )
                    : const Text(
                        'Perbarui Listing',
                        style: TextStyle(fontWeight: FontWeight.w700, letterSpacing: 1),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
