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
import '../catalog/product_detail_screen.dart';
import '../profile/public_profile_screen.dart';

class Subtab1LbsMap extends StatefulWidget {
  const Subtab1LbsMap({super.key});

  @override
  State<Subtab1LbsMap> createState() => _Subtab1LbsMapState();
}

class _Subtab1LbsMapState extends State<Subtab1LbsMap> with SingleTickerProviderStateMixin {
  final MapController _mapController = MapController();
  LatLng _userPosition = const LatLng(LocationService.defaultLat, LocationService.defaultLng);
  bool _isLoadingLocation = true;

  List<Map<String, dynamic>> _codSpots = [];
  double? _selectedRadiusKm; // null for Semua, 5.0, 10.0, 25.0 (FR-66)

  // Pulsing blue dot radar animation (FR-66)
  late AnimationController _pulseController;
  late Animation<double> _pulseAnimation;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    )..repeat();
    _pulseAnimation = CurvedAnimation(
      parent: _pulseController,
      curve: Curves.easeOut,
    );

    _fetchLocationAndSpots();
  }

  @override
  void dispose() {
    _pulseController.dispose();
    _mapController.dispose();
    super.dispose();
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
                        'Safe COD Spot Terverifikasi',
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

  void _showCodSpotList(List<Map<String, dynamic>> spots) {
    final sorted = [...spots]..sort((a, b) {
      final aDistance = LocationService.calculateDistanceKm(
        _userPosition.latitude,
        _userPosition.longitude,
        (a['latitude'] as num).toDouble(),
        (a['longitude'] as num).toDouble(),
      );
      final bDistance = LocationService.calculateDistanceKm(
        _userPosition.latitude,
        _userPosition.longitude,
        (b['latitude'] as num).toDouble(),
        (b['longitude'] as num).toDouble(),
      );
      return aDistance.compareTo(bDistance);
    });

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: SizedBox(
          height: MediaQuery.of(sheetContext).size.height * 0.72,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(20, 8, 20, 4),
                child: Text('Daftar Safe COD Spot', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
              ),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 20),
                child: Text('Lokasi diurutkan dari yang paling dekat dengan posisi Anda.', style: TextStyle(fontSize: 12, color: AppColors.secondary)),
              ),
              const SizedBox(height: 12),
              Expanded(
                child: ListView.separated(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                  itemCount: sorted.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (_, index) {
                    final spot = sorted[index];
                    final distance = LocationService.calculateDistanceKm(
                      _userPosition.latitude,
                      _userPosition.longitude,
                      (spot['latitude'] as num).toDouble(),
                      (spot['longitude'] as num).toDouble(),
                    );
                    return ListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                      tileColor: AppColors.surface,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.md), side: const BorderSide(color: AppColors.border)),
                      leading: const Icon(Icons.shield_rounded, color: AppColors.statusSuccess),
                      title: Text(spot['name']?.toString() ?? '-', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                      subtitle: Text('${spot['city'] ?? ''}\n${spot['address'] ?? ''}', maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11)),
                      trailing: Text('${distance.toStringAsFixed(1)} km', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.primary)),
                      onTap: () {
                        Navigator.pop(sheetContext);
                        _showCodSpotSheet(spot, distance);
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final catalog = context.watch<CatalogProvider>();
    final products = catalog.products;

    // Filter products with valid coordinates and within radius (FR-66)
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

    // Filter Safe COD Spots within active radius (FR-66)
    final geoCodSpots = _codSpots.where((spot) {
      if (spot['latitude'] == null || spot['longitude'] == null) return false;
      final dist = LocationService.calculateDistanceKm(
        _userPosition.latitude,
        _userPosition.longitude,
        (spot['latitude'] as num).toDouble(),
        (spot['longitude'] as num).toDouble(),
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

            // Radar Visual Radius Circle Layer (FR-66)
            if (_selectedRadiusKm != null)
              CircleLayer(
                circles: [
                  CircleMarker(
                    point: _userPosition,
                    radius: _selectedRadiusKm! * 1000,
                    useRadiusInMeter: true,
                    color: const Color(0x331D9BF0),
                    borderColor: const Color(0xFF1D9BF0),
                    borderStrokeWidth: 1.5,
                  ),
                ],
              ),

            // Markers Layer (FR-25, FR-26, FR-66)
            MarkerLayer(
              markers: [
                // 1. Current User Marker with Pulsing Blue Dot (FR-66)
                Marker(
                  point: _userPosition,
                  width: 60,
                  height: 60,
                  child: AnimatedBuilder(
                    animation: _pulseAnimation,
                    builder: (context, child) {
                      final double progress = _pulseAnimation.value;
                      return Stack(
                        alignment: Alignment.center,
                        children: [
                          // Outer pulsing radar wave
                          Container(
                            width: 24 + (34 * progress),
                            height: 24 + (34 * progress),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: const Color(0xFF1D9BF0).withValues(
                                alpha: (0.45 * (1.0 - progress)).clamp(0.0, 1.0),
                              ),
                              border: Border.all(
                                color: const Color(0xFF1D9BF0).withValues(
                                  alpha: (0.8 * (1.0 - progress)).clamp(0.0, 1.0),
                                ),
                                width: 1.5,
                              ),
                            ),
                          ),
                          // Inner core distinct radar blue dot
                          Container(
                            width: 22,
                            height: 22,
                            decoration: BoxDecoration(
                              color: const Color(0xFF1D9BF0),
                              shape: BoxShape.circle,
                              border: Border.all(color: Colors.white, width: 3),
                              boxShadow: [
                                BoxShadow(
                                  color: const Color(0xFF1D9BF0).withValues(alpha: 0.5),
                                  blurRadius: 8,
                                  spreadRadius: 2,
                                ),
                              ],
                            ),
                            child: const Center(
                              child: Icon(
                                Icons.navigation_rounded,
                                color: Colors.white,
                                size: 11,
                              ),
                            ),
                          ),
                        ],
                      );
                    },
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
                      onLongPress: () {
                        final sellerId = p['sellerId']?.toString();
                        if (sellerId != null) {
                          Navigator.push(context, MaterialPageRoute(builder: (_) => PublicProfileScreen(userId: sellerId)));
                        }
                      },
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
                ...geoCodSpots.map((spot) {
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

        // Top Radius Filter Chips (FR-66)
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
                const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.radar_rounded, size: 14, color: Color(0xFF1D9BF0)),
                    SizedBox(width: 4),
                    Text('Radius:', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.secondary)),
                  ],
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        _buildRadiusChip('5 km', 5.0),
                        const SizedBox(width: 6),
                        _buildRadiusChip('10 km', 10.0),
                        const SizedBox(width: 6),
                        _buildRadiusChip('25 km', 25.0),
                        const SizedBox(width: 6),
                        _buildRadiusChip('Semua', null),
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

        Positioned(
          bottom: 78,
          right: 16,
          child: FloatingActionButton.small(
            heroTag: 'safe_cod_list',
            backgroundColor: AppColors.neutral,
            foregroundColor: AppColors.primary,
            tooltip: 'Daftar Safe COD Spot',
            onPressed: () => _showCodSpotList(geoCodSpots),
            child: const Icon(Icons.list_alt_rounded, size: 18),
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
            child: Row(
              children: [
                const Icon(Icons.checkroom_rounded, size: 12, color: AppColors.tertiary),
                const SizedBox(width: 4),
                Text('Penjual (${geoProducts.length})', style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600)),
                const SizedBox(width: 10),
                const Icon(Icons.shield_rounded, size: 12, color: AppColors.statusSuccess),
                const SizedBox(width: 4),
                Text('Safe COD Spot (${geoCodSpots.length})', style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600)),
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
      selectedColor: const Color(0xFF1D9BF0).withValues(alpha: 0.15),
      labelStyle: TextStyle(
        fontSize: 10,
        fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
        color: isSelected ? const Color(0xFF1D9BF0) : AppColors.primary,
      ),
      onSelected: (_) {
        setState(() {
          _selectedRadiusKm = radius;
        });
        if (radius != null) {
          double zoom = 12.8;
          if (radius >= 25.0) {
            zoom = 10.5;
          } else if (radius >= 10.0) {
            zoom = 11.8;
          }
          _mapController.move(_userPosition, zoom);
        }
      },
    );
  }
}
