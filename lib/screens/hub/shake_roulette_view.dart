import 'dart:async';
import 'dart:math' as math;
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:sensors_plus/sensors_plus.dart';
import '../../core/constants/api_constants.dart';
import '../../core/services/api_service.dart';
import '../../core/services/hive_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/currency_converter.dart';
import '../../providers/catalog_provider.dart';
import '../catalog/product_detail_screen.dart';

class Subtab2ShakeRoulette extends StatefulWidget {
  const Subtab2ShakeRoulette({super.key});

  @override
  State<Subtab2ShakeRoulette> createState() => _Subtab2ShakeRouletteState();
}

class _Subtab2ShakeRouletteState extends State<Subtab2ShakeRoulette> with SingleTickerProviderStateMixin {
  // Accelerometer Sensor (FR-23)
  StreamSubscription<AccelerometerEvent>? _accelerometerSubscription;
  double _currentAcceleration = 9.8;
  final double _shakeThreshold = 15.0; // Trigger threshold in m/s²
  DateTime _lastShakeTime = DateTime.now();

  // Wheel of Fortune Animation & Micro-haptics (FR-54)
  late AnimationController _wheelController;
  late Animation<double> _wheelAnimation;
  double _currentWheelAngle = 0.0;
  double _startWheelAngle = 0.0;
  double _targetWheelAngle = 0.0;
  int _lastTickSector = -1;
  bool _isSpinning = false;

  Map<String, dynamic>? _foundGem;
  final math.Random _random = math.Random();

  // 8 Curated Wheel of Fortune Sectors
  static const List<Map<String, dynamic>> _wheelSectors = [
    {'title': 'JACKET', 'color': Color(0xFF1E272C), 'icon': Icons.dry_cleaning_rounded},
    {'title': 'SNEAKER', 'color': Color(0xFF3E2723), 'icon': Icons.ice_skating_rounded},
    {'title': 'LEATHER', 'color': Color(0xFF37474F), 'icon': Icons.work_outline_rounded},
    {'title': 'JEWELRY', 'color': Color(0xFF4A148C), 'icon': Icons.diamond_outlined},
    {'title': 'ARCHIVE', 'color': Color(0xFF7A1C1C), 'icon': Icons.inventory_2_outlined},
    {'title': 'GRAIL', 'color': Color(0xFFB8860B), 'icon': Icons.military_tech_rounded},
    {'title': 'DENIM', 'color': Color(0xFF1B5E20), 'icon': Icons.checkroom_rounded},
    {'title': 'RETRO', 'color': Color(0xFF263238), 'icon': Icons.watch_outlined},
  ];

  // Static Fallback Curated Archival Vintage Gems (FR-70: Guaranteed Non-Null)
  static const List<Map<String, dynamic>> _staticArchivalGems = [
    {
      'id': 'gem_archival_1',
      'title': 'Vintage Leather Biker Jacket 90s',
      'brand': 'Schott NYC Archive',
      'category': 'Outerwear',
      'size': 'L',
      'conditionRating': '9/10 Mint',
      'priceIdr': 3850000,
      'imageUrl': 'https://images.unsplash.com/photo-1551028719-00167b16eac5?w=800',
      'description': 'Heavyweight steerhide motorcycle jacket from the early 90s with original Talon zippers and archival patina.',
      'material': 'Steerhide Leather',
      'authenticityHash': '0x7f4c9a1b2e3d4f5a6b7c8d9e0f1a2b3c4d5e6f7a',
    },
    {
      'id': 'gem_archival_2',
      'title': 'Archival Denim Chore Coat 1984',
      'brand': 'Heritage Indigo Co.',
      'category': 'Outerwear',
      'size': 'M',
      'conditionRating': '8.5/10 Worn In',
      'priceIdr': 2450000,
      'imageUrl': 'https://images.unsplash.com/photo-1576995853123-5a10305d93c0?w=800',
      'description': 'Selvedge indigo Japanese denim chore coat with contrast triple-stitching and vintage brass donut buttons.',
      'material': '100% Selvedge Denim',
      'authenticityHash': '0x8a9b0c1d2e3f4a5b6c7d8e9f0a1b2c3d4e5f6a7b',
    },
    {
      'id': 'gem_archival_3',
      'title': '1996 World Tour Single Stitch Tee',
      'brand': 'Archival Concert Tees',
      'category': 'Tops',
      'size': 'XL',
      'conditionRating': '8/10 Sun Faded',
      'priceIdr': 1650000,
      'imageUrl': 'https://images.unsplash.com/photo-1521572267360-ee0c2909d518?w=800',
      'description': 'Rare licensed 1996 tour t-shirt with single-stitch hems, washed distress patina, and authentic tag.',
      'material': '100% Ring-spun Cotton',
      'authenticityHash': '0x9c0d1e2f3a4b5c6d7e8f9a0b1c2d3e4f5a6b7c8d',
    },
    {
      'id': 'gem_archival_4',
      'title': 'Retro 1988 Low Runner OG',
      'brand': 'Track Archive Originals',
      'category': 'Footwear',
      'size': '42 EUR',
      'conditionRating': '9/10 Deadstock',
      'priceIdr': 2950000,
      'imageUrl': 'https://images.unsplash.com/photo-1552346154-21d32810aba3?w=800',
      'description': 'Deadstock 1988 track running silhouette in bone white and dark pine green with aged vintage yellow soles.',
      'material': 'Suede & Nylon Mesh',
      'authenticityHash': '0xa1b2c3d4e5f6a7b8c9d0e1f2a3b4c5d6e7f8a9b0',
    },
  ];

