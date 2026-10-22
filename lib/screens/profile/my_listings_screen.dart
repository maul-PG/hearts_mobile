import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/api_constants.dart';
import '../../core/services/api_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/currency_converter.dart';
import '../../providers/catalog_provider.dart';
import '../../providers/auction_provider.dart';
import '../sell/sell_product_screen.dart';
import 'edit_listing_dialog.dart';

class MyListingsScreen extends StatefulWidget {
  const MyListingsScreen({super.key});

  @override
  State<MyListingsScreen> createState() => _MyListingsScreenState();
}

class _MyListingsScreenState extends State<MyListingsScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  final List<String> _statuses = ['AVAILABLE', 'IN_ESCROW', 'SOLD'];
  final Map<String, List<Map<String, dynamic>>> _listingsByStatus = {
    'AVAILABLE': [],
    'IN_ESCROW': [],
    'SOLD': [],
  };

  final Map<String, bool> _isLoadingByStatus = {
    'AVAILABLE': true,
    'IN_ESCROW': true,
    'SOLD': true,
  };

  final Map<String, String?> _errorByStatus = {
    'AVAILABLE': null,
    'IN_ESCROW': null,
    'SOLD': null,
  };

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _loadAllTabs();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  void _loadAllTabs() {
    for (final status in _statuses) {
      _fetchListingsForStatus(status);
    }
  }

  Future<void> _fetchListingsForStatus(String status) async {
    setState(() {
      _isLoadingByStatus[status] = true;
      _errorByStatus[status] = null;
    });

    try {
      final res = await ApiService.get(
        '${ApiConstants.myListings}?status=$status',
      ) as Map<String, dynamic>?;

      final products =
          (res?['products'] as List?)
              ?.map((e) => Map<String, dynamic>.from(e as Map))
              .toList() ??
          [];

      if (mounted) {
        setState(() {
          _listingsByStatus[status] = products;
          _isLoadingByStatus[status] = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoadingByStatus[status] = false;
          _errorByStatus[status] = 'Gagal memuat barang dagangan: $e';
        });
      }
    }
  }

  Future<void> _openEditModal(Map<String, dynamic> product) async {
    final updated = await EditListingDialog.show(context, product);
    if (updated != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: AppColors.statusSuccess,
          content: Text('Barang dagangan berhasil diperbarui.'),
        ),
      );
      // Reload current and active tabs
      _loadAllTabs();
    }
  }

  Future<void> _deleteListing(Map<String, dynamic> product) async {
    final String productId = product['id']?.toString() ?? '';
    final String title = product['title'] ?? 'Barang';

    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.neutral,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
        title: const Text(
          'Hapus Listing Barang',
          style: TextStyle(
            fontWeight: FontWeight.w700,
            fontFamily: 'PlayfairDisplay',
          ),
        ),
        content: Text(
          'Apakah Anda yakin ingin menghapus "$title" dari etalase barang jualan Anda? Tindakan ini tidak dapat dibatalkan.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text(
              'Batal',
              style: TextStyle(color: AppColors.secondary),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.tertiary,
              foregroundColor: AppColors.neutral,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Hapus Barang'),
          ),
        ],
      ),
    );

    if (confirm == true) {
      try {
        await ApiService.delete('${ApiConstants.products}/$productId');
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              backgroundColor: AppColors.statusSuccess,
              content: Text('Listing barang berhasil dihapus dari etalase.'),
            ),
          );
          _loadAllTabs();
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              backgroundColor: AppColors.tertiary,
              content: Text('Gagal menghapus produk: $e'),
            ),
          );
        }
      }
    }
  }

  Future<void> _requestAuction(Map<String, dynamic> product) async {
    final controller = TextEditingController(
      text: ((product['priceIdr'] as num?)?.toDouble() ?? 0).round().toString(),
    );
    final noteController = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.neutral,
        title: const Text('Ajukan ke Lelang', style: TextStyle(fontSize: 16)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: controller,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Usulan Harga Awal (IDR)',
                prefixText: 'Rp ',
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: noteController,
              maxLength: 255,
              decoration: const InputDecoration(
                labelText: 'Catatan untuk admin (opsional)',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Ajukan'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) {
      controller.dispose();
      noteController.dispose();
      return;
    }

    final price = double.tryParse(
      controller.text.replaceAll(RegExp(r'[^0-9]'), ''),
    );
    final note = noteController.text.trim();
    controller.dispose();
    noteController.dispose();
    if (price == null || price <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Harga awal lelang tidak valid.')),
      );
      return;
    }

    try {
      await context.read<AuctionProvider>().requestAuctionForProduct(
        productId: product['id'].toString(),
        proposedStartPrice: price,
        note: note.isEmpty ? null : note,
      );
      if (!mounted) return;
      await context.read<CatalogProvider>().loadCatalog();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Produk masuk antrean review admin.')),
      );
      _loadAllTabs();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        title: const Text('Barang Jualan Saya'),
        bottom: TabBar(
          controller: _tabController,
          labelColor: AppColors.primary,
          unselectedLabelColor: AppColors.secondary,
          indicatorColor: AppColors.primary,
          indicatorWeight: 2,
          labelStyle: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.5,
          ),
          unselectedLabelStyle: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w500,
          ),
          tabs: const [
            Tab(text: 'Aktif / Tersedia'),
            Tab(text: 'Dalam Transaksi'),
            Tab(text: 'Terjual'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildListingTab('AVAILABLE'),
          _buildListingTab('IN_ESCROW'),
          _buildListingTab('SOLD'),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          child: ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: AppColors.neutral,
              minimumSize: const Size(double.infinity, 46),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppRadius.md),
              ),
            ),
            onPressed: () async {
              await Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const SellProductScreen()),
              );
              _loadAllTabs();
            },
            icon: const Icon(Icons.add_photo_alternate_outlined, size: 20),
            label: const Text(
              '+ UNGGAH PAKAIAN PRELOVED BARU',
              style: TextStyle(fontWeight: FontWeight.w700, letterSpacing: 1),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildListingTab(String status) {
    final isLoading = _isLoadingByStatus[status] ?? false;
    final errorMessage = _errorByStatus[status];
    final items = _listingsByStatus[status] ?? [];

    if (isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (errorMessage != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                Icons.error_outline_rounded,
                size: 48,
                color: AppColors.tertiary,
              ),
              const SizedBox(height: 12),
              Text(
                errorMessage,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 13,
                  color: AppColors.secondary,
                ),
              ),
              const SizedBox(height: 16),
              OutlinedButton(
                onPressed: () => _fetchListingsForStatus(status),
                child: const Text('Muat Ulang'),
              ),
            ],
          ),
        ),
      );
    }

    if (items.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: const BoxDecoration(
                  color: AppColors.neutral,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  status == 'AVAILABLE'
                      ? Icons.checkroom_outlined
                      : status == 'IN_ESCROW'
                      ? Icons.hourglass_top_rounded
                      : Icons.inventory_2_outlined,
                  size: 44,
                  color: AppColors.secondary,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                status == 'AVAILABLE'
                    ? 'Belum Ada Barang Dagangan Aktif'
                    : status == 'IN_ESCROW'
                    ? 'Tidak Ada Transaksi Escrow Berjalan'
                    : 'Belum Ada Barang yang Terjual',
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  fontFamily: 'PlayfairDisplay',
                ),
              ),
              const SizedBox(height: 8),
              Text(
                status == 'AVAILABLE'
                    ? 'Mulai unggah pakaian kurasi dari lemari Anda ke etalase Hearts Collective.'
                    : status == 'IN_ESCROW'
                    ? 'Pesanan yang sedang dibayar atau dalam proses pengiriman kurir akan muncul di sini.'
                    : 'Koleksi pakaian yang telah lunas dan terbit blockchain passport tersimpan di sini.',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.secondary,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
      );
    }

    final catalog = context.watch<CatalogProvider>();
    final currency = catalog.selectedCurrency;
    final fxRates = catalog.fxRates;

    return RefreshIndicator(
      onRefresh: () => _fetchListingsForStatus(status),
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        itemCount: items.length,
        separatorBuilder: (_, _) => const SizedBox(height: 12),
        itemBuilder: (context, index) {
          final p = items[index];
          final String title = p['title'] ?? '-';
          final double priceIdr = (p['priceIdr'] as num?)?.toDouble() ?? 0.0;
          final String imageUrl = p['imageUrl'] ?? '';
          final String category = p['category'] ?? '';
          final String size = p['size'] ?? '';
          final String condition = p['conditionRating'] ?? '';
          final String pStatus = p['status'] ?? status;

          Color statusColor = AppColors.statusSuccess;
          String statusText = 'TERSEDIA';

          if (pStatus == 'IN_ESCROW') {
            statusColor = AppColors.statusWarning;
            statusText = 'DALAM ESCROW';
          } else if (pStatus == 'SOLD') {
            statusColor = AppColors.secondary;
            statusText = 'TERJUAL';
          }

          return Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.neutral,
              borderRadius: BorderRadius.circular(AppRadius.md),
              border: Border.all(color: AppColors.border),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Product Image
                ClipRRect(
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                  child: Container(
                    width: 76,
                    height: 76,
                    color: AppColors.surface,
                    child: imageUrl.isNotEmpty
                        ? CachedNetworkImage(
                            imageUrl: ApiConstants.resolveImageUrl(imageUrl),
                            fit: BoxFit.cover,
                            placeholder: (_, _) => const Center(
                              child: SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              ),
                            ),
                            errorWidget: (_, _, _) => const Icon(
                              Icons.broken_image_outlined,
                              color: AppColors.secondary,
                            ),
                          )
                        : const Icon(
                            Icons.checkroom_outlined,
                            color: AppColors.secondary,
                          ),
                  ),
                ),
                const SizedBox(width: 14),

                // Details & Actions
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: statusColor.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(AppRadius.sm),
                            ),
                            child: Text(
                              statusText,
                              style: TextStyle(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w700,
                                color: statusColor,
                                letterSpacing: 0.5,
                              ),
                            ),
                          ),
                          Text(
                            '$category • $size',
                            style: const TextStyle(
                              fontSize: 11,
                              color: AppColors.secondary,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        condition,
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppColors.secondary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        CurrencyConverter.format(
                          priceIdr,
                          currency: currency,
                          fxRates: fxRates,
                        ),
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: AppColors.primary,
                        ),
                      ),
                      const SizedBox(height: 8),

                      // Action Buttons
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 6,
                                ),
                                minimumSize: Size.zero,
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                side: const BorderSide(color: AppColors.border),
                              ),
                              onPressed: () => _openEditModal(p),
                              icon: const Icon(
                                Icons.edit_outlined,
                                size: 14,
                                color: AppColors.primary,
                              ),
                              label: const Text(
                                'Edit',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.primary,
                                ),
                              ),
                            ),
                          ),
                          if (pStatus == 'AVAILABLE') ...[
                            const SizedBox(width: 8),
                            Expanded(
                              child: OutlinedButton.icon(
                                style: OutlinedButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 6,
                                  ),
                                  minimumSize: Size.zero,
                                  tapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                  side: const BorderSide(
                                    color: AppColors.border,
                                  ),
                                ),
                                onPressed: () => _requestAuction(p),
                                icon: const Icon(
                                  Icons.gavel_outlined,
                                  size: 14,
                                  color: AppColors.primary,
                                ),
                                label: const Text(
                                  'Jadikan Lelang',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.primary,
                                  ),
                                ),
                              ),
                            ),
                            IconButton(
                              tooltip: 'Hapus barang',
                              onPressed: () => _deleteListing(p),
                              icon: const Icon(
                                Icons.delete_outline_rounded,
                                color: AppColors.tertiary,
                                size: 18,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
