import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../core/constants/api_constants.dart';
import '../../core/services/api_service.dart';
import '../../core/services/hive_service.dart';
import '../../core/services/notification_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/currency_converter.dart';

class Subtab4MiniGame extends StatefulWidget {
  const Subtab4MiniGame({super.key});

  @override
  State<Subtab4MiniGame> createState() => _Subtab4MiniGameState();
}

class _FallingItem {
  double x; // 0.0 to 1.0 (relative canvas width)
  double y; // 0.0 to 1.0 (relative canvas height)
  String emoji;
  int point;
  bool isCaught = false;

  _FallingItem({
    required this.x,
    required this.y,
    required this.emoji,
    required this.point,
  });
}

class _Subtab4MiniGameState extends State<Subtab4MiniGame> {
  bool _isPlaying = false;
  int _secondsRemaining = 30;
  int _score = 0;
  int _highScore = 0;
  String? _gameSessionId;
  DateTime? _gameStartTime;

  double _basketX = 0.5; // 0.0 to 1.0 relative
  final List<_FallingItem> _items = [];
  Timer? _gameLoopTimer;
  Timer? _countdownTimer;
  final math.Random _random = math.Random();

  bool _isClaiming = false;
  Map<String, dynamic>? _claimedReward;
  List<Map<String, dynamic>> _myVouchers = [];

  @override
  void initState() {
    super.initState();
    _loadStoredData();
  }

  void _loadStoredData() {
    setState(() {
      _highScore = HiveService.getGameHighScore();
      _myVouchers = HiveService.getClaimedVouchers();
    });
  }

