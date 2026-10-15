import 'dart:async';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:sensors_plus/sensors_plus.dart';
import '../../core/constants/api_constants.dart';
import '../../core/services/api_service.dart';
import '../../core/services/notification_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/currency_converter.dart';
import '../../core/utils/time_converter.dart';
import '../../providers/cart_wishlist_provider.dart';
import '../../providers/catalog_provider.dart';
import 'checkout_sheet.dart';

class ProductDetailScreen extends StatefulWidget {
  final Map<String, dynamic> product;

  const ProductDetailScreen({super.key, required this.product});

  @override
  State<ProductDetailScreen> createState() => _ProductDetailScreenState();
}

class _ProductDetailScreenState extends State<ProductDetailScreen> {
  // Gyroscope tilt variables (FR-24)
  StreamSubscription<GyroscopeEvent>? _gyroscopeSubscription;
  double _tiltX = 0.0;
  double _tiltY = 0.0;

  bool _isVerifyingChain = false;
  List<Map<String, dynamic>> _blockchainBlocks = [];

  @override
  void initState() {
    super.initState();
    _loadBlockchainData();
    _initGyroscope();
  }

  void _initGyroscope() {
    try {
      _gyroscopeSubscription = gyroscopeEventStream().listen((event) {
        if (!mounted) return;
        setState(() {
          // Accumulate and clamp tilt smoothly
          _tiltX = (_tiltX + event.y * 1.5).clamp(-16.0, 16.0);
          _tiltY = (_tiltY + event.x * 1.5).clamp(-16.0, 16.0);
        });
      });
    } catch (_) {
      // Gyroscope unavailable on emulator / desktop fallback
    }
  }

