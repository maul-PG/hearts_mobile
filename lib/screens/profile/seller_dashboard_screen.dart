import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/api_constants.dart';
import '../../core/services/api_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/currency_converter.dart';
import '../../providers/auction_provider.dart';
import '../../providers/catalog_provider.dart';
import '../../providers/wallet_order_provider.dart';
import '../catalog/product_detail_screen.dart';
import 'auction_request_sheet.dart';
import 'my_auctions_screen.dart';
import 'public_profile_screen.dart';

class SellerDashboardScreen extends StatefulWidget {
  const SellerDashboardScreen({super.key});

  @override
  State<SellerDashboardScreen> createState() => _SellerDashboardScreenState();
}

class _SellerDashboardScreenState extends State<SellerDashboardScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  List<Map<String, dynamic>> _products = [];
  bool _isLoadingProducts = true;
  String? _productError;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _tabController.addListener(() {
      if (_tabController.index == 0 && _tabController.previousIndex != 0) {
        _loadProducts();
      }
    });
    _loadProducts();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadSellerOrders());
  }

  Future<void> _loadSellerOrders() async {
    try {
      await context.read<WalletOrderProvider>().loadOrders();
    } catch (_) {}
  }

  Map<String, dynamic>? _orderForProduct(WalletOrderProvider wallet, Map<String, dynamic> product) {
    for (final order in wallet.sellerOrders) {
      if (order['productId']?.toString() == product['id']?.toString()) return order;
    }
    return null;
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadProducts() async {
    setState(() {
      _isLoadingProducts = true;
      _productError = null;
    });
    try {
      final responses = await Future.wait([
        ApiService.get('${ApiConstants.myListings}?status=AVAILABLE'),
        ApiService.get('${ApiConstants.myListings}?status=IN_ESCROW'),
        ApiService.get('${ApiConstants.myListings}?status=SOLD'),
      ]);
      final products = <Map<String, dynamic>>[];
      for (final response in responses) {
        final data = response as Map<String, dynamic>?;
        final list = data?['products'];
        if (list is List) {
          products.addAll(
            list.map((item) => Map<String, dynamic>.from(item as Map)),
          );
        }
      }
      if (!mounted) return;
      setState(() {
        _products = products;
        _isLoadingProducts = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _isLoadingProducts = false;
        _productError = error.toString();
      });
    }
  }

  Future<void> _requestAuction(Map<String, dynamic> product) async {
    final request = await AuctionRequestSheet.show(context, product);
    if (request == null || !mounted) return;
    final auctionProvider = context.read<AuctionProvider>();
    final catalogProvider = context.read<CatalogProvider>();

    try {
      await auctionProvider.requestAuctionForProduct(
        productId: product['id'].toString(),
        proposedStartPrice: request['proposedStartPrice'] as double,
        note: request['note'] as String?,
      );
      await _loadProducts();
      if (!mounted) return;
      await catalogProvider.loadCatalog();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Produk masuk antrean review admin.')),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error.toString())));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        title: const Text(
          'DASHBOARD PENJUAL',
          style: TextStyle(fontSize: 13, letterSpacing: 1.5),
        ),
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(text: 'Penjualan'),
            Tab(text: 'Lelang'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [_buildSalesTab(), _buildAuctionTab()],
      ),
    );
  }

  Widget _buildSalesTab() {
    if (_isLoadingProducts) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_productError != null) {
      return Center(child: Text(_productError!, textAlign: TextAlign.center));
    }
    return RefreshIndicator(
      onRefresh: _loadProducts,
      child: _products.isEmpty
          ? ListView(
              children: const [
                SizedBox(height: 120),
                Center(child: Text('Belum ada barang jualan.')),
              ],
            )
          : ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: _products.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (_, index) => _productTile(_products[index]),
            ),
    );
  }

  Widget _productTile(Map<String, dynamic> product) {
    final catalog = context.watch<CatalogProvider>();
    final wallet = context.watch<WalletOrderProvider>();
    final buyerId = _orderForProduct(wallet, product)?['buyer']?['id']?.toString();
    final status = product['status']?.toString() ?? '-';
    final price = (product['priceIdr'] as num?)?.toDouble() ?? 0;
    final statusColor = switch (status) {
      'AVAILABLE' => AppColors.statusSuccess,
      'IN_ESCROW' => AppColors.statusWarning,
      _ => AppColors.secondary,
    };
    return Material(
      color: AppColors.neutral,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        side: const BorderSide(color: AppColors.border),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.sm),
              child: SizedBox(
                width: 88,
                height: 104,
                child: CachedNetworkImage(
                  imageUrl: ApiConstants.resolveImageUrl(product['imageUrl']),
                  fit: BoxFit.cover,
                  errorWidget: (_, _, _) =>
                      const Icon(Icons.broken_image_outlined),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: InkWell(
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => ProductDetailScreen(product: product),
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: statusColor.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(AppRadius.sm),
                        ),
                        child: Text(
                          _statusLabel(status),
                          style: TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.w700,
                            color: statusColor,
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        product['title']?.toString() ?? '-',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '${product['category'] ?? '-'} · ${product['size'] ?? '-'}',
                        style: const TextStyle(
                          fontSize: 10,
                          color: AppColors.secondary,
                        ),
                      ),
                      const SizedBox(height: 7),
                      Text(
                        CurrencyConverter.format(
                          price,
                          currency: catalog.selectedCurrency,
                          fxRates: catalog.fxRates,
                        ),
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 3),
                      const Text(
                        'Lihat detail',
                        style: TextStyle(
                          fontSize: 10,
                          color: AppColors.secondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            if (buyerId != null)
              IconButton(
                tooltip: 'Lihat profil pembeli',
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => PublicProfileScreen(userId: buyerId),
                  ),
                ),
                icon: const Icon(
                  Icons.person_search_outlined,
                  color: AppColors.secondary,
                ),
              ),
            if (status == 'AVAILABLE')
              IconButton(
                tooltip: 'Jadikan lelang',
                onPressed: () => _requestAuction(product),
                icon: const Icon(Icons.gavel_rounded, color: AppColors.primary),
              ),
          ],
        ),
      ),
    );
  }

  String _statusLabel(String status) => switch (status) {
    'AVAILABLE' => 'TERSEDIA',
    'IN_ESCROW' => 'DALAM TRANSAKSI',
    'SOLD' => 'TERJUAL',
    _ => status,
  };

  Widget _buildAuctionTab() {
    return const MyAuctionsScreen(embedded: true);
  }
}
