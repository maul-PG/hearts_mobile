import 'package:flutter/material.dart';
import '../../core/constants/catalog_categories.dart';
import '../../core/constants/product_sizes.dart';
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
  required List<ProductSizeGroup> sizeGroups,
  required Map<String, List<String>> sizeOptionsByCategory,
  required Map<String, String> categorySizeGroup,
  bool locationAvailable = false,
}) {
  return showModalBottomSheet<CatalogFilterDraft>(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder: (ctx) => _CatalogFilterSheet(
      initial: initial,
      sizeGroups: sizeGroups,
      sizeOptionsByCategory: sizeOptionsByCategory,
      categorySizeGroup: categorySizeGroup,
      locationAvailable: locationAvailable,
    ),
  );
}

class _CatalogFilterSheet extends StatefulWidget {
  const _CatalogFilterSheet({
    required this.initial,
    required this.sizeGroups,
    required this.sizeOptionsByCategory,
    required this.categorySizeGroup,
    required this.locationAvailable,
  });

  final CatalogFilterDraft initial;
  final List<ProductSizeGroup> sizeGroups;
  final Map<String, List<String>> sizeOptionsByCategory;
  final Map<String, String> categorySizeGroup;
  final bool locationAvailable;

  @override
  State<_CatalogFilterSheet> createState() => _CatalogFilterSheetState();
}

class _CatalogFilterSheetState extends State<_CatalogFilterSheet> {
  late String _category = widget.initial.category;
  late String _size = widget.initial.size;
  late String _sort = widget.initial.sort;
  late String _sizeGroupKey = _initialSizeGroupKey();

  static const List<Map<String, String>> _sortOptions = [
    {'label': 'Terbaru', 'value': 'latest'},
    {'label': 'Termurah', 'value': 'cheapest'},
    {'label': 'Terdekat (LBS)', 'value': 'nearest'},
  ];

  String _initialSizeGroupKey() {
    final categoryGroup = widget.categorySizeGroup[widget.initial.category];
    if (categoryGroup != null) return categoryGroup;

    if (widget.initial.size != 'All') {
      for (final group in widget.sizeGroups) {
        if (group.sizes.contains(widget.initial.size)) return group.key;
      }
    }

    return widget.sizeGroups.isNotEmpty ? widget.sizeGroups.first.key : 'APPAREL';
  }

  List<String> _sizesForGroup(String key) {
    for (final group in widget.sizeGroups) {
      if (group.key == key) return group.sizes;
    }
    return const [];
  }

  List<String> get _availableSizes {
    if (_category != 'All') {
      final options = widget.sizeOptionsByCategory[_category];
      if (options != null && options.isNotEmpty) return options;
      return _sizesForGroup(widget.categorySizeGroup[_category] ?? '');
    }
    return _sizesForGroup(_sizeGroupKey);
  }

  String get _activeGroupLabel {
    for (final group in widget.sizeGroups) {
      if (group.key == _sizeGroupKey) return group.label;
    }
    return 'Ukuran';
  }

  @override
  void initState() {
    super.initState();
    if (_size != 'All' && !_availableSizes.contains(_size)) {
      _size = 'All';
    }
  }

  void _selectCategory(String category) {
    setState(() {
      _category = category;
      final groupKey = widget.categorySizeGroup[category];
      if (groupKey != null) {
        _sizeGroupKey = groupKey;
      }
      if (_size != 'All' && !_availableSizes.contains(_size)) {
        _size = 'All';
      }
    });
  }

  void _selectSizeGroup(String key) {
    setState(() {
      _sizeGroupKey = key;
      if (_size != 'All' && !_sizesForGroup(key).contains(_size)) {
        _size = 'All';
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final sizeOptions = _availableSizes;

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
                children: kCatalogCategories.map((cat) {
                  return ChoiceChip(
                    label: Text(cat.label),
                    selected: _category == cat.value,
                    onSelected: (_) => _selectCategory(cat.value),
                  );
                }).toList(),
              ),
              if (_category == 'All') ...[
                const SizedBox(height: 12),
                const Text(
                  'Jenis Ukuran:',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.secondary),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: widget.sizeGroups.map((group) {
                    return ChoiceChip(
                      label: Text(group.label),
                      selected: _sizeGroupKey == group.key,
                      onSelected: (_) => _selectSizeGroup(group.key),
                    );
                  }).toList(),
                ),
              ],
              const SizedBox(height: 12),
              Text(
                _category == 'All' ? 'Ukuran ($_activeGroupLabel):' : 'Ukuran:',
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.secondary),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  ChoiceChip(
                    label: const Text('Semua Ukuran'),
                    selected: _size == 'All',
                    onSelected: (_) => setState(() => _size = 'All'),
                  ),
                  ...sizeOptions.map(
                    (size) => ChoiceChip(
                      label: Text(size),
                      selected: _size == size,
                      onSelected: (_) => setState(() => _size = size),
                    ),
                  ),
                ],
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
                          _sizeGroupKey = widget.sizeGroups.isNotEmpty
                              ? widget.sizeGroups.first.key
                              : 'APPAREL';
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