  Future<void> _loadBlockchainData() async {
    try {
      final pid = widget.product['id'];
      final res = await ApiService.get('${ApiConstants.products}/$pid') as Map<String, dynamic>?;
      if (res != null && res['product'] != null && res['product']['blockchain'] != null) {
        if (!mounted) return;
        setState(() {
          _blockchainBlocks = (res['product']['blockchain'] as List)
              .map((b) => Map<String, dynamic>.from(b as Map))
              .toList();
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

  @override
  void dispose() {
    _gyroscopeSubscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final catalog = context.watch<CatalogProvider>();
    final cartWishlist = context.watch<CartWishlistProvider>();
    final currency = catalog.selectedCurrency;
    final fxRates = catalog.fxRates;

    final String id = widget.product['id'] ?? '';
    final String title = widget.product['title'] ?? 'Preloved Item';
    final String description = widget.product['description'] ?? '-';
    final String category = widget.product['category'] ?? '-';
    final String size = widget.product['size'] ?? '-';
    final String condition = widget.product['conditionRating'] ?? '-';
    final double priceIdr = (widget.product['priceIdr'] as num?)?.toDouble() ?? 0.0;
    final String imageUrl = ApiConstants.resolveImageUrl(widget.product['imageUrl']);
    final bool isTimedDrop = widget.product['isTimedDrop'] == true;
    final DateTime? dropTimeUtc = widget.product['dropTimeUtc'] != null
        ? DateTime.parse(widget.product['dropTimeUtc'].toString())
        : null;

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
            // 1. Interactive 3D Parallax Tilt Image Inspector (FR-24)
            Stack(
              children: [
                ClipRect(
                  child: Container(
                    height: 320,
                    width: double.infinity,
                    color: AppColors.muted,
                    child: Transform.translate(
                      offset: Offset(_tiltX, _tiltY),
                      child: Transform.scale(
                        scale: 1.12, // Slight zoom allows smooth parallax movement without edge gaps
                        child: CachedNetworkImage(
                          imageUrl: imageUrl,
                          fit: BoxFit.cover,
                          errorWidget: (_, _, _) => const Center(
                            child: Icon(Icons.broken_image, size: 48, color: AppColors.secondary),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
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
                        Text(
                          'Tilt Gyro: ${_tiltX.toStringAsFixed(1)}° / ${_tiltY.toStringAsFixed(1)}°',
                          style: const TextStyle(fontSize: 10, color: AppColors.neutral, fontFamily: 'monospace'),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),

            Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Badges Row
                  Wrap(
                    spacing: 8,
                    children: [
                      _buildChip(category),
                      _buildChip('Size $size'),
                      _buildChip(condition, isAccent: true),
                      if (isTimedDrop)
                        _buildChip('EXCLUSIVE DROP', isHighlight: true),
                    ],
                  ),
                  const SizedBox(height: 12),

                  // Title
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                      fontFamily: 'serif',
                      color: AppColors.primary,
                      height: 1.25,
                    ),
                  ),
                  const SizedBox(height: 16),

                  // 2. Cross-Border Price Panel (FR-20, FR-22)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: AppColors.neutral,
                      borderRadius: BorderRadius.circular(AppRadius.md),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'NILAI ESTIMASI 4 MATA UANG',
                          style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, letterSpacing: 1.5, color: AppColors.secondary),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          CurrencyConverter.format(priceIdr, currency: currency, fxRates: fxRates),
                          style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w700, fontFamily: 'monospace', color: AppColors.primary),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            _buildSubCurrency('IDR', CurrencyConverter.format(priceIdr, currency: 'IDR', fxRates: fxRates)),
                            _buildSubCurrency('USD', CurrencyConverter.format(priceIdr, currency: 'USD', fxRates: fxRates)),
                            _buildSubCurrency('GBP', CurrencyConverter.format(priceIdr, currency: 'GBP', fxRates: fxRates)),
                            _buildSubCurrency('EUR', CurrencyConverter.format(priceIdr, currency: 'EUR', fxRates: fxRates)),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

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
                                  const Text('JADWAL RILIS 4 ZONA WAKTU', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 1)),
                                ],
                              ),
                              if (isDropLocked)
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(color: AppColors.tertiary, borderRadius: BorderRadius.circular(AppRadius.sm)),
                                  child: const Text('TERKUNCI', style: TextStyle(fontSize: 9, fontWeight: FontWeight.w700, color: AppColors.neutral)),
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
                    const SizedBox(height: 16),
                  ],

                  // Description
                  const Text('DESKRIPSI KURASI', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 1, color: AppColors.secondary)),
                  const SizedBox(height: 6),
                  Text(
                    description,
                    style: const TextStyle(fontSize: 14, height: 1.5, color: AppColors.primary),
                  ),
                  const SizedBox(height: 24),

                  // 4. Digital Garment Passport Card (Hologram + Blockchain Chain History) (FR-24, FR-29, FR-31, FR-41)
                  Container(
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: AppColors.neutral,
                      borderRadius: BorderRadius.circular(AppRadius.md),
                      border: Border.all(color: AppColors.border, width: 1.5),
                    ),
                    child: Stack(
                      children: [
                        // Gyroscope Holographic Glare Layer
                        Positioned.fill(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(AppRadius.md),
                            child: Opacity(
                              opacity: 0.12,
                              child: Container(
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    begin: Alignment(-1.0 + (_tiltX / 10), -1.0 + (_tiltY / 10)),
                                    end: Alignment(1.0 + (_tiltX / 10), 1.0 + (_tiltY / 10)),
                                    colors: const [
                                      Colors.red,
                                      Colors.amber,
                                      Colors.green,
                                      Colors.blue,
                                      Colors.purple,
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),

                        // Card Content
                        Padding(
                          padding: const EdgeInsets.all(18),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  const Row(
                                    children: [
                                      Icon(Icons.shield_outlined, size: 18, color: AppColors.primary),
                                      SizedBox(width: 8),
                                      Text(
                                        'DIGITAL GARMENT PASSPORT',
                                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 1.5, fontFamily: 'serif'),
                                      ),
                                    ],
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: AppColors.statusSuccess.withValues(alpha: 0.15),
                                      borderRadius: BorderRadius.circular(AppRadius.sm),
                                    ),
                                    child: const Text('SHA-256 Chain', style: TextStyle(fontSize: 9, fontWeight: FontWeight.w700, color: AppColors.statusSuccess)),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              const Text(
                                'Sertifikat keaslian dan riwayat kepemilikan yang dicatat deterministik pada hash chain (Hologram stiker bergerak dengan sensor kemiringan ponsel).',
                                style: TextStyle(fontSize: 11, color: AppColors.secondary, height: 1.3),
                              ),
                              const Divider(height: 24, color: AppColors.border),

                              // Blocks Timeline
                              if (_blockchainBlocks.isEmpty)
                                const Text('Memuat riwayat blok blockchain...', style: TextStyle(fontSize: 12, color: AppColors.secondary))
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
                                              Text(
                                                index == 0 ? 'Block #0 (Genesis)' : 'Block #$index (Ownership Transfer)',
                                                style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
                                              ),
                                              Text(bDate, style: const TextStyle(fontSize: 10, color: AppColors.secondary)),
                                            ],
                                          ),
                                          const SizedBox(height: 4),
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

                              const SizedBox(height: 12),
                              OutlinedButton.icon(
                                style: OutlinedButton.styleFrom(minimumSize: const Size(double.infinity, 40)),
                                onPressed: _isVerifyingChain ? null : _verifyBlockchainChain,
                                icon: _isVerifyingChain
                                    ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 1.5))
                                    : const Icon(Icons.check_circle_outline, size: 16),
                                label: const Text('Verify Chain Authenticity (Audit SHA-256)', style: TextStyle(fontSize: 12)),
                              ),
                            ],
                          ),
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
          child: Row(
            children: [
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(54, 48),
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                ),
                onPressed: () async {
                  await cartWishlist.addToCart(widget.product);
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Dimasukkan ke Keranjang Offline (Hive)'), duration: Duration(seconds: 2)),
                    );
                  }
                },
                icon: const Icon(Icons.add_shopping_cart_rounded, size: 20),
                label: const Text('+ Keranjang', style: TextStyle(fontSize: 12)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: ElevatedButton(
                  onPressed: isDropLocked
                      ? () async {
                          await NotificationService.scheduleDropNotification(
                            productTitle: title,
                            dropTimeUtc: dropTimeUtc,
                          );
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('Pengingat drop terpasang! Anda akan diberi tahu 5 menit sebelum rilis.')),
                            );
                          }
                        }
                      : () {
                          showModalBottomSheet(
                            context: context,
                            isScrollControlled: true,
                            backgroundColor: Colors.transparent,
                            builder: (_) => CheckoutSheet(product: widget.product),
                          );
                        },
                  child: Text(
                    isDropLocked ? 'BELUM RILIS — REMIND ME' : 'BELI VIA HEARTS PAY',
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                ),
              ),
            ],
          ),
        ),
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
}
