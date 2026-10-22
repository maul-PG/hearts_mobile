import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/api_constants.dart';
import '../../core/services/api_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/currency_converter.dart';
import '../../providers/auction_provider.dart';
import '../../providers/catalog_provider.dart';
import 'my_auctions_screen.dart';
import 'my_listings_screen.dart';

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
    final priceController = TextEditingController(
      text: ((product['priceIdr'] as num?)?.toDouble() ?? 0).round().toString(),
    );
    final noteController = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.neutral,
        title: const Text('Jadikan Lelang', style: TextStyle(fontSize: 16)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: priceController,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Usulan harga awal (IDR)',
                prefixText: 'Rp ',
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: noteController,
              maxLength: 255,
              decoration: const InputDecoration(labelText: 'Catatan opsional'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Ajukan'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) {
      priceController.dispose();
      noteController.dispose();
      return;
    }
    final price = double.tryParse(
      priceController.text.replaceAll(RegExp(r'[^0-9]'), ''),
    );
    final note = noteController.text.trim();
    priceController.dispose();
    noteController.dispose();
    if (price == null || price <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Harga awal lelang tidak valid.')),
      );
      return;
    }

    try {
      final auctionProvider = context.read<AuctionProvider>();
      final catalogProvider = context.read<CatalogProvider>();
      await auctionProvider.requestAuctionForProduct(
        productId: product['id'].toString(),
        proposedStartPrice: price,
        note: note.isEmpty ? null : note,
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
        actions: [
          IconButton(
            tooltip: 'Kelola barang jualan',
            icon: const Icon(Icons.inventory_2_outlined),
            onPressed: () async {
              await Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const MyListingsScreen()),
              );
              if (mounted) await _loadProducts();
            },
          ),
        ],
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
    final status = product['status']?.toString() ?? '-';
    final price = (product['priceIdr'] as num?)?.toDouble() ?? 0;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.neutral,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 68,
            height: 68,
            child: CachedNetworkImage(
              imageUrl: ApiConstants.resolveImageUrl(product['imageUrl']),
              fit: BoxFit.cover,
              errorWidget: (_, _, _) => const Icon(Icons.broken_image_outlined),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  product['title']?.toString() ?? '-',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 3),
                Text(
                  '$status · ${CurrencyConverter.format(price, currency: catalog.selectedCurrency, fxRates: catalog.fxRates)}',
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppColors.secondary,
                  ),
                ),
                if (status == 'AVAILABLE')
                  TextButton.icon(
                    onPressed: () => _requestAuction(product),
                    style: TextButton.styleFrom(
                      padding: EdgeInsets.zero,
                      minimumSize: Size.zero,
                    ),
                    icon: const Icon(Icons.gavel_outlined, size: 14),
                    label: const Text(
                      'Jadikan Lelang',
                      style: TextStyle(fontSize: 11),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAuctionTab() {
    return const MyAuctionsScreen(embedded: true);
  }
}