  Future<void> _startGame() async {
    try {
      final res = await ApiService.post(ApiConstants.gameStart) as Map<String, dynamic>?;
      if (res != null && res['gameSessionId'] != null) {
        _gameSessionId = res['gameSessionId'];
        _gameStartTime = DateTime.now();

        setState(() {
          _isPlaying = true;
          _secondsRemaining = 30;
          _score = 0;
          _items.clear();
          _claimedReward = null;
        });

        // 1-second countdown
        _countdownTimer?.cancel();
        _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
          if (!mounted) return;
          setState(() {
            _secondsRemaining--;
            if (_secondsRemaining <= 0) {
              _endGame();
            }
          });
        });

        // 40 ms game animation loop (FR-32)
        _gameLoopTimer?.cancel();
        _gameLoopTimer = Timer.periodic(const Duration(milliseconds: 40), (_) {
          if (!mounted || !_isPlaying) return;
          _updateGamePhysics();
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal memulai sesi game: $e')),
        );
      }
    }
  }

  void _updateGamePhysics() {
    // Spawn new item randomly every ~15 ticks
    if (_random.nextDouble() < 0.08 && _items.length < 6) {
      final isTrash = _random.nextDouble() < 0.25; // 25% bad items
      _items.add(_FallingItem(
        x: _random.nextDouble() * 0.85 + 0.05,
        y: 0.0,
        emoji: isTrash ? '🦠' : (_random.nextBool() ? '🧥' : '👟'),
        point: isTrash ? -15 : 10,
      ));
    }

    // Move falling items
    for (final item in _items) {
      item.y += 0.022; // Falling speed

      // Collision detection with basket at bottom (y >= 0.82)
      if (!item.isCaught && item.y >= 0.80 && item.y <= 0.92) {
        final double dist = (item.x - _basketX).abs();
        if (dist <= 0.16) {
          item.isCaught = true;
          _score = math.max(0, _score + item.point);
        }
      }
    }

    // Remove off-screen or caught items
    _items.removeWhere((item) => item.y > 1.0 || item.isCaught);
    setState(() {});
  }

  void _endGame() {
    _countdownTimer?.cancel();
    _gameLoopTimer?.cancel();
    setState(() {
      _isPlaying = false;
    });

    // Save high score
    HiveService.saveGameHighScore(_score);
    _loadStoredData();
  }

  Future<void> _claimReward() async {
    if (_gameSessionId == null) return;

    final durationSeconds = _gameStartTime != null
        ? DateTime.now().difference(_gameStartTime!).inSeconds
        : 30;

    if (durationSeconds < 25) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Durasi sesi permainan tidak valid untuk klaim voucher.')),
      );
      return;
    }

    setState(() => _isClaiming = true);

    try {
      final res = await ApiService.post(
        ApiConstants.gameClaim,
        body: {
          'gameSessionId': _gameSessionId,
          'score': _score,
        },
      ) as Map<String, dynamic>?;

      if (res != null && res['reward'] != null) {
        final reward = Map<String, dynamic>.from(res['reward'] as Map);
        await HiveService.saveClaimedVoucher(reward);

        // Instant Notification (FR-36)
        await NotificationService.showInstantNotification(
          title: '🎁 Voucher Hearts Pay Berhasil Diklaim!',
          body: 'Gunakan kode ${reward['voucherCode']} untuk diskon ${CurrencyConverter.format((reward['discountAmount'] as num).toDouble())} saat checkout.',
        );

        setState(() {
          _claimedReward = reward;
        });
        _loadStoredData();

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              backgroundColor: AppColors.statusSuccess,
              content: Text('Voucher diskon berhasil diklaim dan tersimpan di dompet Anda!'),
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal klaim reward: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isClaiming = false);
    }
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    _gameLoopTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Game Stats Row
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('SKOR SAYA', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, letterSpacing: 1.5, color: AppColors.secondary)),
                  Text('$_score Poin', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700, fontFamily: 'monospace')),
                ],
              ),
              Column(
                children: [
                  const Text('SISA WAKTU', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, letterSpacing: 1.5, color: AppColors.secondary)),
                  Text('$_secondsRemaining Detik', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, fontFamily: 'monospace', color: _secondsRemaining <= 5 ? AppColors.tertiary : AppColors.primary)),
                ],
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  const Text('REKOR TERTINGGI', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, letterSpacing: 1.5, color: AppColors.secondary)),
                  Text('$_highScore Poin', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, fontFamily: 'monospace', color: AppColors.statusSuccess)),
                ],
              ),
            ],
          ),
          const SizedBox(height: 14),

          // 2D Game Canvas Container (FR-32)
          Container(
            height: 300,
            width: double.infinity,
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(AppRadius.md),
              border: Border.all(color: AppColors.border, width: 1.5),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.md),
              child: GestureDetector(
                onHorizontalDragUpdate: (details) {
                  if (!_isPlaying) return;
                  final renderBox = context.findRenderObject() as RenderBox?;
                  final width = renderBox?.size.width ?? 320;
                  setState(() {
                    _basketX = (_basketX + details.delta.dx / width).clamp(0.08, 0.92);
                  });
                },
                child: Stack(
                  children: [
                    // Canvas Grid Pattern Background
                    CustomPaint(
                      size: const Size(double.infinity, 300),
                      painter: _GridPainter(),
                    ),

                    if (!_isPlaying)
                      Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Text(
                              'THRIFT CATCH: VINTAGE HUNTER',
                              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, fontFamily: 'serif', letterSpacing: 2),
                            ),
                            const SizedBox(height: 6),
                            const Padding(
                              padding: EdgeInsets.symmetric(horizontal: 24),
                              child: Text(
                                'Tangkap 🧥 Jaket Vintage & 👟 Sneaker (+10 poin).\nHindari 🦠 Pakaian Rusak (-15 poin).\nRaih ≥ 100 poin untuk klaim Voucher Diskon!',
                                textAlign: TextAlign.center,
                                style: TextStyle(fontSize: 11, color: AppColors.secondary, height: 1.4),
                              ),
                            ),
                            const SizedBox(height: 16),
                            ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(minimumSize: const Size(180, 42)),
                              onPressed: _startGame,
                              icon: const Icon(Icons.play_arrow_rounded, size: 20),
                              label: const Text('Mulai Main (30 Detik)', style: TextStyle(fontSize: 12)),
                            ),
                          ],
                        ),
                      ),

                    // Falling Items
                    if (_isPlaying)
                      ..._items.map((item) {
                        return Positioned(
                          left: item.x * 280,
                          top: item.y * 240,
                          child: Text(
                            item.emoji,
                            style: const TextStyle(fontSize: 28),
                          ),
                        );
                      }),

                    // Basket Thrift Bag at Bottom
                    if (_isPlaying)
                      Positioned(
                        bottom: 12,
                        left: _basketX * 280 - 24,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            color: AppColors.primary,
                            borderRadius: BorderRadius.circular(AppRadius.sm),
                            boxShadow: [
                              BoxShadow(color: Colors.black.withValues(alpha: 0.25), blurRadius: 4),
                            ],
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.shopping_basket_rounded, color: AppColors.neutral, size: 16),
                              SizedBox(width: 4),
                              Text('THRIFT BAG', style: TextStyle(fontSize: 9, fontWeight: FontWeight.w700, color: AppColors.neutral)),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Claim Reward Section (Score >= 100) (FR-33, FR-34)
          if (!_isPlaying && _score >= 100)
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.statusSuccess.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(AppRadius.md),
                border: Border.all(color: AppColors.statusSuccess),
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      const Icon(Icons.card_giftcard_rounded, color: AppColors.statusSuccess, size: 24),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Selamat! Skor Anda $_score memenuhi syarat hadiah.',
                          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.statusSuccess),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  if (_claimedReward != null)
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: AppColors.neutral,
                        borderRadius: BorderRadius.circular(AppRadius.sm),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('Kode: ${_claimedReward!['voucherCode']}', style: const TextStyle(fontFamily: 'monospace', fontWeight: FontWeight.w700)),
                          Text('Potongan ${CurrencyConverter.format((_claimedReward!['discountAmount'] as num).toDouble())}', style: const TextStyle(color: AppColors.statusSuccess, fontWeight: FontWeight.w700)),
                        ],
                      ),
                    )
                  else
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(backgroundColor: AppColors.statusSuccess),
                      onPressed: _isClaiming ? null : _claimReward,
                      child: _isClaiming
                          ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.neutral))
                          : const Text('KLAIM VOUCHER DISKON SEKARANG'),
                    ),
                ],
              ),
            ),
          const SizedBox(height: 24),

          // Vouchers List Section
          const Text(
            'VOUCHER DISKON AKTIF SAYA',
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 1.5, color: AppColors.secondary),
          ),
          const SizedBox(height: 8),

          if (_myVouchers.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.neutral,
                borderRadius: BorderRadius.circular(AppRadius.md),
                border: Border.all(color: AppColors.border),
              ),
              child: const Center(
                child: Text('Belum ada voucher yang diklaim. Mainkan game untuk meraih voucher diskon!', style: TextStyle(fontSize: 12, color: AppColors.secondary)),
              ),
            )
          else
            ListView.separated(
              physics: const NeverScrollableScrollPhysics(),
              shrinkWrap: true,
              itemCount: _myVouchers.length,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (ctx, i) {
                final v = _myVouchers[i];
                final String code = v['voucherCode'] ?? '';
                final double disc = (v['discountAmount'] as num?)?.toDouble() ?? 15000.0;
                final bool isUsed = v['isClaimed'] == true;

                return Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: AppColors.neutral,
                    borderRadius: BorderRadius.circular(AppRadius.md),
                    border: Border.all(color: isUsed ? AppColors.border : AppColors.statusSuccess),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.confirmation_number_outlined, size: 18, color: isUsed ? AppColors.secondary : AppColors.statusSuccess),
                          const SizedBox(width: 8),
                          Text(code, style: TextStyle(fontFamily: 'monospace', fontWeight: FontWeight.w700, color: isUsed ? AppColors.secondary : AppColors.primary)),
                        ],
                      ),
                      Text(
                        isUsed ? 'Sudah Digunakan' : '- ${CurrencyConverter.format(disc)}',
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: isUsed ? AppColors.secondary : AppColors.statusSuccess),
                      ),
                    ],
                  ),
                );
              },
            ),
        ],
      ),
    );
  }
}

class _GridPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = AppColors.border.withValues(alpha: 0.5)
      ..strokeWidth = 0.5;

    for (double i = 0; i < size.width; i += 30) {
      canvas.drawLine(Offset(i, 0), Offset(i, size.height), paint);
    }
    for (double j = 0; j < size.height; j += 30) {
      canvas.drawLine(Offset(0, j), Offset(size.width, j), paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
