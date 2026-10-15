import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';
import '../../core/constants/api_constants.dart';
import '../../core/services/api_service.dart';
import '../../core/services/location_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/currency_converter.dart';
import '../../providers/catalog_provider.dart';
import '../tab1_explore/product_detail_screen.dart';

class Subtab1LbsMap extends StatefulWidget {
  const Subtab1LbsMap({super.key});

  @override
  State<Subtab1LbsMap> createState() => _Subtab1LbsMapState();
}

class _Subtab1LbsMapState extends State<Subtab1LbsMap> {
  final MapController _mapController = MapController();
  LatLng _userPosition = const LatLng(LocationService.defaultLat, LocationService.defaultLng);
  bool _isLoadingLocation = true;

  List<Map<String, dynamic>> _codSpots = [];
  double? _selectedRadiusKm; // null for All, 5.0, 15.0

  @override
  void initState() {
    super.initState();
    _fetchLocationAndSpots();
  }

  Future<void> _fetchLocationAndSpots() async {
    final pos = await LocationService.getCurrentPosition();
    if (mounted) {
      setState(() {
        _userPosition = pos;
        _isLoadingLocation = false;
      });
      _mapController.move(_userPosition, 13.0);
    }

    try {
      final meta = await ApiService.get(ApiConstants.utilsMeta) as Map<String, dynamic>?;
      if (meta != null && meta['codSpots'] != null) {
        if (mounted) {
          setState(() {
            _codSpots = (meta['codSpots'] as List)
                .map((e) => Map<String, dynamic>.from(e as Map))
                .toList();
          });
        }
      }
    } catch (_) {}
  }

