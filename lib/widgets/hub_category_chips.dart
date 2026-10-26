import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/constants/catalog_categories.dart';
import '../core/theme/app_theme.dart';
import '../providers/catalog_provider.dart';

/// Pilihan kategori yang memfilter katalog di halaman Home.
///
/// Nilai filter memakai nilai asli backend ("All"), label yang ditampilkan
/// sudah Bahasa Indonesia ("Semua").
class HubCategoryChips extends StatelessWidget {
  const HubCategoryChips({super.key});

  @override
  Widget build(BuildContext context) {
    final catalog = context.watch<CatalogProvider>();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(16, 20, 16, 0),
          child: Text(
            'Selected Category',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w400,
              fontFamily: 'PlayfairDisplay',
              color: AppColors.primary,
            ),
          ),
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 32,
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            scrollDirection: Axis.horizontal,
            itemCount: kCatalogCategories.length,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (context, index) {
              final category = kCatalogCategories[index];
              final isSelected = catalog.selectedCategory == category.value;
              return ChoiceChip(
                label: Text(category.label),
                selected: isSelected,
                showCheckmark: false,
                visualDensity: VisualDensity.compact,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                side: BorderSide(
                  color: isSelected ? AppColors.primary : AppColors.border,
                  width: 1,
                ),
                onSelected: (_) => catalog.setCategory(category.value),
              );
            },
          ),
        ),
      ],
    );
  }
}
