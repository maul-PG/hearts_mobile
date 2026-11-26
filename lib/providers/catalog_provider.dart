import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../core/constants/api_constants.dart';
import '../core/constants/product_sizes.dart';
import '../core/services/api_service.dart';
import '../core/services/hive_service.dart';
import '../core/services/notification_service.dart';
import '../core/services/preferences_service.dart';
import '../core/utils/currency_converter.dart';

class CatalogProvider with ChangeNotifier {
  List<Map<String, dynamic>> _products = [];
  List<Map<String, dynamic>> _timedDropProducts = [];
  bool _isLoading = false;
  bool _isUsingCachedCatalog = false;
  String? _errorMessage;

  String _selectedCurrency = 'IDR';
  Map<String, dynamic> _fxRates = ApiConstants.defaultFxRates;
  Duration _serverTimeDiff = Duration.zero;
  String? _currentUserId;

  // Filter & Search states
  String _selectedCategory = 'All';
  String _selectedSize = 'All';
  String _selectedSort = 'latest';
  double? _userLat;
  double? _userLng;

  // Live search state — dipakai SearchScreen, terpisah dari filter katalog utama
  List<Map<String, dynamic>> _searchResults = [];
  bool _isSearching = false;
  String _searchQuery = '';

  // Filter khusus halaman pencarian (tidak memengaruhi katalog Explore)
  String _searchCategory = 'All';
  String _searchSize = 'All';
  String _searchSort = 'latest';

  // Pilihan ukuran per kategori untuk sheet filter dan form jual.
  List<ProductSizeGroup> _sizeGroups = kProductSizeGroups;
  Map<String, List<String>> _sizeOptionsByCategory =
      kDefaultSizeOptionsByCategory;
  Map<String, String> _categorySizeGroup = kCategorySizeGroup;

  Timer? _debounceTimer;

  // Getters
  List<Map<String, dynamic>> get products => _products;
  List<Map<String, dynamic>> get timedDropProducts => _timedDropProducts;
  bool get isLoading => _isLoading;
  bool get isUsingCachedCatalog => _isUsingCachedCatalog;
  String? get errorMessage => _errorMessage;
  String get selectedCurrency => _selectedCurrency;
  Map<String, dynamic> get fxRates => _fxRates;
  String get selectedCategory => _selectedCategory;
  String get selectedSize => _selectedSize;
  String get selectedSort => _selectedSort;

  // --- Live search (SearchScreen) ---

  /// Hasil pencarian live, terpisah dari katalog utama di Explore.
  List<Map<String, dynamic>> get searchResults => _searchResults;
  bool get isSearching => _isSearching;
  String get searchQuery => _searchQuery;

  /// Filter khusus pencarian — dipakai halaman Search.
  String get searchCategory => _searchCategory;
  String get searchSize => _searchSize;
  String get searchSort => _searchSort;

  /// True bila ada filter pencarian aktif (bukan nilai default).
  bool get hasSearchFilters =>
      _searchCategory != 'All' ||
      _searchSize != 'All' ||
      _searchSort != 'latest';

  /// Lokasi user tersedia (untuk urutan "Terdekat").
  bool get hasUserLocation => _userLat != null && _userLng != null;

  /// Daftar grup ukuran yang tersedia.
  List<ProductSizeGroup> get sizeGroups => _sizeGroups;

  /// Opsi ukuran per kategori dari backend.
  Map<String, List<String>> get sizeOptionsByCategory => _sizeOptionsByCategory;

  /// Pemetaan kategori ke grup ukuran.
  Map<String, String> get categorySizeGroup => _categorySizeGroup;

  /// Semua ukuran kanonik yang dikenal.
  List<String> get allSizes => [
    for (final group in _sizeGroups)
      for (final size in group.sizes) size,
  ];

