import 'dart:async';
import 'dart:math' as math;
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:sensors_plus/sensors_plus.dart';
import '../../core/constants/api_constants.dart';
import '../../core/services/api_service.dart';
import '../../core/services/hive_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/currency_converter.dart';
import '../../providers/catalog_provider.dart';
import '../tab1_explore/product_detail_screen.dart';

class Subtab2ShakeRoulette extends StatefulWidget {
  const Subtab2ShakeRoulette({super.key});

  @override
  State<Subtab2ShakeRoulette> createState() => _Subtab2ShakeRouletteState();
}

class _Subtab2ShakeRouletteState extends State<Subtab2ShakeRoulette> with SingleTickerProviderStateMixin {
  StreamSubscription<AccelerometerEvent>? _accelerometerSubscription;
  double _currentAcceleration = 9.8; // Gravity baseline (~9.8 m/s²)
  final double _shakeThreshold = 15.0; // Trigger threshold in m/s² (FR-23)
  DateTime _lastShakeTime = DateTime.now();

  bool _isSpinning = false;
  Map<String, dynamic>? _foundGem;
  late AnimationController _spinAnimationController;

  @override
  void initState() {
    super.initState();
    _spinAnimationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    );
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
        // Trigger shake if acceleration >= 15.0 and debounce 1500 ms
        if (a >= _shakeThreshold &&
            now.difference(_lastShakeTime).inMilliseconds > 1500 &&
            !_isSpinning) {
          _lastShakeTime = now;
          _triggerRoulette();
        }
      });
    } catch (_) {
      // Fallback on platform without accelerometer
    }
  }

  Future<void> _triggerRoulette() async {
    setState(() {
      _isSpinning = true;
    });

    _spinAnimationController.repeat();

    try {
      Map<String, dynamic>? product;

      try {
        final res = await ApiService.get(ApiConstants.randomRoulette) as Map<String, dynamic>?;
        if (res != null && res['product'] != null) {
          product = Map<String, dynamic>.from(res['product'] as Map);
        }
      } catch (_) {
        // Offline fallback: random pick from cached catalog in Hive
        final cached = HiveService.getCatalogCache();
        if (cached.isNotEmpty) {
          final randomIndex = math.Random().nextInt(cached.length);
          product = cached[randomIndex];
        }
      }

      await Future.delayed(const Duration(milliseconds: 1200)); // Suspense delay
      _spinAnimationController.stop();

      if (!mounted) return;

      setState(() {
        _isSpinning = false;
        _foundGem = product;
      });

      if (product != null) {
        _showGemDialog(product);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Tidak ada produk kurasi yang tersedia saat ini.')),
        );
      }
    } catch (e) {
      _spinAnimationController.stop();
      if (mounted) {
        setState(() => _isSpinning = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal roulette: $e')),
        );
      }
    }
  }

  void _showGemDialog(Map<String, dynamic> product) {
    final catalog = context.read<CatalogProvider>();
    final currency = catalog.selectedCurrency;
    final fxRates = catalog.fxRates;
    final double priceIdr = (product['priceIdr'] as num?)?.toDouble() ?? 0.0;

    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: AppColors.neutral,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.md)),
        contentPadding: const EdgeInsets.all(18),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: AppColors.tertiary,
                borderRadius: BorderRadius.circular(AppRadius.sm),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.auto_awesome, color: AppColors.neutral, size: 14),
                  SizedBox(width: 6),
                  Text('HIDDEN GEM DITEMUKAN!', style: TextStyle(color: AppColors.neutral, fontWeight: FontWeight.w700, fontSize: 11, letterSpacing: 1)),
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
                errorWidget: (_, _, _) => const Icon(Icons.broken_image),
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
              onPressed: () {
                Navigator.pop(context);
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => ProductDetailScreen(product: product)),
                );
              },
              child: const Text('LIHAT PASPOR & BELI'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    _accelerometerSubscription?.cancel();
    _spinAnimationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final double meterFraction = (_currentAcceleration / 25.0).clamp(0.0, 1.0);
    final bool isNearThreshold = _currentAcceleration >= _shakeThreshold;

    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      child: Column(
        children: [
          // Header Card
          Container(
            padding: const EdgeInsets.all(20),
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
                    Icon(Icons.vibration_rounded, size: 20, color: AppColors.primary),
                    SizedBox(width: 8),
                    Text(
                      'SHAKE-TO-THRIFT ROULETTE',
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, letterSpacing: 1.5, fontFamily: 'serif'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                const Text(
                  'Goyangkan ponsel Anda dengan kuat (≥ 15 m/s²) untuk mengacak koleksi Hidden Gem preloved langka dari penjual terverifikasi.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12, color: AppColors.secondary, height: 1.4),
                ),
                const SizedBox(height: 20),

                // Animated Spinning Hanger
                RotationTransition(
                  turns: _spinAnimationController,
                  child: Container(
                    width: 100,
                    height: 100,
                    decoration: BoxDecoration(
                      color: isNearThreshold ? AppColors.tertiary.withValues(alpha: 0.15) : AppColors.surface,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: isNearThreshold ? AppColors.tertiary : AppColors.border,
                        width: 2,
                      ),
                    ),
                    child: Icon(
                      Icons.checkroom_rounded,
                      size: 52,
                      color: isNearThreshold ? AppColors.tertiary : AppColors.primary,
                    ),
                  ),
                ),
                const SizedBox(height: 20),

                // Real-time Sensor Accelerometer Meter Bar (FR-23)
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Sensor Accelerometer:', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: AppColors.secondary)),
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
                    minHeight: 10,
                    backgroundColor: AppColors.surface,
                    valueColor: AlwaysStoppedAnimation<Color>(
                      isNearThreshold ? AppColors.tertiary : AppColors.primary,
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                const Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('0 m/s²', style: TextStyle(fontSize: 9, color: AppColors.secondary)),
                    Text('Target Trigger: 15.0 m/s²', style: TextStyle(fontSize: 9, color: AppColors.tertiary, fontWeight: FontWeight.w700)),
                    Text('25 m/s²', style: TextStyle(fontSize: 9, color: AppColors.secondary)),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),

          // Simulation Button for Emulator & Desktop (FR-23 Testing Aid)
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(double.infinity, 48),
              side: const BorderSide(color: AppColors.primary, width: 1.5),
            ),
            onPressed: _isSpinning ? null : _triggerRoulette,
            icon: _isSpinning
                ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.bolt_rounded, size: 20, color: AppColors.primary),
            label: Text(
              _isSpinning ? 'Sedang Mengacak Koleksi...' : '⚡ Uji Simulasi Guncangan (Emulator)',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
          const SizedBox(height: 24),

          // Last Found Gem Quick Card (if exists)
          if (_foundGem != null) ...[
            const Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'HASIL GUNCANGAN TERAKHIR:',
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
                        width: 50,
                        height: 50,
                        fit: BoxFit.cover,
                        errorWidget: (_, _, _) => const Icon(Icons.broken_image),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(_foundGem!['title'] ?? '', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600), maxLines: 1),
                          const SizedBox(height: 2),
                          Text('${_foundGem!['category']} • ${_foundGem!['conditionRating']}', style: const TextStyle(fontSize: 11, color: AppColors.secondary)),
                        ],
                      ),
                    ),
                    const Icon(Icons.chevron_right_rounded),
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
