import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../core/constants/api_constants.dart';
import '../core/services/api_service.dart';
import '../core/services/hive_service.dart';
import '../core/services/notification_service.dart';
import '../core/utils/currency_converter.dart';

class CatalogProvider with ChangeNotifier {
  List<Map<String, dynamic>> _products = [];
  List<Map<String, dynamic>> _timedDropProducts = [];
  bool _isLoading = false;
  String? _errorMessage;

  String _selectedCurrency = 'IDR';
  Map<String, dynamic> _fxRates = ApiConstants.defaultFxRates;
  Duration _serverTimeDiff = Duration.zero;

  // Filter & Search states
  String _searchKeyword = '';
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

  Timer? _debounceTimer;

  // Getters
  List<Map<String, dynamic>> get products => _products;
  List<Map<String, dynamic>> get timedDropProducts => _timedDropProducts;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  String get selectedCurrency => _selectedCurrency;
  Map<String, dynamic> get fxRates => _fxRates;
  String get searchKeyword => _searchKeyword;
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
      _searchCategory != 'All' || _searchSize != 'All' || _searchSort != 'latest';

  /// Lokasi user tersedia (untuk urutan "Terdekat").
  bool get hasUserLocation => _userLat != null && _userLng != null;

  /// Returns current server-synchronized UTC time
  DateTime get currentServerTimeUtc {
    return DateTime.now().toUtc().add(_serverTimeDiff);
  }

  CatalogProvider() {
    _initCurrencyAndRates();
    loadCatalog();
  }

  void _initCurrencyAndRates() {
    _selectedCurrency = HiveService.getSelectedCurrency();
    final cachedFx = HiveService.getFxRatesCache();
    if (cachedFx != null) {
      _fxRates = cachedFx;
    }
  }

  Future<void> loadMetaAndFxRates() async {
    try {
      final data = await ApiService.get(ApiConstants.utilsMeta) as Map<String, dynamic>?;
      if (data != null) {
        if (data['fxRates'] != null) {
          _fxRates = Map<String, dynamic>.from(data['fxRates'] as Map);
          await HiveService.saveFxRatesCache(_fxRates);
        }
        if (data['serverTimeUtc'] != null) {
          final serverTime = DateTime.parse(data['serverTimeUtc'].toString());
          _serverTimeDiff = serverTime.difference(DateTime.now().toUtc());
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
            'USD': (rates['USD'] as num?)?.toDouble() ?? ApiConstants.defaultFxRates['USD']!,
            'GBP': (rates['GBP'] as num?)?.toDouble() ?? ApiConstants.defaultFxRates['GBP']!,
            'EUR': (rates['EUR'] as num?)?.toDouble() ?? ApiConstants.defaultFxRates['EUR']!,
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
      if (_searchKeyword.isNotEmpty) {
        queryParams['search'] = _searchKeyword;
      }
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

        // Extract timed drops
        _timedDropProducts = list.where((p) => p['isTimedDrop'] == true).toList();

        // Offline Caching (FR-07): Cache first 20 products
        final cacheList = list.take(20).toList();
        await HiveService.saveCatalogCache(cacheList);

        // Price Drop Alert for Wishlist Holders (FR-56)
        final wishlist = HiveService.getWishlist();
        if (wishlist.isNotEmpty) {
          bool updatedWishlist = false;
          for (final product in list) {
            final pid = product['id'];
            final freshPrice = (product['priceIdr'] as num?)?.toDouble();
            if (pid == null || freshPrice == null) continue;

            final idx = wishlist.indexWhere((w) => w['id'] == pid);
            if (idx != -1) {
              final oldPrice = (wishlist[idx]['priceIdr'] as num?)?.toDouble() ?? 0.0;
              if (freshPrice < oldPrice) {
                final diff = oldPrice - freshPrice;
                await NotificationService.showInstantNotification(
                  title: '🔥 Penurunan Harga!',
                  body: '${product['title']} turun harga menjadi ${CurrencyConverter.format(freshPrice)} (Hemat ${CurrencyConverter.format(diff)})!',
                );
                wishlist[idx] = Map<String, dynamic>.from(wishlist[idx])..['priceIdr'] = freshPrice;
                updatedWishlist = true;
              }
            }
          }
          if (updatedWishlist) {
            await HiveService.saveWishlist(wishlist);
          }
        }
      }
    } catch (e) {
      // Offline fallback: load cached products from Hive
      final cached = HiveService.getCatalogCache();
      if (cached.isNotEmpty) {
        _products = cached;
        _timedDropProducts = cached.where((p) => p['isTimedDrop'] == true).toList();
      } else {
        _errorMessage = e.toString();
      }
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  void setCurrency(String currency) {
    if (_selectedCurrency != currency) {
      _selectedCurrency = currency;
      HiveService.setSelectedCurrency(currency);
      notifyListeners();
    }
  }

  void onSearchChanged(String query) {
    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: 400), () {
      _searchKeyword = query.trim();
      if (_searchKeyword.isNotEmpty) {
        HiveService.addSearchHistory(_searchKeyword);
      }
      loadCatalog();
    });
  }

  void selectSearchHistory(String keyword) {
    _searchKeyword = keyword.trim();
    loadCatalog();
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
      final hasFilters = _searchCategory != 'All' ||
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
  void recordSearchHistory(String keyword) {
    final q = keyword.trim();
    if (q.isEmpty) return;
    HiveService.addSearchHistory(q);
    notifyListeners();
  }

  void setCategory(String category) {
    if (_selectedCategory != category) {
      _selectedCategory = category;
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