  /// Opsi ukuran untuk kategori tertentu.
  List<String> sizeOptionsForCategory(String category) {
    final options = _sizeOptionsByCategory[category];
    if (options != null && options.isNotEmpty) return options;
    final groupKey = _categorySizeGroup[category];
    if (groupKey == null) return const [];
    for (final group in _sizeGroups) {
      if (group.key == groupKey) return group.sizes;
    }
    return const [];
  }

  /// Grup ukuran untuk kategori tertentu.
  ProductSizeGroup? sizeGroupForCategory(String category) {
    final groupKey = _categorySizeGroup[category];
    if (groupKey == null) return null;
    for (final group in _sizeGroups) {
      if (group.key == groupKey) return group;
    }
    return null;
  }

  /// True bila ukuran valid untuk kategori.
  bool isValidSizeForCategory(String category, String size) {
    return sizeOptionsForCategory(category).contains(size);
  }

  /// Returns current server-synchronized UTC time
  DateTime get currentServerTimeUtc {
    return DateTime.now().toUtc().add(_serverTimeDiff);
  }

  CatalogProvider() {
    _initCurrencyAndRates();
    loadCatalog();
  }

  void _initCurrencyAndRates() {
    // Currency will be loaded when user logs in via AuthProvider
    final cachedFx = HiveService.getFxRatesCache();
    if (cachedFx != null) {
      _fxRates = cachedFx;
    }
    _selectedCurrency = 'IDR'; // Default
  }

  void loadCurrencyForUser(String userId) {
    _currentUserId = userId;
    _selectedCurrency =
        PreferencesService.getSelectedCurrency(userId) ??
        HiveService.getSelectedCurrency(userId);
    notifyListeners();
  }

  Future<void> loadMetaAndFxRates() async {
    try {
      final data =
          await ApiService.get(ApiConstants.utilsMeta) as Map<String, dynamic>?;
      if (data != null) {
        if (data['fxRates'] != null) {
          _fxRates = Map<String, dynamic>.from(data['fxRates'] as Map);
          await HiveService.saveFxRatesCache(_fxRates);
        }
        if (data['serverTimeUtc'] != null) {
          final serverTime = DateTime.parse(data['serverTimeUtc'].toString());
          _serverTimeDiff = serverTime.difference(DateTime.now().toUtc());
        }
        final groups = (data['sizeGroups'] as List?)
            ?.whereType<Map>()
            .map((raw) {
              final group = Map<String, dynamic>.from(raw);
              final sizes =
                  (group['sizes'] as List?)
                      ?.map((size) => size.toString())
                      .toList() ??
                  const <String>[];
              return (
                key: group['key']?.toString() ?? '',
                label: group['label']?.toString() ?? '',
                sizes: sizes,
              );
            })
            .where((group) => group.key.isNotEmpty && group.sizes.isNotEmpty)
            .toList();
        if (groups != null && groups.isNotEmpty) {
          _sizeGroups = groups;
        }

        final options = data['sizeOptionsByCategory'] as Map?;
        if (options != null) {
          _sizeOptionsByCategory = options.map((key, value) {
            final sizes =
                (value as List?)?.map((size) => size.toString()).toList() ??
                const <String>[];
            return MapEntry(key.toString(), sizes);
          });
        }

        final categoryGroups = data['categorySizeGroup'] as Map?;
        if (categoryGroups != null) {
          _categorySizeGroup = categoryGroups.map(
            (key, value) => MapEntry(key.toString(), value.toString()),
          );
        }
        notifyListeners();
        return;
      }
    } catch (_) {
      // Backend request failed, fallback to public exchange API
    }

    // Direct fallback to GitHub Public Currency API (open.er-api.com & fallback)
    try {
      http.Response res = await http
          .get(Uri.parse(ApiConstants.publicExchangeRateApi))
          .timeout(const Duration(seconds: 4));
      if (res.statusCode != 200) {
        res = await http
            .get(Uri.parse(ApiConstants.publicExchangeRateApiFallback))
            .timeout(const Duration(seconds: 4));
      }
      if (res.statusCode == 200) {
        final body = jsonDecode(res.body) as Map<String, dynamic>;
        final rates = body['rates'] as Map<String, dynamic>?;
        if (rates != null) {
          _fxRates = {
            'IDR': 1.0,
            'USD':
                (rates['USD'] as num?)?.toDouble() ??
                ApiConstants.defaultFxRates['USD']!,
            'GBP':
                (rates['GBP'] as num?)?.toDouble() ??
                ApiConstants.defaultFxRates['GBP']!,
            'EUR':
                (rates['EUR'] as num?)?.toDouble() ??
                ApiConstants.defaultFxRates['EUR']!,
          };
          await HiveService.saveFxRatesCache(_fxRates);
          notifyListeners();
        }
      }
    } catch (_) {
      // Keep cached or default FX rates when fully offline
    }
  }

