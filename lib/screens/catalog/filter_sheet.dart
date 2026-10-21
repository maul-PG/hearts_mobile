import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';

/// Hasil draft filter katalog.
class CatalogFilterDraft {
  const CatalogFilterDraft({
    required this.category,
    required this.size,
    required this.sort,
  });

  final String category;
  final String size;
  final String sort;

  CatalogFilterDraft copyWith({
    String? category,
    String? size,
    String? sort,
  }) {
    return CatalogFilterDraft(
      category: category ?? this.category,
      size: size ?? this.size,
      sort: sort ?? this.sort,
    );
  }
}

/// Bottom sheet filter & urutkan katalog.
///
/// Nilai draft dipilih dulu (bisa kategori + ukuran sekaligus), baru
/// diterapkan lewat tombol "Terapkan" supaya tidak perlu membuka sheet
/// berulang kali.
Future<CatalogFilterDraft?> showCatalogFilterSheet(
  BuildContext context, {
  required CatalogFilterDraft initial,
  bool locationAvailable = false,
}) {
  return showModalBottomSheet<CatalogFilterDraft>(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder: (ctx) => _CatalogFilterSheet(
      initial: initial,
      locationAvailable: locationAvailable,
    ),
  );
}

class _CatalogFilterSheet extends StatefulWidget {
  const _CatalogFilterSheet({
    required this.initial,
    required this.locationAvailable,
  });

  final CatalogFilterDraft initial;
  final bool locationAvailable;

  @override
  State<_CatalogFilterSheet> createState() => _CatalogFilterSheetState();
}

class _CatalogFilterSheetState extends State<_CatalogFilterSheet> {
  late String _category = widget.initial.category;
  late String _size = widget.initial.size;
  late String _sort = widget.initial.sort;

  static const List<String> _categories = [
    'All',
    'Tops',
    'Outerwear',
    'Pants',
    'Footwear',
    'Archive',
  ];

  static const List<String> _sizes = ['All', 'S', 'M', 'L', 'XL'];

  static const List<Map<String, String>> _sortOptions = [
    {'label': 'Terbaru', 'value': 'latest'},
    {'label': 'Termurah', 'value': 'cheapest'},
    {'label': 'Terdekat (LBS)', 'value': 'nearest'},
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
      decoration: const BoxDecoration(
        color: AppColors.neutral,
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.lg)),
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Filter & Urutkan',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w400,
                      fontFamily: 'PlayfairDisplay',
                      color: AppColors.primary,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, size: 20),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              const Text(
                'Kategori:',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.secondary),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: _categories.map((cat) {
                  return ChoiceChip(
                    label: Text(cat),
                    selected: _category == cat,
                    onSelected: (_) => setState(() => _category = cat),
                  );
                }).toList(),
              ),
              const SizedBox(height: 12),
              const Text(
                'Ukuran:',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.secondary),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: _sizes.map((s) {
                  return ChoiceChip(
                    label: Text(s),
                    selected: _size == s,
                    onSelected: (_) => setState(() => _size = s),
                  );
                }).toList(),
              ),
              const SizedBox(height: 12),
              const Text(
                'Urutkan:',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.secondary),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: _sortOptions.map((item) {
                  final isNearest = item['value'] == 'nearest';
                  final isEnabled = !isNearest || widget.locationAvailable;
                  return Tooltip(
                    message: isEnabled ? '' : 'Lokasi belum aktif, urutan terdekat tidak tersedia',
                    child: ChoiceChip(
                      label: Text(item['label']!),
                      selected: _sort == item['value'],
                      onSelected: isEnabled
                          ? (_) => setState(() => _sort = item['value']!)
                          : null,
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: TextButton(
                      onPressed: () {
                        setState(() {
                          _category = 'All';
                          _size = 'All';
                          _sort = 'latest';
                        });
                      },
                      style: TextButton.styleFrom(
                        foregroundColor: AppColors.secondary,
                        minimumSize: const Size(0, 44),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.md)),
                      ),
                      child: const Text('Reset', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: ElevatedButton(
                      key: const Key('btn_apply_filter'),
                      onPressed: () {
                        Navigator.pop(
                          context,
                          CatalogFilterDraft(
                            category: _category,
                            size: _size,
                            sort: _sort,
                          ),
                        );
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: AppColors.neutral,
                        minimumSize: const Size(0, 44),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.md)),
                      ),
                      child: const Text(
                        'Terapkan',
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
