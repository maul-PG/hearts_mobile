import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:sensors_plus/sensors_plus.dart';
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

enum VaultRarityTier {
  common,
  rare,
  grail,
}

class _Subtab4MiniGameState extends State<Subtab4MiniGame> with SingleTickerProviderStateMixin {
  // Session & Daily Quota State (FR-34)
  bool _isLoadingStatus = true;
  bool _canPlayToday = true;
  String? _gameSessionId;
  DateTime? _gameStartTime;

  // Vault Mechanism State (FR-32)
  bool _isPlaying = false;
  bool _isUnlocked = false;
  double _currentDialAngle = 0.0; // In degrees: 0 to 360
  int _lastHapticTick = 0;
  double _lastTouchAngle = 0.0;

  // 3-Combination Pin System (Target dial positions 0..99)
  final List<int> _targetPins = [25, 60, 15]; // In vault dial numbers
  final List<bool> _unlockedPins = [false, false, false];
  int _currentPinIndex = 0;

  // Gyroscope subscription
  StreamSubscription<GyroscopeEvent>? _gyroscopeSubscription;

  // Vault Door Opening Animation (FR-32)
  late AnimationController _doorAnimationController;
  late Animation<double> _doorAngleAnimation;

  // Reward Drop State (FR-33)
  VaultRarityTier? _droppedTier;
  bool _isClaiming = false;
  Map<String, dynamic>? _claimedReward;
  List<Map<String, dynamic>> _myVouchers = [];

  final math.Random _random = math.Random();

  @override
  void initState() {
    super.initState();
    _doorAnimationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    );
    _doorAngleAnimation = Tween<double>(begin: 0.0, end: math.pi * 0.45).animate(
      CurvedAnimation(parent: _doorAnimationController, curve: Curves.easeOutBack),
    );

