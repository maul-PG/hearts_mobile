import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/services/hive_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/search_suggestions.dart';
import '../../providers/auth_provider.dart';
import '../../providers/catalog_provider.dart';
import '../../widgets/app_ui.dart';
import '../../widgets/preloved_product_grid.dart';
import 'filter_sheet.dart';
import 'visual_search_screen.dart';

/// Halaman pencarian dedicated.
///
/// Tiga kondisi tampilan:
/// 1. Query kosong — riwayat pencarian (bisa dihapus per item maupun semua).
/// 2. Sedang mengetik — rekomendasi pencarian (saran dari katalog, riwayat,
///    dan istilah populer) yang menggantikan riwayat.
/// 3. Query sudah disubmit — hasil pencarian beserta filter khusus halaman.
class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final _controller = TextEditingController();
  final _focusNode = FocusNode();
  List<String> _history = const [];

  /// Query yang sudah disubmit user. Null berarti belum ada pencarian yang
  /// dijalankan, jadi halaman menampilkan riwayat atau rekomendasi.
  String? _submittedQuery;

  @override
  void initState() {
    super.initState();
    final userId = context.read<AuthProvider>().currentUserId;
    if (userId != null) {
      _history = HiveService.getSearchHistory(userId);
    }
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
    final userId = context.read<AuthProvider>().currentUserId;
    if (userId != null) {
      if (!mounted) return;
      setState(() {
        _history = HiveService.getSearchHistory(userId);
      });
    }
  }

  Future<void> _deleteTerm(String term) async {
    final userId = context.read<AuthProvider>().currentUserId;
    if (userId != null) {
      await HiveService.removeSearchHistory(userId, term);
      _reloadHistory();
    }
  }

  Future<void> _clearAll() async {
    final userId = context.read<AuthProvider>().currentUserId;
    if (userId != null) {
      await HiveService.clearSearchHistory(userId);
      _reloadHistory();
    }
  }

  /// Jalankan pencarian: simpan ke riwayat, query backend, dan tampilkan hasil.
  void _submitQuery(String value) {
    final query = value.trim();
    if (query.isEmpty) return;
    _controller.text = query;
    _controller.selection = TextSelection.collapsed(offset: query.length);
    setState(() {
      _submittedQuery = query;
    });
    final catalog = context.read<CatalogProvider>();
    final userId = context.read<AuthProvider>().currentUserId;
    catalog.recordSearchHistory(query, userId ?? '');
    catalog.runSearch(query);
    _focusNode.unfocus();
  }

  /// Bersihkan input dan kembali ke tampilan riwayat.
  void _clearInput() {
    _controller.clear();
    setState(() {
      _submittedQuery = null;
    });
    final catalog = context.read<CatalogProvider>();
    catalog.clearSearch();
    if (catalog.hasSearchFilters) {
      catalog.runSearch('');
    }
    _focusNode.requestFocus();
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
      sizeGroups: catalog.sizeGroups,
      sizeOptionsByCategory: catalog.sizeOptionsByCategory,
      categorySizeGroup: catalog.categorySizeGroup,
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
    final typedQuery = _controller.text.trim();
    final showResults = _submittedQuery != null || catalog.hasSearchFilters;
    final showSuggestions = !showResults && typedQuery.length >= kMinSuggestionQueryLength;

    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded, size: 22),
          onPressed: () => Navigator.pop(context),
        ),
        titleSpacing: 4,
        title: SizedBox(
          height: 40,
          child: TextField(
            key: const Key('input_search_page'),
            controller: _controller,
            focusNode: _focusNode,
            textInputAction: TextInputAction.search,
            textAlignVertical: TextAlignVertical.center,
            style: const TextStyle(fontSize: 14, color: AppColors.primary),
            onChanged: (_) {
              // Ketikan baru memunculkan rekomendasi; hasil muncul setelah submit.
              setState(() {});
            },
            onSubmitted: _submitQuery,
            decoration: InputDecoration(
              hintText: 'Cari busana, brand, atau kategori...',
              hintStyle: const TextStyle(fontSize: 13, color: AppColors.secondary),
              hintMaxLines: 1,
              isDense: true,
              filled: true,
              fillColor: AppColors.neutral,
              contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              suffixIconConstraints: const BoxConstraints(minWidth: 36, minHeight: 36),
              suffixIcon: _controller.text.isNotEmpty
                  ? IconButton(
                      key: const Key('btn_clear_search_input'),
                      icon: const Icon(Icons.close_rounded, size: 18),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints.tightFor(width: 36, height: 36),
                      onPressed: _clearInput,
                    )
                  : null,
            ),
          ),
        ),
        actions: [
          IconButton(
            key: const Key('btn_visual_search'),
            tooltip: 'Cari dengan foto',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const VisualSearchScreen(),
                ),
              );
            },
            icon: const Icon(
              Icons.center_focus_strong_rounded,
              size: 20,
              color: AppColors.primary,
            ),
          ),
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
                : showSuggestions
                    ? _buildSuggestions(context, catalog, typedQuery)
                    : _buildHistory(context),
          ),
        ],
      ),
    );
  }

  // --- Riwayat pencarian ---

  Widget _buildHistory(BuildContext context) {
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
              onTap: () => _submitQuery(term),
            ),
          ),
      ],
    );
  }

  // --- Rekomendasi pencarian ---

  Widget _buildSuggestions(BuildContext context, CatalogProvider catalog, String typedQuery) {
    final suggestions = buildSearchSuggestions(
      catalog.products,
      query: typedQuery,
      history: _history,
    );

    if (suggestions.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.search_off_rounded, size: 40, color: AppColors.border),
              const SizedBox(height: AppSpacing.md),
              Text(
                'Tidak ada rekomendasi untuk "$typedQuery".',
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
        const Padding(
          padding: EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: Text(
            'Rekomendasi Pencarian',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w400,
              fontFamily: 'PlayfairDisplay',
              color: AppColors.primary,
            ),
          ),
        ),
        ...suggestions.asMap().entries.map(
          (entry) => _buildSuggestionTile(entry.key, entry.value, typedQuery),
        ),
      ],
    );
  }

  Widget _buildSuggestionTile(int index, SearchSuggestion suggestion, String typedQuery) {
    final query = typedQuery.toLowerCase();
    final text = suggestion.text;
    final matchIndex = text.toLowerCase().indexOf(query);

    final TextStyle baseStyle = const TextStyle(fontSize: 13, color: AppColors.primary);
    final TextStyle matchStyle = const TextStyle(
      fontSize: 13,
      color: AppColors.primary,
      fontWeight: FontWeight.w700,
    );

    final Widget label = matchIndex >= 0
        ? RichText(
            text: TextSpan(
              children: [
                TextSpan(text: text.substring(0, matchIndex), style: baseStyle),
                TextSpan(
                  text: text.substring(matchIndex, matchIndex + query.length),
                  style: matchStyle,
                ),
                TextSpan(text: text.substring(matchIndex + query.length), style: baseStyle),
              ],
            ),
          )
        : Text(text, style: baseStyle);

    return ListTile(
      key: Key('search_suggestion_$index'),
      dense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 0),
      leading: const Icon(Icons.north_west_rounded, size: 16, color: AppColors.secondary),
      title: label,
      trailing: Text(
        suggestion.type.toUpperCase(),
        style: const TextStyle(
          fontSize: 9,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.6,
          color: AppColors.secondary,
        ),
      ),
      onTap: () => _submitQuery(suggestion.text),
    );
  }

  // --- Hasil pencarian ---

  Widget _buildResults(BuildContext context, CatalogProvider catalog) {
    // Hasil belum sinkron dengan query yang disubmit (runSearch di-debounce).
    final isPending = _submittedQuery != null && catalog.searchQuery != _submittedQuery;
    if (catalog.isSearching || isPending) {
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
        PrelovedProductGrid(products: results),
      ],
    );
  }
}