  void _showProductMarkerSheet(Map<String, dynamic> product, double distKm) {
    final catalog = context.read<CatalogProvider>();
    final currency = catalog.selectedCurrency;
    final fxRates = catalog.fxRates;
    final double priceIdr = (product['priceIdr'] as num?)?.toDouble() ?? 0.0;

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => Container(
        padding: const EdgeInsets.all(20),
        decoration: const BoxDecoration(
          color: AppColors.neutral,
          borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.lg)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                  child: CachedNetworkImage(
                    imageUrl: ApiConstants.resolveImageUrl(product['imageUrl']),
                    width: 72,
                    height: 72,
                    fit: BoxFit.cover,
                    errorWidget: (_, _, _) => const Icon(Icons.broken_image),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: AppColors.primary,
                          borderRadius: BorderRadius.circular(AppRadius.sm),
                        ),
                        child: Text(
                          '${distKm.toStringAsFixed(1)} KM DARI ANDA',
                          style: const TextStyle(fontSize: 9, fontWeight: FontWeight.w700, color: AppColors.neutral),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        product['title'] ?? '',
                        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Kondisi: ${product['conditionRating']} • Size ${product['size']}',
                        style: const TextStyle(fontSize: 11, color: AppColors.secondary),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        CurrencyConverter.format(priceIdr, currency: currency, fxRates: fxRates),
                        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, fontFamily: 'monospace'),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: () {
                Navigator.pop(context);
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => ProductDetailScreen(product: product)),
                );
              },
              child: const Text('LIHAT DETAIL PRODUK'),
            ),
          ],
        ),
      ),
    );
  }

  void _showCodSpotSheet(Map<String, dynamic> spot, double distKm) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => Container(
        padding: const EdgeInsets.all(20),
        decoration: const BoxDecoration(
          color: AppColors.neutral,
          borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.lg)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.statusSuccess.withValues(alpha: 0.15),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.verified_user_rounded, color: AppColors.statusSuccess, size: 28),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'VERIFIED SAFE COD SPOT',
                        style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, letterSpacing: 1.5, color: AppColors.statusSuccess),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        spot['name'] ?? '',
                        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Text(
              spot['address'] ?? '',
              style: const TextStyle(fontSize: 13, color: AppColors.secondary, height: 1.4),
            ),
            const SizedBox(height: 8),
            Text(
              'Jarak dari posisi Anda: ${distKm.toStringAsFixed(2)} km',
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.primary, fontFamily: 'monospace'),
            ),
            const SizedBox(height: 16),
            OutlinedButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Tutup Informasi Titik COD'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final catalog = context.watch<CatalogProvider>();
    final products = catalog.products;

    // Filter products with valid coordinates and within radius
    final geoProducts = products.where((p) {
      if (p['latitude'] == null || p['longitude'] == null) return false;
      final dist = LocationService.calculateDistanceKm(
        _userPosition.latitude,
        _userPosition.longitude,
        (p['latitude'] as num).toDouble(),
        (p['longitude'] as num).toDouble(),
      );
      if (_selectedRadiusKm != null && dist > _selectedRadiusKm!) {
        return false;
      }
      return true;
    }).toList();

    return Stack(
      children: [
        FlutterMap(
          mapController: _mapController,
          options: MapOptions(
            initialCenter: _userPosition,
            initialZoom: 13.0,
            minZoom: 5.0,
            maxZoom: 18.0,
          ),
          children: [
            TileLayer(
              urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
              userAgentPackageName: 'id.heartscollective.app',
            ),

            // Markers Layer (FR-25, FR-26)
            MarkerLayer(
              markers: [
                // 1. Current User Marker
                Marker(
                  point: _userPosition,
                  width: 50,
                  height: 50,
                  child: Container(
                    decoration: BoxDecoration(
                      color: AppColors.primary,
                      shape: BoxShape.circle,
                      border: Border.all(color: AppColors.neutral, width: 3),
                      boxShadow: [
                        BoxShadow(color: Colors.black.withValues(alpha: 0.25), blurRadius: 6),
                      ],
                    ),
                    child: const Icon(Icons.person_pin_circle_rounded, color: AppColors.neutral, size: 24),
                  ),
                ),

                // 2. Preloved Seller Markers (FR-25)
                ...geoProducts.map((p) {
                  final pt = LatLng(
                    (p['latitude'] as num).toDouble(),
                    (p['longitude'] as num).toDouble(),
                  );
                  final dist = LocationService.calculateDistanceKm(
                    _userPosition.latitude,
                    _userPosition.longitude,
                    pt.latitude,
                    pt.longitude,
                  );

                  return Marker(
                    point: pt,
                    width: 44,
                    height: 44,
                    child: GestureDetector(
                      onTap: () => _showProductMarkerSheet(p, dist),
                      child: Container(
                        decoration: BoxDecoration(
                          color: AppColors.tertiary,
                          shape: BoxShape.circle,
                          border: Border.all(color: AppColors.neutral, width: 2.5),
                          boxShadow: [
                            BoxShadow(color: Colors.black.withValues(alpha: 0.2), blurRadius: 4),
                          ],
                        ),
                        child: const Icon(Icons.checkroom_rounded, color: AppColors.neutral, size: 20),
                      ),
                    ),
                  );
                }),

                // 3. Safe COD Spot Markers (FR-26)
                ..._codSpots.map((spot) {
                  final pt = LatLng(
                    (spot['latitude'] as num).toDouble(),
                    (spot['longitude'] as num).toDouble(),
                  );
                  final dist = LocationService.calculateDistanceKm(
                    _userPosition.latitude,
                    _userPosition.longitude,
                    pt.latitude,
                    pt.longitude,
                  );

                  return Marker(
                    point: pt,
                    width: 44,
                    height: 44,
                    child: GestureDetector(
                      onTap: () => _showCodSpotSheet(spot, dist),
                      child: Container(
                        decoration: BoxDecoration(
                          color: AppColors.statusSuccess,
                          shape: BoxShape.circle,
                          border: Border.all(color: AppColors.neutral, width: 2.5),
                          boxShadow: [
                            BoxShadow(color: Colors.black.withValues(alpha: 0.2), blurRadius: 4),
                          ],
                        ),
                        child: const Icon(Icons.shield_rounded, color: AppColors.neutral, size: 20),
                      ),
                    ),
                  );
                }),
              ],
            ),
          ],
        ),

        // Top Radius Filter Chips
        Positioned(
          top: 14,
          left: 16,
          right: 16,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: AppColors.neutral.withValues(alpha: 0.95),
              borderRadius: BorderRadius.circular(AppRadius.md),
              border: Border.all(color: AppColors.border),
            ),
            child: Row(
              children: [
                const Text('Radius:', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.secondary)),
                const SizedBox(width: 8),
                Expanded(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        _buildRadiusChip('Semua', null),
                        const SizedBox(width: 6),
                        _buildRadiusChip('< 5 km', 5.0),
                        const SizedBox(width: 6),
                        _buildRadiusChip('< 15 km', 15.0),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),

        // Recenter Floating Button
        Positioned(
          bottom: 24,
          right: 16,
          child: FloatingActionButton.small(
            backgroundColor: AppColors.primary,
            foregroundColor: AppColors.neutral,
            onPressed: () {
              _mapController.move(_userPosition, 13.5);
            },
            child: _isLoadingLocation
                ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 1.5, color: AppColors.neutral))
                : const Icon(Icons.my_location_rounded, size: 18),
          ),
        ),

        // Legend Badge in Bottom Left
        Positioned(
          bottom: 24,
          left: 16,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: AppColors.neutral.withValues(alpha: 0.95),
              borderRadius: BorderRadius.circular(AppRadius.sm),
              border: Border.all(color: AppColors.border),
            ),
            child: const Row(
              children: [
                Icon(Icons.checkroom_rounded, size: 12, color: AppColors.tertiary),
                SizedBox(width: 4),
                Text('Penjual', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600)),
                SizedBox(width: 10),
                Icon(Icons.shield_rounded, size: 12, color: AppColors.statusSuccess),
                SizedBox(width: 4),
                Text('Safe COD Spot', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600)),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildRadiusChip(String label, double? radius) {
    final bool isSelected = _selectedRadiusKm == radius;
    return ChoiceChip(
      label: Text(label, style: TextStyle(fontSize: 10, fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500)),
      selected: isSelected,
      onSelected: (_) {
        setState(() {
          _selectedRadiusKm = radius;
        });
      },
    );
  }
}