    _loadStoredData();
    _checkDailyStatus();
    _initGyroscope();
  }

  void _loadStoredData() {
    setState(() {
      _myVouchers = HiveService.getClaimedVouchers();
    });
  }

  Future<void> _checkDailyStatus() async {
    setState(() => _isLoadingStatus = true);
    try {
      final res = await ApiService.get(ApiConstants.gameStatus) as Map<String, dynamic>?;
      if (res != null) {
        setState(() {
          _canPlayToday = res['canPlayToday'] == true;
        });
      }
    } catch (_) {
      // Offline fallback: allow play if network unavailable
      _canPlayToday = true;
    } finally {
      if (mounted) setState(() => _isLoadingStatus = false);
    }
  }

  void _initGyroscope() {
    try {
      _gyroscopeSubscription = gyroscopeEventStream().listen((event) {
        if (!_isPlaying || _isUnlocked) return;
        // Use device Z rotation (or Y tilt) to steer the dial knob
        final double delta = (event.z * 2.2) + (event.y * 1.2);
        if (delta.abs() > 0.08) {
          _rotateDialBy(delta * 2.5);
        }
      });
    } catch (_) {
      // Gyroscope unavailable on emulator / desktop fallback
    }
  }

  void _rotateDialBy(double deltaDegrees) {
    if (_isUnlocked) return;

    setState(() {
      _currentDialAngle = (_currentDialAngle + deltaDegrees) % 360.0;
      if (_currentDialAngle < 0) _currentDialAngle += 360.0;
    });

    // Precision Micro-Haptic Tick on each ~10 degree turn
    final int tick = (_currentDialAngle / 10.0).floor();
    if (tick != _lastHapticTick) {
      _lastHapticTick = tick;
      HapticFeedback.selectionClick();
    }

    _evaluateCombination();
  }

  int get _currentDialNumber {
    // 360 degrees mapped to 0..99 dial numbers
    return ((_currentDialAngle / 360.0) * 100).round() % 100;
  }

  void _evaluateCombination() {
    if (_currentPinIndex >= _targetPins.length) return;

    final target = _targetPins[_currentPinIndex];
    final current = _currentDialNumber;

    // Tolerance ±3 on 0..99 dial
    final diff = (current - target).abs();
    if (diff <= 3 || diff >= 97) {
      // Lock current pin!
      HapticFeedback.mediumImpact();
      setState(() {
        _unlockedPins[_currentPinIndex] = true;
        _currentPinIndex++;
      });

      if (_currentPinIndex >= _targetPins.length) {
        _triggerVaultUnlock();
      }
    }
  }

  Future<void> _triggerVaultUnlock() async {
    HapticFeedback.heavyImpact();
    setState(() {
      _isUnlocked = true;
    });

    // Roll random rarity tier (FR-32):
    // 60% Common, 30% Rare, 10% Grail
    final roll = _random.nextDouble();
    VaultRarityTier tier;
    if (roll < 0.60) {
      tier = VaultRarityTier.common;
    } else if (roll < 0.90) {
      tier = VaultRarityTier.rare;
    } else {
      tier = VaultRarityTier.grail;
    }

    setState(() {
      _droppedTier = tier;
    });

    // Play door swinging open animation
    await Future.delayed(const Duration(milliseconds: 300));
    if (mounted) {
      await _doorAnimationController.forward();
      HapticFeedback.mediumImpact();
    }
  }

  Future<void> _startVaultGame() async {
    try {
      final res = await ApiService.post(ApiConstants.gameStart) as Map<String, dynamic>?;
      if (res != null && res['gameSessionId'] != null) {
        _gameSessionId = res['gameSessionId'];
        _gameStartTime = DateTime.now();

        // Generate 3 randomized targets
        _targetPins[0] = _random.nextInt(30) + 5; // 5..34
        _targetPins[1] = _random.nextInt(30) + 40; // 40..69
        _targetPins[2] = _random.nextInt(25) + 75; // 75..99

        setState(() {
          _isPlaying = true;
          _isUnlocked = false;
          _unlockedPins[0] = false;
          _unlockedPins[1] = false;
          _unlockedPins[2] = false;
          _currentPinIndex = 0;
          _droppedTier = null;
          _claimedReward = null;
        });

        _doorAnimationController.reset();
        HapticFeedback.lightImpact();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppColors.tertiary,
            content: Text(e.toString().replaceAll('Exception: ', '')),
          ),
        );
      }
    }
  }

  void _bypassNextPinForEmulator() {
    if (!_isPlaying || _isUnlocked) return;
    HapticFeedback.mediumImpact();
    setState(() {
      _unlockedPins[_currentPinIndex] = true;
      _currentPinIndex++;
    });

    if (_currentPinIndex >= _targetPins.length) {
      _triggerVaultUnlock();
    }
  }

  Future<void> _claimReward() async {
    if (_gameSessionId == null || _droppedTier == null) return;

    final durationSeconds = _gameStartTime != null
        ? DateTime.now().difference(_gameStartTime!).inSeconds
        : 10;

    if (durationSeconds < 3) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Durasi membuka brankas terlalu singkat.')),
      );
      return;
    }

    setState(() => _isClaiming = true);

    try {
      final String tierString = _droppedTier == VaultRarityTier.grail
          ? 'GRAIL'
          : _droppedTier == VaultRarityTier.rare
              ? 'RARE'
              : 'COMMON';

      final res = await ApiService.post(
        ApiConstants.gameClaim,
        body: {
          'gameSessionId': _gameSessionId,
          'rarityTier': tierString,
        },
      ) as Map<String, dynamic>?;

      if (res != null && res['reward'] != null) {
        final reward = Map<String, dynamic>.from(res['reward'] as Map);
        await HiveService.saveClaimedVoucher(reward);

        if (tierString == 'GRAIL') {
          await HiveService.setGrailHunterBadge(true);
        }

        // Celebratory instant local notification (FR-33 & FR-36)
        final String perk = reward['perks'] ?? 'Voucher Diskon Terverifikasi';
        await NotificationService.showInstantNotification(
          title: '🏆 Vintage Mystery Vault Terbuka!',
          body: 'Selamat! Anda memperoleh drop [$tierString]: $perk dengan kode ${reward['voucherCode']}.',
        );

        setState(() {
          _claimedReward = reward;
          _canPlayToday = false;
        });
        _loadStoredData();

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              backgroundColor: AppColors.statusSuccess,
              content: Text('Hadiah [$tierString] berhasil diklaim & masuk ke dompet Anda!'),
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppColors.tertiary,
            content: Text('Gagal klaim: $e'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isClaiming = false);
    }
  }

  @override
  void dispose() {
    _gyroscopeSubscription?.cancel();
    _doorAnimationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header Status & Quota Banner (FR-34)
          _buildDailyQuotaBanner(),
          const SizedBox(height: 16),

          // Mystery Vault 3D Chassis & Dial Stage (FR-32)
          _buildVaultStage(),
          const SizedBox(height: 16),

          // Dropped Reward & Claim Section (FR-33)
          if (_isUnlocked && _droppedTier != null)
            _buildRewardUnboxedCard(),

          const SizedBox(height: 24),

          // Active Vouchers Section
          _buildActiveVouchersSection(),
        ],
      ),
    );
  }

  Widget _buildDailyQuotaBanner() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.neutral,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: _canPlayToday ? AppColors.statusSuccess.withValues(alpha: 0.12) : AppColors.surface,
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.vpn_key_rounded,
              color: _canPlayToday ? AppColors.statusSuccess : AppColors.secondary,
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'VINTAGE MYSTERY VAULT',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 1.2, fontFamily: 'serif'),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: _isLoadingStatus
                            ? AppColors.secondary
                            : (_canPlayToday ? AppColors.statusSuccess : AppColors.secondary),
                        borderRadius: BorderRadius.circular(AppRadius.sm),
                      ),
                      child: Text(
                        _isLoadingStatus
                            ? 'MEMERIKSA...'
                            : (_canPlayToday ? '1 TIKET TERSEDIA' : 'TIKET HABIS'),
                        style: const TextStyle(fontSize: 8.5, fontWeight: FontWeight.w700, color: AppColors.neutral),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  _canPlayToday
                    ? 'Putar kenop brankas dengan memiringkan HP (Giroskop) atau geser dial untuk membuka drop langka.'
                    : 'Batas 1 tiket harian WIB telah digunakan. Reset otomatis setiap pukul 00:00 WIB.',
                  style: const TextStyle(fontSize: 11, color: AppColors.secondary, height: 1.3),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildVaultStage() {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: const Color(0xFF1A1A1E), // Vintage dark steel safe
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: const Color(0xFF38383F), width: 2.5),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.4),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        children: [
          // Safe Top Rivets & Model Plate
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Row(
                  children: [
                    Icon(Icons.circle, size: 8, color: Color(0xFF8E8E93)),
                    SizedBox(width: 6),
                    Text(
                      'HEARTS ARCHIVE SAFE NO. 1984',
                      style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w700, letterSpacing: 1.5, color: Color(0xFFC7C7CC), fontFamily: 'monospace'),
                    ),
                  ],
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: const Color(0xFF2C2C30),
                    borderRadius: BorderRadius.circular(4),
                    border: Border.all(color: const Color(0xFF48484A)),
                  ),
                  child: const Text('HEAVY COMBINATION', style: TextStyle(fontSize: 8, color: Color(0xFFD4AF37), fontWeight: FontWeight.w700)),
                ),
              ],
            ),
          ),

          // 3 Combination Tumbler Pin Status
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: List.generate(3, (index) {
                final bool isUnlocked = _unlockedPins[index];
                final bool isCurrent = _isPlaying && _currentPinIndex == index;
                final int targetNum = _targetPins[index];

                return Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(
                    color: isUnlocked
                        ? AppColors.statusSuccess.withValues(alpha: 0.2)
                        : (isCurrent ? const Color(0xFFD4AF37).withValues(alpha: 0.2) : const Color(0xFF242428)),
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                    border: Border.all(
                      color: isUnlocked
                          ? AppColors.statusSuccess
                          : (isCurrent ? const Color(0xFFD4AF37) : const Color(0xFF3A3A3C)),
                      width: isCurrent ? 1.5 : 1.0,
                    ),
                  ),
                  child: Column(
                    children: [
                      Icon(
                        isUnlocked ? Icons.lock_open_rounded : Icons.lock_outline_rounded,
                        size: 16,
                        color: isUnlocked
                            ? AppColors.statusSuccess
                            : (isCurrent ? const Color(0xFFD4AF37) : const Color(0xFF8E8E93)),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'PIN #${index + 1}',
                        style: const TextStyle(fontSize: 8.5, color: Color(0xFF8E8E93), fontWeight: FontWeight.w600),
                      ),
                      Text(
                        isUnlocked ? 'PASS' : (_isPlaying ? '$targetNum' : '--'),
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          fontFamily: 'monospace',
                          color: isUnlocked
                              ? AppColors.statusSuccess
                              : (isCurrent ? const Color(0xFFD4AF37) : Colors.white70),
                        ),
                      ),
                    ],
                  ),
                );
              }),
            ),
          ),

          const SizedBox(height: 10),

          // Safe Door Animated Stack (with Dial & 3D Door Swing)
          AnimatedBuilder(
            animation: _doorAngleAnimation,
            builder: (context, child) {
              return Stack(
                alignment: Alignment.center,
                children: [
                  // Vault Interior (Revealed when door swings open)
                  Container(
                    height: 250,
                    width: 250,
                    margin: const EdgeInsets.symmetric(vertical: 10),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        colors: [
                          _droppedTier == VaultRarityTier.grail
                              ? const Color(0xFFFFDF73)
                              : (_droppedTier == VaultRarityTier.rare
                                  ? const Color(0xFF5AC8FA)
                                  : const Color(0xFFE5A93C)),
                          const Color(0xFF1E1705),
                          Colors.black,
                        ],
                      ),
                    ),
                    child: Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            _droppedTier == VaultRarityTier.grail
                                ? Icons.military_tech_rounded
                                : Icons.card_giftcard_rounded,
                            size: 56,
                            color: const Color(0xFFFFDF73),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            _droppedTier == VaultRarityTier.grail
                                ? 'GRAIL UNBOXED!'
                                : (_droppedTier == VaultRarityTier.rare ? 'RARE ARCHIVE!' : 'COMMON DROP!'),
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                              letterSpacing: 1.5,
                              fontFamily: 'serif',
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  // The Safe Door swinging on hinge
                  Transform(
                    alignment: Alignment.centerLeft,
                    transform: Matrix4.identity()
                      ..setEntry(3, 2, 0.0018)
                      ..rotateY(-_doorAngleAnimation.value),
                    child: Opacity(
                      opacity: (1.0 - (_doorAngleAnimation.value * 0.9)).clamp(0.0, 1.0),
                      child: _buildDialWidget(),
                    ),
                  ),
                ],
              );
            },
          ),

          const SizedBox(height: 12),

          // Active Controls & Hints
          if (!_isPlaying && !_isUnlocked) ...[
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  minimumSize: const Size(double.infinity, 46),
                  backgroundColor: _canPlayToday ? AppColors.primary : const Color(0xFF2C2C30),
                  foregroundColor: AppColors.neutral,
                ),
                onPressed: _canPlayToday ? _startVaultGame : null,
                icon: const Icon(Icons.lock_open_rounded, size: 20),
                label: Text(
                  _canPlayToday ? 'BUKA BRANKAS VAULT (1 TIKET)' : 'TIKET HARI INI SUDAH DIGUNAKAN',
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 1),
                ),
              ),
            ),
          ] else if (_isPlaying && !_isUnlocked) ...[
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: Color(0xFF48484A)),
                        foregroundColor: Colors.white70,
                      ),
                      onPressed: _bypassNextPinForEmulator,
                      icon: const Icon(Icons.bolt_rounded, size: 16, color: Color(0xFFD4AF37)),
                      label: const Text('Bypass Pin (Emulator)', style: TextStyle(fontSize: 11)),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 12),
        ],
      ),
    );
  }

  Widget _buildDialWidget() {
    return GestureDetector(
      onPanStart: (details) {
        if (!_isPlaying || _isUnlocked) return;
        final RenderBox? box = context.findRenderObject() as RenderBox?;
        if (box == null) return;
        final local = details.localPosition;
        _lastTouchAngle = math.atan2(local.dy - 125, local.dx - 125);
      },
      onPanUpdate: (details) {
        if (!_isPlaying || _isUnlocked) return;
        final local = details.localPosition;
        final currentAngle = math.atan2(local.dy - 125, local.dx - 125);
        final delta = currentAngle - _lastTouchAngle;
        _lastTouchAngle = currentAngle;
        _rotateDialBy(delta * (180.0 / math.pi) * 0.85);
      },
      child: Container(
        height: 250,
        width: 250,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: const RadialGradient(
            colors: [
              Color(0xFF4A4A52),
              Color(0xFF28282E),
              Color(0xFF141416),
            ],
          ),
          border: Border.all(color: const Color(0xFFD4AF37), width: 3.5),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.6),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            // Dial Notches & Numbers
            Transform.rotate(
              angle: _currentDialAngle * (math.pi / 180.0),
              child: CustomPaint(
                size: const Size(250, 250),
                painter: _SafeDialPainter(),
              ),
            ),

            // Top Pointer (Fixed at 12 o'clock)
            Positioned(
              top: 8,
              child: Container(
                width: 0,
                height: 0,
                decoration: const BoxDecoration(
                  border: Border(
                    left: BorderSide(width: 7, color: Colors.transparent),
                    right: BorderSide(width: 7, color: Colors.transparent),
                    top: BorderSide(width: 14, color: Color(0xFFDB2124)), // Accent Red Pointer
                  ),
                ),
              ),
            ),

            // Central Heavy Safe Knob
            Container(
              width: 86,
              height: 86,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Color(0xFF5A5A62),
                    Color(0xFF2C2C32),
                    Color(0xFF18181A),
                  ],
                ),
                border: Border.all(color: const Color(0xFF8E8E93), width: 2),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.5),
                    blurRadius: 6,
                  ),
                ],
              ),
              child: Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      '$_currentDialNumber',
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                        color: Color(0xFFFFDF73),
                        fontFamily: 'monospace',
                      ),
                    ),
                    const Text(
                      'DIAL',
                      style: TextStyle(fontSize: 8, color: Colors.white54, letterSpacing: 1),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRewardUnboxedCard() {
    final bool isGrail = _droppedTier == VaultRarityTier.grail;
    final bool isRare = _droppedTier == VaultRarityTier.rare;

    final String title = isGrail
        ? 'GRAIL ULTRA-RARE DROP'
        : (isRare ? 'RARE VINTAGE DROP' : 'COMMON VOUCHER DROP');
    final String perk = isGrail
        ? 'Diskon 25% + Badge Profil Eksklusif "Grail Hunter"'
        : (isRare ? 'Voucher Rp 25.000 + Kupon Bebas Ongkir' : 'Voucher Diskon Rp 10.000');
    final Color tierColor = isGrail
        ? const Color(0xFFD4AF37)
        : (isRare ? const Color(0xFF5AC8FA) : const Color(0xFFCD7F32));

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.neutral,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: tierColor, width: 2),
        boxShadow: [
          BoxShadow(
            color: tierColor.withValues(alpha: 0.2),
            blurRadius: 12,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: tierColor.withValues(alpha: 0.15),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  isGrail ? Icons.military_tech_rounded : Icons.card_giftcard_rounded,
                  color: tierColor,
                  size: 26,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: tierColor,
                        letterSpacing: 1.2,
                        fontFamily: 'serif',
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      perk,
                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (_claimedReward != null)
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(AppRadius.sm),
                border: Border.all(color: AppColors.border),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('KODE VOUCHER ANDA:', style: TextStyle(fontSize: 9, color: AppColors.secondary, fontWeight: FontWeight.w700)),
                      const SizedBox(height: 2),
                      Text(
                        _claimedReward!['voucherCode'] ?? '',
                        style: const TextStyle(fontFamily: 'monospace', fontWeight: FontWeight.w800, fontSize: 13),
                      ),
                    ],
                  ),
                  Text(
                    CurrencyConverter.format((_claimedReward!['discountAmount'] as num).toDouble()),
                    style: TextStyle(color: tierColor, fontWeight: FontWeight.w800, fontSize: 14),
                  ),
                ],
              ),
            )
          else
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                minimumSize: const Size(double.infinity, 44),
                backgroundColor: tierColor,
                foregroundColor: isGrail ? Colors.black87 : Colors.white,
              ),
              onPressed: _isClaiming ? null : _claimReward,
              icon: _isClaiming
                  ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : const Icon(Icons.check_circle_outline_rounded, size: 20),
              label: Text(
                _isClaiming ? 'MENGKLAIM REWARD...' : 'KLAIM REWARD KE DOMPET HEARTS',
                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildActiveVouchersSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'VOUCHER VAULT AKTIF SAYA',
          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 1.5, color: AppColors.secondary),
        ),
        const SizedBox(height: 10),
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
              child: Text(
                'Belum ada voucher aktif. Buka Mystery Vault untuk mendapatkan voucher diskon & badge!',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: AppColors.secondary),
              ),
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
              final double disc = (v['discountAmount'] as num?)?.toDouble() ?? 10000.0;
              final bool isUsed = v['isClaimed'] == true;
              final String? tier = v['rarityTier'];
              final String? badge = v['badge'];

              return Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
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
                        Icon(
                          badge != null ? Icons.military_tech_rounded : Icons.confirmation_number_outlined,
                          size: 20,
                          color: isUsed ? AppColors.secondary : (badge != null ? const Color(0xFFD4AF37) : AppColors.statusSuccess),
                        ),
                        const SizedBox(width: 10),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              code,
                              style: TextStyle(
                                fontFamily: 'monospace',
                                fontWeight: FontWeight.w700,
                                fontSize: 13,
                                color: isUsed ? AppColors.secondary : AppColors.primary,
                              ),
                            ),
                            if (tier != null)
                              Text(
                                '$tier DROP ${badge != null ? "• BADGE GRAIL HUNTER" : ""}',
                                style: TextStyle(
                                  fontSize: 9,
                                  fontWeight: FontWeight.w700,
                                  color: badge != null ? const Color(0xFFD4AF37) : AppColors.secondary,
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                    Text(
                      isUsed ? 'Sudah Dipakai' : '- ${CurrencyConverter.format(disc)}',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: isUsed ? AppColors.secondary : AppColors.statusSuccess,
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
      ],
    );
  }
}