  Future<void> loadCatalog() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      await loadMetaAndFxRates();

      final queryParams = <String, String>{};
      if (_selectedCategory != 'All') {
        queryParams['category'] = _selectedCategory;
      }
      if (_selectedSize != 'All') {
        queryParams['size'] = _selectedSize;
      }
      if (_selectedSort.isNotEmpty) {
        queryParams['sort'] = _selectedSort;
      }
      if (_userLat != null && _userLng != null) {
        queryParams['lat'] = _userLat.toString();
        queryParams['lng'] = _userLng.toString();
      }

      final data = await ApiService.get(
        ApiConstants.products,
        queryParams: queryParams,
      ) as Map<String, dynamic>?;

      if (data != null && data['products'] != null) {
        final list = (data['products'] as List)
            .map((e) => Map<String, dynamic>.from(e as Map))
            .toList();

        _products = list;
        _isUsingCachedCatalog = false;

        // Extract timed drops
        _timedDropProducts = list
            .where((p) => p['isTimedDrop'] == true)
            .toList();

        // Offline Caching (FR-07): Cache first 20 products
        final cacheList = list.take(20).toList();
        await HiveService.saveCatalogCache(cacheList);

        // Price Drop Alert for Wishlist Holders (FR-56)
        final userId = _currentUserId;
        final wishlist = userId == null
            ? <Map<String, dynamic>>[]
            : HiveService.getWishlist(userId);
        if (wishlist.isNotEmpty) {
          bool updatedWishlist = false;
          for (final product in list) {
            final pid = product['id'];
            final freshPrice = (product['priceIdr'] as num?)?.toDouble();
            if (pid == null || freshPrice == null) continue;

            final idx = wishlist.indexWhere((w) => w['id'] == pid);
            if (idx != -1) {
              final oldPrice =
                  (wishlist[idx]['priceIdr'] as num?)?.toDouble() ?? 0.0;
              if (freshPrice < oldPrice) {
                final diff = oldPrice - freshPrice;
                await NotificationService.showInstantNotification(
                  title: '🔥 Penurunan Harga!',
                  body:
                      '${product['title']} turun harga menjadi ${CurrencyConverter.format(freshPrice)} (Hemat ${CurrencyConverter.format(diff)})!',
                  category: 'promo_drop',
                );
                wishlist[idx] = Map<String, dynamic>.from(wishlist[idx])
                  ..['priceIdr'] = freshPrice;
                updatedWishlist = true;
              }
            }
          }
          if (updatedWishlist && userId != null) {
            await HiveService.saveWishlist(userId, wishlist);
          }
        }
      }
    } catch (e) {
      // Offline fallback: load cached products from Hive
      final cached = HiveService.getCatalogCache();
      if (cached.isNotEmpty) {
        _products = cached;
        _timedDropProducts = cached
            .where((p) => p['isTimedDrop'] == true)
            .toList();
        _isUsingCachedCatalog = true;
      } else {
        _isUsingCachedCatalog = false;
        _errorMessage = e.toString();
      }
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  void setCurrency(String currency, String? userId) {
    if (_selectedCurrency != currency) {
      _selectedCurrency = currency;
      if (userId != null) {
        PreferencesService.setSelectedCurrency(userId, currency);
        HiveService.setSelectedCurrency(userId, currency);
      }
      notifyListeners();
    }
  }

  /// Jalankan pencarian live dengan filter khusus halaman Search.
  ///
  /// Query dan filter dikirim bersamaan ke backend sehingga hasil pencarian
  /// benar-benar menghormati kategori/ukuran/urutan yang dipilih. Bila query
  /// kosong tetapi filter aktif, katalog tersaring tetap ditampilkan.
  void runSearch(String query) {
    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: 400), () async {
      final q = query.trim();
      final hasFilters =
          _searchCategory != 'All' ||
          _searchSize != 'All' ||
          _searchSort != 'latest';

      if (q.isEmpty && !hasFilters) {
        _searchQuery = '';
        _searchResults = [];
        _isSearching = false;
        notifyListeners();
        return;
      }

      _searchQuery = q;
      _isSearching = true;
      notifyListeners();
      try {
        final queryParams = <String, String>{};
        if (q.isNotEmpty) queryParams['search'] = q;
        if (_searchCategory != 'All') queryParams['category'] = _searchCategory;
        if (_searchSize != 'All') queryParams['size'] = _searchSize;
        if (_searchSort.isNotEmpty) queryParams['sort'] = _searchSort;
        if (_userLat != null && _userLng != null) {
          queryParams['lat'] = _userLat.toString();
          queryParams['lng'] = _userLng.toString();
        }

        final data = await ApiService.get(
          ApiConstants.products,
          queryParams: queryParams,
        ) as Map<String, dynamic>?;
        if (data != null && data['products'] != null) {
          _searchResults = (data['products'] as List)
              .map((e) => Map<String, dynamic>.from(e as Map))
              .toList();
        } else {
          _searchResults = [];
        }
      } catch (_) {
        _searchResults = [];
      } finally {
        _isSearching = false;
        notifyListeners();
      }
    });
  }

  /// Terapkan filter khusus pencarian lalu jalankan ulang query aktif.
  void applySearchFilters({
    required String category,
    required String size,
    required String sort,
  }) {
    _searchCategory = category;
    _searchSize = size;
    _searchSort = sort;
    if (_searchSize != 'All' &&
        _searchCategory != 'All' &&
        !isValidSizeForCategory(_searchCategory, _searchSize)) {
      _searchSize = 'All';
    }
    notifyListeners();
    runSearch(_searchQuery);
  }

  /// Reset filter khusus pencarian.
  void resetSearchFilters() {
    _searchCategory = 'All';
    _searchSize = 'All';
    _searchSort = 'latest';
    notifyListeners();
    runSearch(_searchQuery);
  }

  /// Reset hasil pencarian live.
  void clearSearch() {
    _debounceTimer?.cancel();
    _searchQuery = '';
    _searchResults = [];
    _isSearching = false;
    notifyListeners();
  }

  /// Simpan query ke riwayat pencarian.
  void recordSearchHistory(String keyword, String userId) {
    final q = keyword.trim();
    if (q.isEmpty) return;
    HiveService.addSearchHistory(userId, q);
    notifyListeners();
  }

  void setCategory(String category) {
    if (_selectedCategory != category) {
      _selectedCategory = category;
      if (_selectedSize != 'All' &&
          !isValidSizeForCategory(category, _selectedSize)) {
        _selectedSize = 'All';
      }
      loadCatalog();
    }
  }

  void setSize(String size) {
    if (_selectedSize != size) {
      _selectedSize = size;
      loadCatalog();
    }
  }

  void setSort(String sort) {
    if (_selectedSort != sort) {
      _selectedSort = sort;
      loadCatalog();
    }
  }

  void setUserLocation(double lat, double lng) {
    _userLat = lat;
    _userLng = lng;
    if (_selectedSort == 'nearest') {
      loadCatalog();
    }
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    super.dispose();
  }
}
