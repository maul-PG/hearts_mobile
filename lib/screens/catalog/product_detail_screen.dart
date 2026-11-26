import 'dart:async';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:sensors_plus/sensors_plus.dart';
import '../../core/constants/api_constants.dart';
import '../../core/services/api_service.dart';
import '../../core/services/notification_service.dart';
import '../../core/services/preferences_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/currency_converter.dart';
import '../../core/utils/map_utils.dart';
import '../../core/utils/time_converter.dart';
import '../../providers/cart_wishlist_provider.dart';
import '../../providers/catalog_provider.dart';
import '../../providers/auth_provider.dart';
import '../../providers/chat_provider.dart';
import '../../widgets/countdown_text.dart';
import '../chat/chat_screen.dart';
import '../profile/public_profile_screen.dart';
import 'auction_detail_screen.dart';
import 'checkout_sheet.dart';

class ProductDetailScreen extends StatefulWidget {
  final Map<String, dynamic> product;

  const ProductDetailScreen({super.key, required this.product});

  @override
  State<ProductDetailScreen> createState() => _ProductDetailScreenState();
}

class _ProductDetailScreenState extends State<ProductDetailScreen> {
  // Gyroscope tilt notifier (FR-24) — avoids rebuilding the full detail screen
  StreamSubscription<GyroscopeEvent>? _gyroscopeSubscription;
  final ValueNotifier<Offset> _tiltNotifier = ValueNotifier<Offset>(Offset.zero);

  bool _isVerifyingChain = false;
  List<Map<String, dynamic>> _blockchainBlocks = [];
  Map<String, dynamic>? _detailedProduct;
  List<Map<String, dynamic>> _reviews = [];
  double _sellerRating = 5.0;
  int _totalSellerReviews = 0;
  bool _isSellerOnVacation = false;
  String _sellerVacationMessage = '';

  int _carouselIndex = 0;
  final PageController _carouselController = PageController();

  /// Deskripsi panjang dipotong sampai pengguna menekan "Baca selengkapnya".
  bool _isDescriptionExpanded = false;

  static const int _descriptionCollapseThreshold = 220;

  @override
  void initState() {
    super.initState();
    _loadProductDetails();
    _initGyroscope();
  }

  void _initGyroscope() {
    try {
      _gyroscopeSubscription = gyroscopeEventStream().listen((event) {
        if (!mounted) return;
        final current = _tiltNotifier.value;
        _tiltNotifier.value = Offset(
          (current.dx + event.y * 1.5).clamp(-16.0, 16.0),
          (current.dy + event.x * 1.5).clamp(-16.0, 16.0),
        );
      });
    } catch (_) {
      // Gyroscope unavailable on emulator / desktop fallback
    }
  }

  Future<void> _loadProductDetails() async {
    try {
      final pid = widget.product['id'];
      final res = await ApiService.get('${ApiConstants.products}/$pid') as Map<String, dynamic>?;
      if (res != null && res['product'] != null) {
        if (!mounted) return;
        final prod = asStringMap(res['product']);
        final seller = asStringMapOrNull(prod['seller']);

        setState(() {
          _detailedProduct = prod;
          if (prod['blockchain'] != null) {
            _blockchainBlocks = (prod['blockchain'] as List)
                .map((b) => Map<String, dynamic>.from(b as Map))
                .toList();
          }
          if (prod['reviews'] != null) {
            _reviews = (prod['reviews'] as List)
                .map((r) => Map<String, dynamic>.from(r as Map))
                .toList();
          }
          if (seller != null) {
            _sellerRating = (seller['sellerRating'] as num?)?.toDouble() ?? 5.0;
            _totalSellerReviews = (seller['totalReviews'] as num?)?.toInt() ?? 0;
            _isSellerOnVacation = seller['isVacationMode'] == true;
            _sellerVacationMessage = seller['vacationMessage'] ?? '';
          }
        });
      }
    } catch (_) {}
  }

