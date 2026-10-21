import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/api_constants.dart';
import '../../core/services/hive_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/currency_converter.dart';
import '../../providers/cart_wishlist_provider.dart';
import '../../providers/catalog_provider.dart';
import '../../widgets/app_ui.dart';
import 'filter_sheet.dart';
import 'product_detail_screen.dart';

/// Halaman pencarian dedicated.
///
/// Berisi riwayat pencarian (bisa dihapus per item maupun semua) dan
/// rekomendasi produk saat belum ada query. Hasil pencarian live tampil
/// di bawah input.
class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final _controller = TextEditingController();
  final _focusNode = FocusNode();
  List<String> _history = const [];

  @override
  void initState() {
    super.initState();
    _history = HiveService.getSearchHistory();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _focusNode.requestFocus();
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _reloadHistory() {
    if (!mounted) return;
    setState(() {
      _history = HiveService.getSearchHistory();
    });
  }

  Future<void> _deleteTerm(String term) async {
    await HiveService.removeSearchHistory(term);
    _reloadHistory();
  }

  Future<void> _clearAll() async {
    await HiveService.clearSearchHistory();
    _reloadHistory();
  }

  void _applyTerm(String term) {
    _controller.text = term;
    _controller.selection = TextSelection.collapsed(offset: term.length);
    final catalog = context.read<CatalogProvider>();
    catalog.recordSearchHistory(term);
    catalog.runSearch(term);
    setState(() {});
  }

  /// Buka sheet filter khusus pencarian dan terapkan hasilnya.
  Future<void> _openFilterSheet() async {
    final catalog = context.read<CatalogProvider>();
    final draft = await showCatalogFilterSheet(
      context,
      initial: CatalogFilterDraft(
        category: catalog.searchCategory,
        size: catalog.searchSize,
        sort: catalog.searchSort,
      ),
      locationAvailable: catalog.hasUserLocation,
    );
    if (draft == null || !mounted) return;
    catalog.applySearchFilters(
      category: draft.category,
      size: draft.size,
      sort: draft.sort,
    );
    catalog.runSearch(_controller.text);
  }

  String _sortLabel(String sort) {
    switch (sort) {
      case 'cheapest':
        return 'Termurah';
      case 'nearest':
        return 'Terdekat';
      default:
        return 'Terbaru';
    }
  }

  Widget _buildActiveFilters(CatalogProvider catalog) {
    final chips = <Widget>[];

    void addChip(String label, VoidCallback onTap) {
      chips.add(
        Padding(
          padding: const EdgeInsets.only(right: 8),
          child: ActionChip(
            label: Text(label, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
            onPressed: onTap,
            backgroundColor: AppColors.neutral,
            side: const BorderSide(color: AppColors.border),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.full)),
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 0),
          ),
        ),
      );
    }

    if (catalog.searchCategory != 'All') {
      addChip('Kategori: ${catalog.searchCategory}', _openFilterSheet);
    }
    if (catalog.searchSize != 'All') {
      addChip('Ukuran: ${catalog.searchSize}', _openFilterSheet);
    }
    if (catalog.searchSort != 'latest') {
      addChip(_sortLabel(catalog.searchSort), _openFilterSheet);
    }
    addChip('Reset Filter', () {
      context.read<CatalogProvider>().resetSearchFilters();
      context.read<CatalogProvider>().runSearch(_controller.text);
    });

    return Container(
      height: 44,
      width: double.infinity,
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(bottom: BorderSide(color: AppColors.border)),
      ),
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
        children: chips,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final catalog = context.watch<CatalogProvider>();
    final hasQuery = catalog.searchQuery.isNotEmpty;
    final showResults = hasQuery || catalog.hasSearchFilters;

    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded, size: 22),
          onPressed: () => Navigator.pop(context),
        ),
        titleSpacing: 0,
        title: TextField(
          key: const Key('input_search_page'),
          controller: _controller,
          focusNode: _focusNode,
          textInputAction: TextInputAction.search,
          onChanged: (val) {
            context.read<CatalogProvider>().runSearch(val);
            setState(() {});
          },
          onSubmitted: (val) {
            context.read<CatalogProvider>().recordSearchHistory(val);
          },
          decoration: InputDecoration(
            hintText: 'Cari busana, brand, atau kategori...',
            filled: false,
            border: InputBorder.none,
            enabledBorder: InputBorder.none,
            focusedBorder: InputBorder.none,
            contentPadding: EdgeInsets.zero,
            suffixIcon: _controller.text.isNotEmpty
                ? IconButton(
                    icon: const Icon(Icons.close_rounded, size: 18),
                    onPressed: () {
                      _controller.clear();
                      final provider = context.read<CatalogProvider>();
                      provider.clearSearch();
                      if (provider.hasSearchFilters) {
                        provider.runSearch('');
                      }
                      setState(() {});
                    },
                  )
                : null,
          ),
        ),
        actions: [
          IconButton(
            key: const Key('btn_search_filter'),
            tooltip: 'Filter & Urutkan',
            onPressed: _openFilterSheet,
            icon: SizedBox(
              width: 20,
              height: 20,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  const Icon(Icons.tune_rounded, size: 20, color: AppColors.primary),
                  if (catalog.hasSearchFilters)
                    Positioned(
                      right: -2,
                      top: -3,
                      child: Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: AppColors.tertiary,
                          shape: BoxShape.circle,
                          border: Border.all(color: AppColors.surface, width: 1.5),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Column(
        children: [
          if (catalog.hasSearchFilters) _buildActiveFilters(catalog),
          Expanded(
            child: showResults
                ? _buildResults(context, catalog)
                : _buildIdle(context, catalog),
          ),
        ],
      ),
    );
  }

  // --- Riwayat + rekomendasi ---

  Widget _buildIdle(BuildContext context, CatalogProvider catalog) {
    final cartWishlist = context.watch<CartWishlistProvider>();
    final recommendations = catalog.products;

    return ListView(
      padding: const EdgeInsets.only(bottom: 32),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 8, 4),
          child: Row(
            children: [
              const Expanded(
                child: Text(
                  'Riwayat Pencarian',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w400,
                    fontFamily: 'PlayfairDisplay',
                    color: AppColors.primary,
                  ),
                ),
              ),
              if (_history.isNotEmpty)
                TextButton(
                  key: const Key('btn_clear_search_history'),
                  onPressed: _clearAll,
                  child: const Text(
                    'Hapus Semua',
                    style: TextStyle(fontSize: 12, color: AppColors.secondary),
                  ),
                ),
            ],
          ),
        ),
        if (_history.isEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.neutral,
                borderRadius: BorderRadius.circular(AppRadius.md),
                border: Border.all(color: AppColors.border),
              ),
              child: const Text(
                'Belum ada riwayat pencarian. Cari busana preloved favoritmu dan akan muncul di sini.',
                style: TextStyle(fontSize: 12, color: AppColors.secondary, height: 1.4),
              ),
            ),
          )
        else
          ..._history.map(
            (term) => ListTile(
              dense: true,
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
              leading: const Icon(Icons.history_rounded, size: 18, color: AppColors.secondary),
              title: Text(
                term,
                style: const TextStyle(fontSize: 13, color: AppColors.primary),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              trailing: IconButton(
                key: Key('btn_delete_history_$term'),
                icon: const Icon(Icons.close_rounded, size: 16, color: AppColors.secondary),
                tooltip: 'Hapus',
                onPressed: () => _deleteTerm(term),
              ),
              onTap: () => _applyTerm(term),
            ),
          ),

        if (recommendations.isNotEmpty) ...[
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 20, 16, 8),
            child: Text(
              'Rekomendasi Untukmu',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w400,
                fontFamily: 'PlayfairDisplay',
                color: AppColors.primary,
              ),
            ),
          ),
          GridView.builder(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              childAspectRatio: 0.62,
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
            ),
            itemCount: recommendations.length,
            itemBuilder: (context, index) {
              final p = recommendations[index];
              final pid = p['id'] ?? '';
              final isWish = cartWishlist.isWishlisted(pid);
              final imageUrl = ApiConstants.resolveImageUrl(p['imageUrl']);
              final double priceIdr = (p['priceIdr'] as num?)?.toDouble() ?? 0.0;
              final String condition = p['conditionRating'] ?? '';
              final String title = p['title'] ?? '';

              return GestureDetector(
                key: Key('search_recommendation_$index'),
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => ProductDetailScreen(product: p)),
                  );
                },
                child: Container(
                  decoration: BoxDecoration(
                    color: AppColors.neutral,
                    borderRadius: BorderRadius.circular(AppRadius.md),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Stack(
                          children: [
                            ClipRRect(
                              borderRadius: const BorderRadius.vertical(top: Radius.circular(AppRadius.md)),
                              child: CachedNetworkImage(
                                imageUrl: imageUrl,
                                width: double.infinity,
                                height: double.infinity,
                                fit: BoxFit.cover,
                                errorWidget: (_, _, _) => const Center(child: Icon(Icons.broken_image)),
                              ),
                            ),
                            Positioned(
                              top: 6,
                              right: 6,
                              child: GestureDetector(
                                onTap: () => cartWishlist.toggleWishlist(p),
                                child: Container(
                                  padding: const EdgeInsets.all(5),
                                  decoration: BoxDecoration(
                                    color: AppColors.neutral.withValues(alpha: 0.85),
                                    shape: BoxShape.circle,
                                  ),
                                  child: Icon(
                                    isWish ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                                    size: 15,
                                    color: isWish ? AppColors.tertiary : AppColors.primary,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.all(10),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              condition,
                              style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: AppColors.secondary),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              title,
                              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              CurrencyConverter.format(
                                priceIdr,
                                currency: catalog.selectedCurrency,
                                fxRates: catalog.fxRates,
                              ),
                              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, fontFamily: 'monospace'),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ],
      ],
    );
  }

  // --- Hasil pencarian ---

  Widget _buildResults(BuildContext context, CatalogProvider catalog) {
    if (catalog.isSearching) {
      return const Center(child: BrandedLoader(label: 'Mencari busana'));
    }

    final results = catalog.searchResults;
    final hasQuery = catalog.searchQuery.isNotEmpty;
    if (results.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.search_off_rounded, size: 40, color: AppColors.border),
              const SizedBox(height: AppSpacing.md),
              Text(
                hasQuery
                    ? 'Tidak ada busana untuk "${catalog.searchQuery}".'
                    : 'Tidak ada busana untuk filter ini.',
                textAlign: TextAlign.center,
                style: AppTypography.bodyMuted,
              ),
            ],
          ),
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.only(bottom: 32),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Text(
            hasQuery
                ? '${results.length} busana untuk "${catalog.searchQuery}"'
                : '${results.length} busana tersaring',
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AppColors.primary,
            ),
          ),
        ),
        GridView.builder(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            childAspectRatio: 0.62,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
          ),
          itemCount: results.length,
          itemBuilder: (context, index) {
            final p = results[index];
            final imageUrl = ApiConstants.resolveImageUrl(p['imageUrl']);
            final double priceIdr = (p['priceIdr'] as num?)?.toDouble() ?? 0.0;
            final String condition = p['conditionRating'] ?? '';
            final String title = p['title'] ?? '';

            return GestureDetector(
              key: Key('search_result_$index'),
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => ProductDetailScreen(product: p)),
                );
              },
              child: Container(
                decoration: BoxDecoration(
                  color: AppColors.neutral,
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  border: Border.all(color: AppColors.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: ClipRRect(
                        borderRadius: const BorderRadius.vertical(top: Radius.circular(AppRadius.md)),
                        child: CachedNetworkImage(
                          imageUrl: imageUrl,
                          width: double.infinity,
                          height: double.infinity,
                          fit: BoxFit.cover,
                          errorWidget: (_, _, _) => const Center(child: Icon(Icons.broken_image)),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            condition,
                            style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: AppColors.secondary),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            title,
                            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            CurrencyConverter.format(
                              priceIdr,
                              currency: catalog.selectedCurrency,
                              fxRates: catalog.fxRates,
                            ),
                            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, fontFamily: 'monospace'),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}