  @override
  void initState() {
    super.initState();
    _wheelController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3200),
    );

    _wheelAnimation = CurvedAnimation(
      parent: _wheelController,
      curve: Curves.easeOutCubic,
    )..addListener(_onWheelTick);

    _initAccelerometer();
  }

  void _initAccelerometer() {
    try {
      _accelerometerSubscription = accelerometerEventStream().listen((event) {
        final double a = math.sqrt(
          event.x * event.x + event.y * event.y + event.z * event.z,
        );

        if (!mounted) return;
        setState(() {
          _currentAcceleration = a;
        });

        final now = DateTime.now();
        // Trigger shake if acceleration >= 15.0 and debounce 1800 ms
        if (a >= _shakeThreshold &&
            now.difference(_lastShakeTime).inMilliseconds > 1800 &&
            !_isSpinning) {
          _lastShakeTime = now;
          _spinWheelOfFortune();
        }
      });
    } catch (_) {
      // Accelerometer unavailable on emulator / desktop fallback
    }
  }

  void _onWheelTick() {
    final angle = _startWheelAngle + (_targetWheelAngle - _startWheelAngle) * _wheelAnimation.value;
    setState(() {
      _currentWheelAngle = angle;
    });

    // Detect peg crossings (16 pegs = every pi/8 radians / 22.5 degrees) for micro-haptic ticks
    final int tickSector = (angle / (math.pi / 8)).floor();
    if (tickSector != _lastTickSector) {
      _lastTickSector = tickSector;
      HapticFeedback.selectionClick();
    }
  }

  Map<String, dynamic> _getFallbackGem() {
    try {
      final cached = HiveService.getCatalogCache();
      if (cached.isNotEmpty) {
        final randomIndex = _random.nextInt(cached.length);
        return Map<String, dynamic>.from(cached[randomIndex]);
      }
    } catch (_) {}
    final randomIndex = _random.nextInt(_staticArchivalGems.length);
    return Map<String, dynamic>.from(_staticArchivalGems[randomIndex]);
  }

  Future<void> _spinWheelOfFortune() async {
    if (_isSpinning) return;

    setState(() {
      _isSpinning = true;
      // Pre-assign fallback immediately so _pendingGem is NEVER null (FR-70)
      _pendingGem = _getFallbackGem();
    });

    try {
      HapticFeedback.mediumImpact();
    } catch (_) {}

    // Randomize spin: 5 to 8 full revolutions + random sector offset
    final double extraTurns = 5.0 + _random.nextDouble() * 3.0;
    _startWheelAngle = _currentWheelAngle % (2 * math.pi);
    _targetWheelAngle = _startWheelAngle + extraTurns * 2 * math.pi;

    // Fetch product concurrently during the spin animation
    final fetchFuture = _fetchRandomGem();

    try {
      _wheelController.reset();
      await _wheelController.forward().timeout(
        const Duration(milliseconds: 3600),
        onTimeout: () {
          _wheelController.value = 1.0;
        },
      );
    } catch (_) {
      _wheelController.value = 1.0;
    }

    // Await quick gem resolution if still pending
    try {
      await fetchFuture.timeout(const Duration(milliseconds: 400), onTimeout: () {});
    } catch (_) {}

    if (!mounted) return;

    try {
      HapticFeedback.mediumImpact();
    } catch (_) {}

    final prize = _pendingGem ?? _getFallbackGem();

    setState(() {
      _isSpinning = false;
      _foundGem = prize;
    });

    if (mounted) {
      _showGemDialog(prize);
    }
  }

  Map<String, dynamic>? _pendingGem;

  Future<void> _fetchRandomGem() async {
    try {
      final res = await ApiService.get(ApiConstants.randomRoulette).timeout(
        const Duration(milliseconds: 2500),
      ) as Map<String, dynamic>?;

      if (res != null && res['product'] != null) {
        final productMap = Map<String, dynamic>.from(res['product'] as Map);
        if (productMap.isNotEmpty) {
          _pendingGem = productMap;
          return;
        }
      }
    } catch (_) {
      // API call failed or timed out -> fallback to cache or static
    }

    _pendingGem = _getFallbackGem();
  }

  void _showGemDialog(Map<String, dynamic> product) {
    final catalog = context.read<CatalogProvider>();
    final currency = catalog.selectedCurrency;
    final fxRates = catalog.fxRates;
    final double priceIdr = (product['priceIdr'] as num?)?.toDouble() ?? 0.0;

    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (dialogCtx) => Dialog(
        backgroundColor: AppColors.neutral,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.lg)),
        insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
        child: Container(
          constraints: const BoxConstraints(maxWidth: 380),
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                decoration: BoxDecoration(
                  color: AppColors.tertiary,
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.auto_awesome, color: AppColors.neutral, size: 14),
                    SizedBox(width: 6),
                    Text(
                      'HIDDEN GEM DITEMUKAN!',
                      style: TextStyle(color: AppColors.neutral, fontWeight: FontWeight.w700, fontSize: 11, letterSpacing: 1),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              ClipRRect(
                borderRadius: BorderRadius.circular(AppRadius.md),
                child: CachedNetworkImage(
                  imageUrl: ApiConstants.resolveImageUrl(product['imageUrl']),
                  height: 160,
                  width: double.infinity,
                  fit: BoxFit.cover,
                  errorWidget: (_, _, _) => Container(
                    height: 160,
                    color: AppColors.surface,
                    child: const Center(child: Icon(Icons.broken_image, size: 40)),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                product['title'] ?? '',
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, fontFamily: 'serif'),
              ),
              const SizedBox(height: 4),
              Text(
                '${product['category']} • Size ${product['size']} • ${product['conditionRating']}',
                style: const TextStyle(fontSize: 12, color: AppColors.secondary),
              ),
              const SizedBox(height: 8),
              Text(
                CurrencyConverter.format(priceIdr, currency: currency, fxRates: fxRates),
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, fontFamily: 'monospace', color: AppColors.primary),
              ),
              const SizedBox(height: 16),
              ElevatedButton(
                style: ElevatedButton.styleFrom(minimumSize: const Size(double.infinity, 44)),
                onPressed: () {
                  Navigator.pop(dialogCtx);
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => ProductDetailScreen(product: product)),
                  );
                },
                child: const Text('LIHAT PASPOR & BELI'),
              ),
              const SizedBox(height: 8),
              TextButton(
                onPressed: () => Navigator.pop(dialogCtx),
                child: const Text('Tutup', style: TextStyle(color: AppColors.secondary, fontSize: 12)),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _accelerometerSubscription?.cancel();
    _wheelController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final double meterFraction = (_currentAcceleration / 25.0).clamp(0.0, 1.0);
    final bool isNearThreshold = _currentAcceleration >= _shakeThreshold;

    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
      child: Column(
        children: [
          // Header Card
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: AppColors.neutral,
              borderRadius: BorderRadius.circular(AppRadius.md),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              children: [
                const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.stars_rounded, size: 20, color: Color(0xFFD4AF37)),
                    SizedBox(width: 8),
                    Text(
                      'WHEEL OF FORTUNE ROULETTE',
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, letterSpacing: 1.5, fontFamily: 'serif'),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                const Text(
                  'Goyangkan ponsel (≥ 15 m/s²) ATAU tekan tombol putar manual untuk memutar roda keberuntungan kurasi vintage langka.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 11.5, color: AppColors.secondary, height: 1.4),
                ),
                const SizedBox(height: 18),

                // Wheel of Fortune Visual Container (FR-54)
                SizedBox(
                  height: 270,
                  width: 270,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      // Spinning Wheel Canvas
                      Transform.rotate(
                        angle: _currentWheelAngle,
                        child: CustomPaint(
                          size: const Size(260, 260),
                          painter: _WheelOfFortunePainter(sectors: _wheelSectors),
                        ),
                      ),

                      // Center Hub Badge
                      Container(
                        width: 62,
                        height: 62,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: const LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              Color(0xFFFFDF73),
                              Color(0xFFD4AF37),
                              Color(0xFF8C6D1F),
                            ],
                          ),
                          border: Border.all(color: Colors.white, width: 2.5),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.4),
                              blurRadius: 8,
                              offset: const Offset(0, 3),
                            ),
                          ],
                        ),
                        child: const Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.auto_awesome, size: 18, color: Colors.black87),
                              Text(
                                'HEARTS',
                                style: TextStyle(
                                  fontSize: 7.5,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: 0.8,
                                  color: Colors.black87,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),

                      // Top Needle Pointer with pivot (Points down to 12 o'clock sector)
                      Positioned(
                        top: 0,
                        child: Column(
                          children: [
                            Container(
                              width: 14,
                              height: 14,
                              decoration: BoxDecoration(
                                color: const Color(0xFFD4AF37),
                                shape: BoxShape.circle,
                                border: Border.all(color: Colors.white, width: 2),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.3),
                                    blurRadius: 4,
                                  ),
                                ],
                              ),
                            ),
                            ClipPath(
                              clipper: _PointerClipper(),
                              child: Container(
                                width: 22,
                                height: 26,
                                decoration: const BoxDecoration(
                                  gradient: LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: [
                                      Color(0xFFD4AF37),
                                      Color(0xFFDB2124), // Crimson needle tip
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 18),

                // Real-time Sensor Accelerometer Meter Bar (FR-23)
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Sensor Guncangan:', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: AppColors.secondary)),
                    Text(
                      '${_currentAcceleration.toStringAsFixed(1)} m/s²',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        fontFamily: 'monospace',
                        color: isNearThreshold ? AppColors.tertiary : AppColors.primary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(AppRadius.full),
                  child: LinearProgressIndicator(
                    value: meterFraction,
                    minHeight: 8,
                    backgroundColor: AppColors.surface,
                    valueColor: AlwaysStoppedAnimation<Color>(
                      isNearThreshold ? AppColors.tertiary : AppColors.primary,
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                const Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('0 m/s²', style: TextStyle(fontSize: 9, color: AppColors.secondary)),
                    Text('Ambang: ≥ 15.0 m/s²', style: TextStyle(fontSize: 9, color: AppColors.tertiary, fontWeight: FontWeight.w700)),
                    Text('25 m/s²', style: TextStyle(fontSize: 9, color: AppColors.secondary)),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),

          // Primary Manual Spin Button
          ElevatedButton.icon(
            key: const Key('btn_spin_wheel_manual'),
            style: ElevatedButton.styleFrom(
              minimumSize: const Size(double.infinity, 50),
              backgroundColor: AppColors.primary,
              foregroundColor: AppColors.neutral,
            ),
            onPressed: _isSpinning ? null : _spinWheelOfFortune,
            icon: _isSpinning
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.neutral))
                : const Icon(Icons.rotate_right_rounded, size: 22),
            label: Text(
              _isSpinning ? 'SEDANG MEMUTAR RODA...' : 'PUTAR RODA SEKARANG',
              style: const TextStyle(fontWeight: FontWeight.w700, letterSpacing: 1.2, fontSize: 13),
            ),
          ),
          const SizedBox(height: 20),

          // Last Found Gem Quick Card (if exists)
          if (_foundGem != null) ...[
            const Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'HASIL PUTARAN TERAKHIR:',
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 1.5, color: AppColors.secondary),
              ),
            ),
            const SizedBox(height: 8),
            GestureDetector(
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => ProductDetailScreen(product: _foundGem!)),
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
                    ClipRRect(
                      borderRadius: BorderRadius.circular(AppRadius.sm),
                      child: CachedNetworkImage(
                        imageUrl: ApiConstants.resolveImageUrl(_foundGem!['imageUrl']),
                        width: 60,
                        height: 60,
                        fit: BoxFit.cover,
                        errorWidget: (_, _, _) => const Icon(Icons.broken_image),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _foundGem!['title'] ?? '',
                            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${_foundGem!['category']} • Size ${_foundGem!['size']}',
                            style: const TextStyle(fontSize: 11, color: AppColors.secondary),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            CurrencyConverter.format((_foundGem!['priceIdr'] as num).toDouble()),
                            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, fontFamily: 'monospace', color: AppColors.primary),
                          ),
                        ],
                      ),
                    ),
                    const Icon(Icons.chevron_right_rounded, color: AppColors.secondary),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _WheelOfFortunePainter extends CustomPainter {
  final List<Map<String, dynamic>> sectors;

  const _WheelOfFortunePainter({required this.sectors});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2;
    final int count = sectors.length;
    final double sweepAngle = (2 * math.pi) / count;

    // Draw outer golden rim
    final rimPaint = Paint()
      ..color = const Color(0xFFD4AF37)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6.0;
    canvas.drawCircle(center, radius - 3, rimPaint);

    final sectorPaint = Paint()..style = PaintingStyle.fill;
    final dividerPaint = Paint()
      ..color = const Color(0xFFD4AF37)
      ..strokeWidth = 1.5;

    final textPainter = TextPainter(
      textAlign: TextAlign.center,
      textDirection: TextDirection.ltr,
    );

    for (int i = 0; i < count; i++) {
      final startAngle = i * sweepAngle - (math.pi / 2);
      final sector = sectors[i];

      // Draw sector wedge
      sectorPaint.color = sector['color'] as Color;
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius - 6),
        startAngle,
        sweepAngle,
        true,
        sectorPaint,
      );

      // Draw divider line
      final lineEndX = center.dx + (radius - 6) * math.cos(startAngle);
      final lineEndY = center.dy + (radius - 6) * math.sin(startAngle);
      canvas.drawLine(center, Offset(lineEndX, lineEndY), dividerPaint);

      // Draw sector label
      final midAngle = startAngle + sweepAngle / 2;
      final textRadius = radius * 0.62;
      final tx = center.dx + textRadius * math.cos(midAngle);
      final ty = center.dy + textRadius * math.sin(midAngle);

      canvas.save();
      canvas.translate(tx, ty);
      canvas.rotate(midAngle + math.pi / 2);

      textPainter.text = TextSpan(
        text: sector['title'] as String,
        style: const TextStyle(
          fontSize: 8.5,
          fontWeight: FontWeight.w800,
          color: Colors.white,
          letterSpacing: 0.5,
        ),
      );
      textPainter.layout();
      textPainter.paint(
        canvas,
        Offset(-textPainter.width / 2, -textPainter.height / 2),
      );
      canvas.restore();
    }

    // Outer brass pegs/studs (16 studs around rim)
    final studPaint = Paint()..color = const Color(0xFFFFDF73);
    for (int j = 0; j < 16; j++) {
      final studAngle = j * (math.pi / 8);
      final sx = center.dx + (radius - 3) * math.cos(studAngle);
      final sy = center.dy + (radius - 3) * math.sin(studAngle);
      canvas.drawCircle(Offset(sx, sy), 2.2, studPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _WheelOfFortunePainter oldDelegate) => false;
}

class _PointerClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size size) {
    final path = Path();
    path.moveTo(0, 0);
    path.lineTo(size.width, 0);
    path.lineTo(size.width / 2, size.height);
    path.close();
    return path;
  }

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}