  Future<void> _verifyBlockchainChain() async {
    setState(() {
      _isVerifyingChain = true;
    });

    try {
      final pid = widget.product['id'];
      final res = await ApiService.get('${ApiConstants.blockchainVerify}/$pid/verify') as Map<String, dynamic>?;

      if (!mounted) return;

      final bool isValid = res?['isValid'] == true;
      final String status = res?['status'] ?? 'UNKNOWN';

      showDialog(
        context: context,
        builder: (_) => AlertDialog(
          backgroundColor: AppColors.neutral,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.md)),
          title: Row(
            children: [
              Icon(
                isValid ? Icons.verified_user_rounded : Icons.warning_amber_rounded,
                color: isValid ? AppColors.statusSuccess : AppColors.statusError,
                size: 24,
              ),
              const SizedBox(width: 10),
              Text(
                isValid ? 'RANTAI TERVERIFIKASI' : 'RANTAI TERKOMPROMI',
                style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, letterSpacing: 1),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: isValid ? AppColors.statusSuccess : AppColors.statusError,
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                ),
                child: Text(
                  status,
                  style: const TextStyle(color: AppColors.neutral, fontWeight: FontWeight.w700, fontSize: 12),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                isValid
                    ? 'Integritas kriptografi SHA-256 pada seluruh riwayat blok produk ini 100% valid dan belum pernah dimanipulasi.'
                    : 'Peringatan: Hash transaksi tidak sesuai dengan payload data! Kemungkinan data telah diubah di luar konsensus.',
                style: const TextStyle(fontSize: 13, height: 1.4),
              ),
              const SizedBox(height: 12),
              Text(
                'Total Blok Terverifikasi: ${res?['totalBlocks'] ?? 0}',
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.secondary),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Tutup', style: TextStyle(color: AppColors.primary, fontWeight: FontWeight.w600)),
            ),
          ],
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal verifikasi rantai: $e')),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isVerifyingChain = false;
        });
      }
    }
  }

  Future<void> _openChatWithSeller() async {
    final auth = context.read<AuthProvider>();
    final sellerId = widget.product['sellerId'] ?? widget.product['seller']?['id'];
    if (auth.currentUser != null && auth.currentUser?['id'] == sellerId) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Ini adalah barang dagangan Anda sendiri.')),
      );
      return;
    }

    try {
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (_) => const Center(child: CircularProgressIndicator(color: AppColors.primary)),
      );

      final chatProvider = context.read<ChatProvider>();
      final productId = widget.product['id'] as String;
      final conv = await chatProvider.startOrGetConversation(productId);

      if (mounted) {
        Navigator.pop(context); // dismiss progress dialog
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => ChatScreen(conversation: conv),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        Navigator.pop(context); // dismiss progress dialog
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal membuka percakapan: $e')),
        );
      }
    }
  }

  @override
  void dispose() {
    _gyroscopeSubscription?.cancel();
    _tiltNotifier.dispose();
    _carouselController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final catalog = context.watch<CatalogProvider>();
    final cartWishlist = context.watch<CartWishlistProvider>();
    final auth = context.watch<AuthProvider>();
    final currency = catalog.selectedCurrency;
    final fxRates = catalog.fxRates;

    final prod = asStringMap(_detailedProduct ?? widget.product);
    final String id = prod['id'] ?? '';
    final String title = prod['title'] ?? 'Preloved Item';
    final String description = prod['description'] ?? '-';
    final String category = prod['category'] ?? '-';
    final String size = prod['size'] ?? '-';
    final String condition = prod['conditionRating'] ?? '-';
    final double priceIdr = (prod['priceIdr'] as num?)?.toDouble() ?? 0.0;
    final String fallbackImageUrl = ApiConstants.resolveImageUrl(prod['imageUrl']);
    final bool isTimedDrop = prod['isTimedDrop'] == true;
    final DateTime? dropTimeUtc = prod['dropTimeUtc'] != null
        ? DateTime.parse(prod['dropTimeUtc'].toString())
        : null;
    final auction = asStringMapOrNull(prod['auction']);
    final String? auctionStatus = auction?['status']?.toString();
    final bool hasAuction = auction != null &&
        auctionStatus != 'CANCELLED' &&
        auctionStatus != 'EXPIRED';

    final List<dynamic>? rawImageUrls = prod['imageUrls'];
    List<String> imageUrls = [];
    if (rawImageUrls != null && rawImageUrls.isNotEmpty) {
      imageUrls = rawImageUrls
          .where((u) => u != null && u.toString().isNotEmpty)
          .map((u) => ApiConstants.resolveImageUrl(u.toString()))
          .toList();
    }
    if (imageUrls.isEmpty && fallbackImageUrl.isNotEmpty) {
      imageUrls = [fallbackImageUrl];
    }

    final String productStatus = (prod['status'] ?? 'AVAILABLE').toString().toUpperCase();
    final bool isSold = productStatus == 'SOLD' || productStatus == 'IN_ESCROW';

    final seller = asStringMapOrNull(prod['seller']);
    final sellerId = prod['sellerId'] ?? seller?['id'];
    final currentUserId = auth.currentUser?['id'];
    final bool isOwner = currentUserId != null && currentUserId == sellerId;

    final bool isDropLocked = isTimedDrop &&
        dropTimeUtc != null &&
        catalog.currentServerTimeUtc.isBefore(dropTimeUtc);

    final bool isWishlisted = cartWishlist.isWishlisted(id);

    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        title: Text(
          title.toUpperCase(),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 14, letterSpacing: 1),
        ),
        actions: [
          IconButton(
            icon: Icon(
              isWishlisted ? Icons.favorite_rounded : Icons.favorite_border_rounded,
              color: isWishlisted ? AppColors.tertiary : AppColors.primary,
            ),
            onPressed: () => cartWishlist.toggleWishlist(widget.product),
          ),
        ],
      ),
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 1. Multi-Image Carousel (FR-61) with 3D Parallax Tilt (FR-24) & Full-Screen Pinch-to-Zoom
            Stack(
              children: [
                SizedBox(
                  height: (MediaQuery.of(context).size.width * 0.95).clamp(260.0, 330.0),
                  width: double.infinity,
                  child: PageView.builder(
                    controller: _carouselController,
                    itemCount: imageUrls.length,
                    onPageChanged: (i) => setState(() => _carouselIndex = i),
                    itemBuilder: (context, index) {
                      return GestureDetector(
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => FullScreenGalleryViewer(
                                imageUrls: imageUrls,
                                initialIndex: index,
                              ),
                            ),
                          );
                        },
                        child: ClipRect(
                          child: Container(
                            color: AppColors.muted,
                            child: ValueListenableBuilder<Offset>(
                              valueListenable: _tiltNotifier,
                              builder: (_, tilt, child) => Transform.translate(
                                offset: tilt,
                                child: child,
                              ),
                              child: Transform.scale(
                                scale: 1.12, // Slight zoom allows smooth parallax movement without edge gaps
                                child: CachedNetworkImage(
                                  imageUrl: imageUrls[index],
                                  fit: BoxFit.cover,
                                  errorWidget: (_, _, _) => const Center(
                                    child: Icon(Icons.broken_image, size: 48, color: AppColors.secondary),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),

                // Gradient overlay agar badge & dot indikator kontras di atas gambar
                Positioned.fill(
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.black.withValues(alpha: 0.0),
                            Colors.black.withValues(alpha: 0.0),
                            Colors.black.withValues(alpha: 0.30),
                          ],
                          stops: const [0.0, 0.62, 1.0],
                        ),
                      ),
                    ),
                  ),
                ),

                // Sold Out Overlay (FR-62)
                if (isSold)
                  Positioned.fill(
                    child: Container(
                      color: Colors.black.withValues(alpha: 0.58),
                      child: Center(
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                          decoration: BoxDecoration(
                            color: AppColors.tertiary,
                            borderRadius: BorderRadius.circular(AppRadius.sm),
                            border: Border.all(color: Colors.white, width: 2),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.4),
                                blurRadius: 8,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: Text(
                            productStatus == 'IN_ESCROW' ? 'SEDANG DIPROSES / IN ESCROW' : 'TERJUAL / SOLD OUT',
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w900,
                              fontSize: 13,
                              letterSpacing: 2,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),

                // Dot Indicators for Multi-Image (FR-61)
                if (imageUrls.length > 1)
                  Positioned(
                    bottom: 12,
                    left: 0,
                    right: 0,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: List.generate(imageUrls.length, (idx) {
                        final isActive = idx == _carouselIndex;
                        return AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          margin: const EdgeInsets.symmetric(horizontal: 3),
                          width: isActive ? 18 : 6,
                          height: 6,
                          decoration: BoxDecoration(
                            color: isActive ? Colors.white : Colors.white.withValues(alpha: 0.4),
                            borderRadius: BorderRadius.circular(3),
                          ),
                        );
                      }),
                    ),
                  ),

                // Multi-image Index Badge (Top Left)
                if (imageUrls.length > 1)
                  Positioned(
                    top: 12,
                    left: 12,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.65),
                        borderRadius: BorderRadius.circular(AppRadius.full),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.photo_library_outlined, size: 12, color: Colors.white),
                          const SizedBox(width: 4),
                          Text(
                            '${_carouselIndex + 1}/${imageUrls.length}',
                            style: const TextStyle(fontSize: 10, color: Colors.white, fontWeight: FontWeight.w700),
                          ),
                        ],
                      ),
                    ),
                  ),

                // Full-Screen Tap Hint (Top Right)
                Positioned(
                  top: 12,
                  right: 12,
                  child: GestureDetector(
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => FullScreenGalleryViewer(
                            imageUrls: imageUrls,
                            initialIndex: _carouselIndex,
                          ),
                        ),
                      );
                    },
                    child: Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.65),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.zoom_in_rounded, size: 16, color: Colors.white),
                    ),
                  ),
                ),

                // Gyroscope tilt status badge (Bottom Right)
                Positioned(
                  bottom: 12,
                  right: 12,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.85),
                      borderRadius: BorderRadius.circular(AppRadius.full),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.screen_rotation_rounded, size: 12, color: AppColors.neutral),
                        const SizedBox(width: 6),
                        ValueListenableBuilder<Offset>(
                          valueListenable: _tiltNotifier,
                          builder: (_, tilt, _) => Text(
                            'Hologram 3D: ${tilt.dx.toStringAsFixed(1)}° / ${tilt.dy.toStringAsFixed(1)}°',
                            style: const TextStyle(fontSize: 10, color: AppColors.neutral, fontFamily: 'monospace'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),

            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Badges Row
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      if (isSold)
                        _buildChip(productStatus == 'IN_ESCROW' ? 'SEDANG DIPROSES' : 'TERJUAL / SOLD OUT', isHighlight: true),
                      _buildChip(category),
                      _buildChip('Size $size'),
                      _buildChip(condition, isAccent: true),
                      if (isTimedDrop)
                        _buildChip('Exclusive Drop', isHighlight: true),
                    ],
                  ),
                  const SizedBox(height: 14),

                  // Title
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w400,
                      fontFamily: 'PlayfairDisplay',
                      color: AppColors.primary,
                      height: 1.22,
                    ),
                  ),
                  const SizedBox(height: 16),

                  // 2. Cross-Border Price Panel (FR-20, FR-22) — blok harga, bukan kartu
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Nilai Estimasi',
                        style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, letterSpacing: 1.5, color: AppColors.secondary),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        CurrencyConverter.format(priceIdr, currency: currency, fxRates: fxRates),
                        style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w700, fontFamily: 'monospace', color: AppColors.primary),
                      ),
                      const SizedBox(height: 14),
                      const Divider(height: 1, color: AppColors.border),
                      const SizedBox(height: 12),
                      InkWell(
                        onTap: seller?['id'] == null
                            ? null
                            : () => Navigator.push(context, MaterialPageRoute(builder: (_) => PublicProfileScreen(userId: seller!['id'].toString()))),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            _buildSubCurrency('IDR', CurrencyConverter.format(priceIdr, currency: 'IDR', fxRates: fxRates)),
                            _buildSubCurrency('USD', CurrencyConverter.format(priceIdr, currency: 'USD', fxRates: fxRates)),
                            _buildSubCurrency('GBP', CurrencyConverter.format(priceIdr, currency: 'GBP', fxRates: fxRates)),
                            _buildSubCurrency('EUR', CurrencyConverter.format(priceIdr, currency: 'EUR', fxRates: fxRates)),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),

                  // 3. Timed Drop 4 Timezones Schedule (if applicable)
                  if (isTimedDrop && dropTimeUtc != null) ...[
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: isDropLocked ? AppColors.muted : AppColors.neutral,
                        borderRadius: BorderRadius.circular(AppRadius.md),
                        border: Border.all(color: isDropLocked ? AppColors.tertiary.withValues(alpha: 0.5) : AppColors.border),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Row(
                                children: [
                                  Icon(Icons.schedule_rounded, size: 16, color: isDropLocked ? AppColors.tertiary : AppColors.primary),
                                  const SizedBox(width: 6),
                                  const Text('Jadwal Rilis', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 1)),
                                ],
                              ),
                              if (isDropLocked)
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(color: AppColors.tertiary, borderRadius: BorderRadius.circular(AppRadius.sm)),
                                  child: const Text('Terkunci', style: TextStyle(fontSize: 9, fontWeight: FontWeight.w700, color: AppColors.neutral)),
                                ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            () {
                              final tz = TimeConverter.formatIn4Timezones(dropTimeUtc);
                              return '${tz['WIB']} • ${tz['WITA']} • ${tz['WIT']} • ${tz['London']}';
                            }(),
                            style: const TextStyle(fontSize: 12, fontFamily: 'monospace', fontWeight: FontWeight.w600),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                  ],

                  // 3b. Auction panel for biddable Timed Drops
                  if (hasAuction) ...[
                    _buildAuctionPanel(auction, auctionStatus, currency, fxRates),
                    const SizedBox(height: 20),
                  ],

                  // 4. Digital Garment Passport Card (3D Hologram Matrix4 + Reflective Foil Shader) (FR-24, FR-29, FR-31, FR-41, FR-55)
                  ValueListenableBuilder<Offset>(
                    valueListenable: _tiltNotifier,
                    builder: (_, tilt, _) {
                      final tiltX = tilt.dx;
                      final tiltY = tilt.dy;
                      return Transform(
                    alignment: FractionalOffset.center,
                    transform: Matrix4.identity()
                      ..setEntry(3, 2, 0.0012) // 3D Perspective projection
                      ..rotateX((tiltY * 0.012).clamp(-0.25, 0.25)) // 3D Pitch tilt
                      ..rotateY((-tiltX * 0.012).clamp(-0.25, 0.25)), // 3D Roll tilt
                    child: GestureDetector(
                      onPanUpdate: (details) {
                        // Gesture tilt fallback for emulator & desktop (FR-55)
                        final current = _tiltNotifier.value;
                        _tiltNotifier.value = Offset(
                          (current.dx + details.delta.dx * 0.25).clamp(-16.0, 16.0),
                          (current.dy + details.delta.dy * 0.25).clamp(-16.0, 16.0),
                        );
                      },
                      child: Container(
                        width: double.infinity,
                        decoration: BoxDecoration(
                          color: AppColors.neutral,
                          borderRadius: BorderRadius.circular(AppRadius.md),
                          border: Border.all(color: const Color(0xFFD4AF37).withValues(alpha: 0.4), width: 1.5),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.08),
                              blurRadius: 16,
                              offset: Offset((-tiltX * 0.5).clamp(-8.0, 8.0), (tiltY * 0.5).clamp(-8.0, 8.0)),
                            ),
                          ],
                        ),
                        child: Stack(
                          children: [
                            // 3D Gyroscope Reflective Prismatic Foil Shader Layer (FR-55)
                            Positioned.fill(
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(AppRadius.md),
                                child: Container(
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      begin: Alignment(-1.2 + (tiltX / 8.0), -1.2 + (tiltY / 8.0)),
                                      end: Alignment(1.2 + (tiltX / 8.0), 1.2 + (tiltY / 8.0)),
                                      colors: const [
                                        Color(0x28E63946), // Ruby Red
                                        Color(0x35F4A261), // Warm Gold
                                        Color(0x282A9D8F), // Emerald / Peacock
                                        Color(0x35457B9D), // Sapphire Blue
                                        Color(0x288338EC), // Prismatic Violet
                                        Color(0x28E63946), // Red Loop
                                      ],
                                      stops: const [0.0, 0.22, 0.45, 0.68, 0.88, 1.0],
                                    ),
                                  ),
                                ),
                              ),
                            ),

                            // Dynamic Specular Light Glare Beam (FR-55)
                            Positioned.fill(
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(AppRadius.md),
                                child: Container(
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      begin: Alignment(-1.8 + (tiltX / 5.0), -1.8 + (tiltY / 5.0)),
                                      end: Alignment(1.8 + (tiltX / 5.0), 1.8 + (tiltY / 5.0)),
                                      colors: [
                                        Colors.white.withValues(alpha: 0.0),
                                        Colors.white.withValues(alpha: 0.28),
                                        Colors.white.withValues(alpha: 0.0),
                                      ],
                                      stops: const [0.38, 0.50, 0.62],
                                    ),
                                  ),
                                ),
                              ),
                            ),

                            // Card Content
                            Padding(
                              padding: const EdgeInsets.all(14),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      const Icon(Icons.shield_outlined, size: 16, color: AppColors.primary),
                                      const SizedBox(width: 6),
                                      Expanded(
                                        child: Text(
                                          'Digital Garment Passport',
                                          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w400, fontFamily: 'PlayfairDisplay'),
                                          maxLines: 2,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  // Hologram Security Seal Stamp (FR-55)
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
                                    decoration: BoxDecoration(
                                      gradient: LinearGradient(
                                        begin: Alignment(-tiltX / 10.0, -tiltY / 10.0),
                                        end: Alignment(tiltX / 10.0, tiltY / 10.0),
                                        colors: const [
                                          Color(0xFFFFDF73),
                                          Color(0xFF80E27E),
                                          Color(0xFF81D4FA),
                                          Color(0xFFCE93D8),
                                        ],
                                      ),
                                      borderRadius: BorderRadius.circular(AppRadius.sm),
                                      boxShadow: [
                                        BoxShadow(
                                          color: Colors.black.withValues(alpha: 0.12),
                                          blurRadius: 3,
                                        ),
                                      ],
                                    ),
                                    child: const Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(Icons.verified_outlined, size: 11, color: Colors.black87),
                                        SizedBox(width: 3),
                                        Text(
                                          '3D HOLO PASSPORT',
                                          style: TextStyle(
                                            fontSize: 8.5,
                                            fontWeight: FontWeight.w800,
                                            color: Colors.black87,
                                            letterSpacing: 0.5,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 8),

                              // Blocks Timeline
                              if (_blockchainBlocks.isEmpty)
                                const Text('Memuat riwayat blockchain...', style: TextStyle(fontSize: 12, color: AppColors.secondary))
                              else
                                Column(
                                  children: _blockchainBlocks.map((block) {
                                    final int index = block['blockIndex'] ?? 0;
                                    final String hash = block['currentHash'] ?? '';
                                    final String prevHash = block['previousHash'] ?? '';
                                    final double bPrice = (block['priceIdr'] as num?)?.toDouble() ?? 0.0;
                                    final String bDate = block['timestamp'] != null
                                        ? block['timestamp'].toString().substring(0, 10)
                                        : '';

                                    return Container(
                                      margin: const EdgeInsets.only(bottom: 8),
                                      padding: const EdgeInsets.all(9),
                                      decoration: BoxDecoration(
                                        color: AppColors.surface,
                                        borderRadius: BorderRadius.circular(AppRadius.sm),
                                        border: Border.all(color: AppColors.border),
                                      ),
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                            children: [
                                              Flexible(
                                                child: Text(
                                                  index == 0 ? 'Block #0 (Genesis)' : 'Block #$index (Ownership Transfer)',
                                                  style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
                                                  maxLines: 1,
                                                  overflow: TextOverflow.ellipsis,
                                                ),
                                              ),
                                              Text(bDate, style: const TextStyle(fontSize: 10, color: AppColors.secondary)),
                                            ],
                                          ),
                                          const SizedBox(height: 3),
                                          Text(
                                            'Hash: ${hash.length > 20 ? '${hash.substring(0, 10)}...${hash.substring(hash.length - 8)}' : hash}',
                                            style: const TextStyle(fontSize: 10, fontFamily: 'monospace', color: AppColors.primary),
                                          ),
                                          Text(
                                            'Prev: ${prevHash.length > 20 ? '${prevHash.substring(0, 10)}...${prevHash.substring(prevHash.length - 8)}' : prevHash}',
                                            style: const TextStyle(fontSize: 9, fontFamily: 'monospace', color: AppColors.secondary),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            'Nominal Blok: ${CurrencyConverter.format(bPrice)}',
                                            style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: AppColors.primary),
                                          ),
                                        ],
                                      ),
                                    );
                                  }).toList(),
                                ),

                              const SizedBox(height: 10),
                              OutlinedButton.icon(
                                key: const Key('btn_verify_chain'),
                                style: OutlinedButton.styleFrom(
                                  minimumSize: const Size(double.infinity, 38),
                                  padding: const EdgeInsets.symmetric(horizontal: 12),
                                ),
                                onPressed: _isVerifyingChain ? null : _verifyBlockchainChain,
                                icon: _isVerifyingChain
                                    ? const SizedBox(width: 13, height: 13, child: CircularProgressIndicator(strokeWidth: 1.5))
                                    : const Icon(Icons.check_circle_outline, size: 15),
                                label: const Text('Verify Chain Authenticity (Audit SHA-256)', style: TextStyle(fontSize: 11)),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
                    },
                  ),
                  const SizedBox(height: 22),

                  // Description (dengan "Baca selengkapnya")
                  _buildDescription(description),
                  const SizedBox(height: 22),

                  // 5. Curator & Verified Seller Badge (FR-43) & Aggregate Rating (FR-53)
                  () {
                    final prod = asStringMap(_detailedProduct ?? widget.product);
                    final seller = asStringMapOrNull(prod['seller']);
                    final bool isSellerVerified = seller?['isKycVerified'] == true;
                    final sellerUsername = seller?['username'] ?? 'seller';

                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        InkWell(
                          borderRadius: BorderRadius.circular(AppRadius.md),
                          onTap: () {
                            final sellerId = seller?['id']?.toString();
                            if (sellerId == null || sellerId.isEmpty) return;
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => PublicProfileScreen(userId: sellerId),
                              ),
                            );
                          },
                          child: Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppColors.neutral,
                            borderRadius: BorderRadius.circular(AppRadius.md),
                            border: Border.all(color: AppColors.border),
                          ),
                          child: Row(
                            children: [
                              CircleAvatar(
                                radius: 16,
                                backgroundColor: AppColors.primary,
                                child: Text(
                                  sellerUsername.isNotEmpty ? sellerUsername[0].toUpperCase() : 'S',
                                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.neutral),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Flexible(
                                          child: Text(
                                            '@$sellerUsername',
                                            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.primary),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                        if (isSellerVerified) ...[
                                          const SizedBox(width: 5),
                                          const Icon(Icons.verified_rounded, size: 13, color: Color(0xFF1D9BF0)),
                                          const SizedBox(width: 3),
                                          Flexible(
                                            child: Text(
                                              'Seller Terverifikasi',
                                              style: const TextStyle(
                                                fontSize: 9,
                                                fontWeight: FontWeight.w700,
                                                color: Color(0xFF1D9BF0),
                                                letterSpacing: 0.3,
                                              ),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                    const SizedBox(height: 3),
                                    // Rating Agregat Bintang Toko (FR-53)
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const Icon(Icons.star_rounded, size: 13, color: Color(0xFFFFB800)),
                                        const SizedBox(width: 2),
                                        Text(
                                          '${_sellerRating.toStringAsFixed(1)} · $_totalSellerReviews ulasan',
                                          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: AppColors.secondary),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              const Icon(Icons.chevron_right_rounded, size: 20, color: AppColors.secondary),
                            ],
                          ),
                          ),
                        ),

                        // Mode Libur Toko Banner (FR-60)
                        if (_isSellerOnVacation) ...[
                          const SizedBox(height: 10),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFEF3C7),
                              borderRadius: BorderRadius.circular(AppRadius.md),
                              border: Border.all(color: const Color(0xFFF59E0B)),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Icon(Icons.beach_access_rounded, size: 20, color: Color(0xFFB45309)),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      const Text(
                                        'Toko Sedang Mode Libur',
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                          letterSpacing: 1,
                                          color: Color(0xFF92400E),
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        _sellerVacationMessage.isNotEmpty
                                            ? _sellerVacationMessage
                                            : 'Penjual sedang berlibur dan sementara tidak menerima transaksi pesanan.',
                                        style: const TextStyle(fontSize: 12, color: Color(0xFF78350F), height: 1.3),
                                      ),
                                      const SizedBox(height: 4),
                                      const Text(
                                        'Checkout dan penawaran harga dinonaktifkan hingga penjual kembali.',
                                        style: TextStyle(fontSize: 10, color: Color(0xFF92400E), fontStyle: FontStyle.italic),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    );
                  }(),
                  const SizedBox(height: 22),

                  // 6. Ulasan Toko & Produk (FR-53: Two-Way C2C Review System)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: AppColors.neutral,
                      borderRadius: BorderRadius.circular(AppRadius.md),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Expanded(
                              child: Text(
                                'Ulasan Toko & Produk',
                                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w400, fontFamily: 'PlayfairDisplay'),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(Icons.star_rounded, size: 16, color: Color(0xFFFFB800)),
                                  const SizedBox(width: 4),
                                  Flexible(
                                    child: Text(
                                      '${_sellerRating.toStringAsFixed(1)} / 5.0 ($_totalSellerReviews ulasan)',
                                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, fontFamily: 'monospace'),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          'Ulasan terverifikasi dari pembeli yang telah menyelesaikan transaksi dengan penjual ini.',
                          style: TextStyle(fontSize: 11, color: AppColors.secondary),
                        ),
                        const Divider(height: 20, color: AppColors.border),

                        if (_reviews.isEmpty)
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            alignment: Alignment.center,
                            child: Column(
                              children: [
                                Icon(Icons.rate_review_outlined, size: 28, color: AppColors.secondary.withValues(alpha: 0.5)),
                                const SizedBox(height: 8),
                                const Text('Belum Ada Ulasan', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.secondary)),
                                const SizedBox(height: 4),
                                const Text('Ulasan muncul setelah pesanan selesai.', style: TextStyle(fontSize: 11, color: AppColors.secondary)),
                              ],
                            ),
                          )
                        else
                          Column(
                            children: _reviews.map((rev) {
                              final reviewer = asStringMapOrNull(rev['reviewer']);
                              final reviewerName = reviewer?['username'] ?? 'pembeli';
                              final int stars = (rev['rating'] as num?)?.toInt() ?? 5;
                              final String comment = rev['comment'] ?? '';
                              final String date = rev['createdAt'] != null
                                  ? rev['createdAt'].toString().substring(0, 10)
                                  : '';

                              return Container(
                                margin: const EdgeInsets.only(bottom: 10),
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: AppColors.surface,
                                  borderRadius: BorderRadius.circular(AppRadius.sm),
                                  border: Border.all(color: AppColors.border),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      children: [
                                        Row(
                                          children: [
                                            const CircleAvatar(
                                              radius: 10,
                                              backgroundColor: AppColors.primary,
                                              child: Icon(Icons.person, size: 12, color: AppColors.neutral),
                                            ),
                                            const SizedBox(width: 6),
                                             InkWell(
                                               onTap: reviewer?['id'] == null
                                                   ? null
                                                   : () => Navigator.push(context, MaterialPageRoute(builder: (_) => PublicProfileScreen(userId: reviewer!['id'].toString()))),
                                               child: Text('@$reviewerName', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                                             ),
                                          ],
                                        ),
                                        Row(
                                          children: List.generate(
                                            5,
                                            (i) => Icon(
                                              i < stars ? Icons.star_rounded : Icons.star_outline_rounded,
                                              size: 14,
                                              color: const Color(0xFFFFB800),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    if (comment.isNotEmpty) ...[
                                      const SizedBox(height: 6),
                                      Text(comment, style: const TextStyle(fontSize: 12, color: AppColors.primary, height: 1.3)),
                                    ],
                                    if (date.isNotEmpty) ...[
                                      const SizedBox(height: 6),
                                      Text(date, style: const TextStyle(fontSize: 10, color: AppColors.secondary)),
                                    ],
                                  ],
                                ),
                              );
                            }).toList(),
                          ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 80), // Reserve bottom bar space (antislop-layoutmobile)
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: Container(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        decoration: const BoxDecoration(
          color: AppColors.neutral,
          border: Border(top: BorderSide(color: AppColors.border, width: 1)),
        ),
        child: SafeArea(
          child: isOwner
              ? ElevatedButton.icon(
                  key: const Key('btn_manage_own_product'),
                  style: ElevatedButton.styleFrom(
                    minimumSize: const Size(double.infinity, 48),
                    backgroundColor: AppColors.primary,
                    foregroundColor: AppColors.neutral,
                  ),
                  icon: const Icon(Icons.inventory_2_outlined, size: 18),
                  label: const Text(
                    'Kelola Barang Jualan',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, letterSpacing: 0.5),
                  ),
                  onPressed: () {
                    showDialog(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        backgroundColor: AppColors.neutral,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.md)),
                        title: const Row(
                          children: [
                            Icon(Icons.storefront_rounded, color: AppColors.primary),
                            SizedBox(width: 8),
                            Text('Listing Milik Anda', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                          ],
                        ),
                        content: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Status Barang: $productStatus', style: const TextStyle(fontWeight: FontWeight.w600)),
                            const SizedBox(height: 8),
                            const Text(
                              'Anda adalah pemilik pakaian ini. Sistem melarang penjual membeli atau menawar barang dagangannya sendiri demi integritas audit trail blockchain & escrow.',
                              style: TextStyle(fontSize: 12, color: AppColors.secondary, height: 1.4),
                            ),
                          ],
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(ctx),
                            child: const Text('Tutup', style: TextStyle(color: AppColors.primary, fontWeight: FontWeight.w700)),
                          ),
                        ],
                      ),
                    );
                  },
                )
              : isSold
                  ? ElevatedButton(
                      key: const Key('btn_sold_out'),
                      style: ElevatedButton.styleFrom(
                        minimumSize: const Size(double.infinity, 48),
                        backgroundColor: AppColors.secondary.withValues(alpha: 0.3),
                        foregroundColor: AppColors.secondary,
                      ),
                      onPressed: null,
                      child: Text(
                        productStatus == 'IN_ESCROW' ? 'BARANG SEDANG DIPROSES' : 'BARANG TERJUAL / SOLD OUT',
                        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                      ),
                    )
                  : hasAuction
                  ? ElevatedButton.icon(
                      key: const Key('btn_open_auction'),
                      style: ElevatedButton.styleFrom(
                        minimumSize: const Size(double.infinity, 48),
                        backgroundColor: AppColors.tertiary,
                        foregroundColor: AppColors.neutral,
                      ),
                      icon: const Icon(Icons.gavel_rounded, size: 18),
                      label: Text(
                        auctionStatus == 'ACTIVE'
                            ? 'Ikut Lelang Sekarang'
                            : 'Lihat Detail Lelang',
                        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                      ),
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => AuctionDetailScreen(
                              auctionId: auction['id'].toString(),
                              initialAuction: auction,
                            ),
                          ),
                        );
                      },
                    )
                  : Row(
                      children: [
                        OutlinedButton.icon(
                          key: const Key('btn_chat_seller'),
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(48, 48),
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            backgroundColor: AppColors.neutral,
                            foregroundColor: AppColors.secondary,
                            side: BorderSide(color: AppColors.secondary.withValues(alpha: 0.35), width: 1),
                          ),
                          onPressed: _openChatWithSeller,
                          icon: const Icon(Icons.chat_bubble_outline_rounded, size: 17),
                          label: const Text('Chat', style: TextStyle(fontSize: 11)),
                        ),
                        const SizedBox(width: 8),
                        OutlinedButton.icon(
                          key: const Key('btn_add_to_cart'),
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(48, 48),
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            backgroundColor: AppColors.neutral,
                            foregroundColor: AppColors.primary,
                            side: const BorderSide(color: AppColors.primary, width: 1.5),
                          ),
                          onPressed: _isSellerOnVacation
                              ? () {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(content: Text('Toko sedang mode libur. Belum bisa menambah barang ke keranjang.')),
                                  );
                                }
                              : () async {
                                  final targetProduct = _detailedProduct ?? widget.product;
                                  await cartWishlist.addToCart(targetProduct);
                                  if (context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(content: Text('Dimasukkan ke Keranjang Offline (Hive)'), duration: Duration(seconds: 2)),
                                    );
                                  }
                                },
                          icon: const Icon(Icons.add_shopping_cart_rounded, size: 17),
                          label: const Text('Keranjang', style: TextStyle(fontSize: 11)),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: ElevatedButton(
                            key: const Key('btn_buy_now'),
                            style: _isSellerOnVacation
                                ? ElevatedButton.styleFrom(
                                    backgroundColor: AppColors.secondary.withValues(alpha: 0.3),
                                    foregroundColor: AppColors.secondary,
                                  )
                                : null,
                            onPressed: _isSellerOnVacation
                                ? () {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          _sellerVacationMessage.isNotEmpty
                                              ? 'Toko sedang libur: $_sellerVacationMessage'
                                              : 'Toko penjual sedang mode libur dan tidak menerima pesanan.',
                                        ),
                                      ),
                                    );
                                  }
                                : isDropLocked
                                    ? () async {
                                        final productKey = id.isNotEmpty ? id : title;
                                        final status =
                                            await NotificationService.scheduleDropNotification(
                                          productTitle: title,
                                          dropTimeUtc: dropTimeUtc,
                                          id: NotificationService.dropNotificationId(
                                            productKey,
                                          ),
                                        );
                                        await PreferencesService.markDropReminderActive(
                                          productKey,
                                        );
                                        if (context.mounted) {
                                          final message = switch (status) {
                                            DropScheduleStatus.scheduledBeforeRelease =>
                                              'Pengingat drop dijadwalkan. Anda diberi tahu 5 menit sebelum rilis.',
                                            DropScheduleStatus.scheduledAtRelease =>
                                              'Rilis kurang dari 5 menit lagi. Pengingat dijadwalkan saat rilis.',
                                            DropScheduleStatus.alreadyStarted =>
                                              'Drop sudah dimulai! Anda bisa langsung membeli item ini.',
                                          };
                                          ScaffoldMessenger.of(context).showSnackBar(
                                            SnackBar(content: Text(message)),
                                          );
                                        }
                                      }
                                    : () {
                                        showModalBottomSheet(
                                          context: context,
                                          isScrollControlled: true,
                                          backgroundColor: Colors.transparent,
                                          builder: (_) => CheckoutSheet(product: _detailedProduct ?? widget.product),
                                        );
                                      },
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                _isSellerOnVacation
                                    ? 'Toko Sedang Libur'
                                    : isDropLocked
                                        ? 'Ingatkan Saya'
                                        : 'Beli via Hearts Pay',
                                maxLines: 1,
                                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
        ),
      ),
    );
  }

  DateTime? _parseUtc(dynamic value) {
    if (value == null) return null;
    return DateTime.tryParse(value.toString())?.toUtc();
  }

  Widget _buildAuctionPanel(
    Map<String, dynamic> auction,
    String? status,
    String currency,
    Map<String, dynamic> fxRates,
  ) {
    final currentBid =
        (auction['currentBidIdr'] as num?)?.toDouble() ??
        (auction['startingPriceIdr'] as num?)?.toDouble() ??
        0;
    final bool isActive = status == 'ACTIVE';
    final DateTime? target = _parseUtc(
      isActive ? auction['endsAtUtc'] : auction['startsAtUtc'],
    );

    final String statusLabel = switch (status) {
      'ACTIVE' => 'Lelang sedang berlangsung',
      'SCHEDULED' => 'Lelang dijadwalkan',
      'PENDING' => 'Menunggu persetujuan admin',
      'PENDING_PAYMENT' => 'Menunggu pembayaran pemenang',
      'SETTLED' => 'Lelang selesai',
      _ => 'Informasi lelang',
    };

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.neutral,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: AppColors.tertiary.withValues(alpha: 0.4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.gavel_rounded, size: 16, color: AppColors.tertiary),
              const SizedBox(width: 6),
              const Text(
                'LELANG',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1,
                ),
              ),
              const Spacer(),
              Text(
                statusLabel,
                style: const TextStyle(fontSize: 10, color: AppColors.secondary),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            isActive ? 'Bid tertinggi' : 'Harga awal',
            style: const TextStyle(fontSize: 10, color: AppColors.secondary),
          ),
          const SizedBox(height: 2),
          Text(
            CurrencyConverter.format(currentBid, currency: currency, fxRates: fxRates),
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              fontFamily: 'monospace',
            ),
          ),
          if (target != null) ...[
            const SizedBox(height: 4),
            CountdownText(
              targetUtc: target,
              nowProvider: () => DateTime.now().toUtc(),
              prefix: isActive ? 'Sisa ' : 'Mulai dalam ',
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: AppColors.tertiary,
                fontFamily: 'monospace',
              ),
            ),
          ],
          const SizedBox(height: 10),
          OutlinedButton(
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(double.infinity, 40),
              side: const BorderSide(color: AppColors.primary),
              foregroundColor: AppColors.primary,
            ),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => AuctionDetailScreen(
                    auctionId: auction['id'].toString(),
                    initialAuction: auction,
                  ),
                ),
              );
            },
            child: const Text(
              'Lihat Detail Lelang',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildChip(String label, {bool isAccent = false, bool isHighlight = false}) {
    Color bg = AppColors.neutral;
    Color text = AppColors.primary;
    if (isHighlight) {
      bg = AppColors.tertiary;
      text = AppColors.neutral;
    } else if (isAccent) {
      bg = AppColors.muted;
      text = AppColors.primary;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AppRadius.sm),
        border: Border.all(color: isHighlight ? AppColors.tertiary : AppColors.border),
      ),
      child: Text(
        label,
        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: text),
      ),
    );
  }

  Widget _buildSubCurrency(String code, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(code, style: const TextStyle(fontSize: 9, color: AppColors.secondary, fontWeight: FontWeight.w600)),
        const SizedBox(height: 2),
        Text(value, style: const TextStyle(fontSize: 11, fontFamily: 'monospace', fontWeight: FontWeight.w600)),
      ],
    );
  }

  /// Deskripsi produk dengan pemotongan + "Baca selengkapnya".
  /// Isi penuh tetap tersedia, hanya ditampilkan bertahap.
  Widget _buildDescription(String description) {
    final bool isLong = description.length > _descriptionCollapseThreshold;
    final bool isExpanded = _isDescriptionExpanded || !isLong;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Deskripsi',
          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 1, color: AppColors.secondary),
        ),
        const SizedBox(height: 6),
        Text(
          description,
          maxLines: isExpanded ? null : 4,
          overflow: isExpanded ? TextOverflow.visible : TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 14, height: 1.5, color: AppColors.primary),
        ),
        if (isLong) ...[
          const SizedBox(height: 4),
          InkWell(
            key: const Key('btn_read_more_description'),
            onTap: () => setState(() => _isDescriptionExpanded = !_isDescriptionExpanded),
            borderRadius: BorderRadius.circular(AppRadius.sm),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    isExpanded ? 'Tampilkan lebih sedikit' : 'Baca selengkapnya',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppColors.primary,
                      decoration: TextDecoration.underline,
                      decorationColor: AppColors.primary,
                    ),
                  ),
                  const SizedBox(width: 2),
                  Icon(
                    isExpanded ? Icons.keyboard_arrow_up_rounded : Icons.keyboard_arrow_down_rounded,
                    size: 16,
                    color: AppColors.primary,
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// Full-Screen Pinch-to-Zoom & Pan Interactive Gallery (FR-61)
class FullScreenGalleryViewer extends StatefulWidget {
  final List<String> imageUrls;
  final int initialIndex;

  const FullScreenGalleryViewer({
    super.key,
    required this.imageUrls,
    this.initialIndex = 0,
  });

  @override
  State<FullScreenGalleryViewer> createState() => _FullScreenGalleryViewerState();
}

class _FullScreenGalleryViewerState extends State<FullScreenGalleryViewer> {
  late int _currentIndex;
  late PageController _pageController;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
    _pageController = PageController(initialPage: widget.initialIndex);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Stack(
          children: [
            // Swipeable PageView of zoomable images
            PageView.builder(
              controller: _pageController,
              itemCount: widget.imageUrls.length,
              onPageChanged: (i) => setState(() => _currentIndex = i),
              itemBuilder: (context, index) {
                return _InteractiveZoomImage(imageUrl: widget.imageUrls[index]);
              },
            ),

            // Top Header Overlay: Close button & Page index indicator
            Positioned(
              top: 10,
              left: 10,
              right: 10,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  GestureDetector(
                    onTap: () => Navigator.pop(context),
                    child: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.6),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.close_rounded, color: Colors.white, size: 24),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.6),
                      borderRadius: BorderRadius.circular(AppRadius.full),
                      border: Border.all(color: Colors.white24),
                    ),
                    child: Text(
                      '${_currentIndex + 1} / ${widget.imageUrls.length}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                        letterSpacing: 1,
                        fontFamily: 'monospace',
                      ),
                    ),
                  ),
                  const SizedBox(width: 40), // Balance right space
                ],
              ),
            ),

            // Bottom Dot Indicator
            if (widget.imageUrls.length > 1)
              Positioned(
                bottom: 24,
                left: 0,
                right: 0,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(widget.imageUrls.length, (idx) {
                    final isActive = idx == _currentIndex;
                    return AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      margin: const EdgeInsets.symmetric(horizontal: 4),
                      width: isActive ? 20 : 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: isActive ? Colors.white : Colors.white38,
                        borderRadius: BorderRadius.circular(3),
                      ),
                    );
                  }),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _InteractiveZoomImage extends StatefulWidget {
  final String imageUrl;

  const _InteractiveZoomImage({required this.imageUrl});

  @override
  State<_InteractiveZoomImage> createState() => _InteractiveZoomImageState();
}