class _SafeDialPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2;

    final tickPaint = Paint()
      ..color = const Color(0xFFC7C7CC)
      ..strokeWidth = 1.5;

    final majorTickPaint = Paint()
      ..color = const Color(0xFFFFDF73)
      ..strokeWidth = 2.5;

    final textPainter = TextPainter(
      textAlign: TextAlign.center,
      textDirection: TextDirection.ltr,
    );

    // 100 ticks around dial
    for (int i = 0; i < 100; i++) {
      final angle = (i * 3.6) * (math.pi / 180.0);
      final isMajor = i % 10 == 0;
      final tickLength = isMajor ? 12.0 : 6.0;

      final startX = center.dx + (radius - 8) * math.cos(angle);
      final startY = center.dy + (radius - 8) * math.sin(angle);
      final endX = center.dx + (radius - 8 - tickLength) * math.cos(angle);
      final endY = center.dy + (radius - 8 - tickLength) * math.sin(angle);

      canvas.drawLine(
        Offset(startX, startY),
        Offset(endX, endY),
        isMajor ? majorTickPaint : tickPaint,
      );

      // Major numbers (0, 10, 20... 90)
      if (isMajor) {
        final textRadius = radius - 28;
        final tx = center.dx + textRadius * math.cos(angle);
        final ty = center.dy + textRadius * math.sin(angle);

        textPainter.text = TextSpan(
          text: '$i',
          style: const TextStyle(
            fontSize: 8.5,
            fontWeight: FontWeight.w700,
            color: Color(0xFFE5E5EA),
            fontFamily: 'monospace',
          ),
        );
        textPainter.layout();
        textPainter.paint(
          canvas,
          Offset(tx - textPainter.width / 2, ty - textPainter.height / 2),
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