class _InteractiveZoomImageState extends State<_InteractiveZoomImage> {
  final TransformationController _transController = TransformationController();
  TapDownDetails? _doubleTapDetails;

  @override
  void dispose() {
    _transController.dispose();
    super.dispose();
  }

  void _handleDoubleTap() {
    if (_transController.value != Matrix4.identity()) {
      _transController.value = Matrix4.identity();
    } else {
      final pos = _doubleTapDetails?.localPosition ?? Offset.zero;
      _transController.value = Matrix4.diagonal3Values(2.5, 2.5, 1.0)
        ..setTranslationRaw(-pos.dx * 1.5, -pos.dy * 1.5, 0.0);
    }
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onDoubleTapDown: (d) => _doubleTapDetails = d,
      onDoubleTap: _handleDoubleTap,
      child: InteractiveViewer(
        transformationController: _transController,
        minScale: 1.0,
        maxScale: 4.5,
        clipBehavior: Clip.none,
        child: Center(
          child: CachedNetworkImage(
            imageUrl: widget.imageUrl,
            fit: BoxFit.contain,
            placeholder: (_, _) => const Center(
              child: CircularProgressIndicator(color: Colors.white70, strokeWidth: 2),
            ),
            errorWidget: (_, _, _) => const Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.broken_image, color: Colors.white54, size: 48),
                SizedBox(height: 8),
                Text('Gagal memuat gambar', style: TextStyle(color: Colors.white54, fontSize: 12)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
