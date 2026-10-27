import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../auth/auth_gate.dart';

/// Editorial brand launch screen for Hearts Collective.
///
/// Design rationale (R-31):
/// - Palette: Uses the unified full-screen burgundy gradient canvas
///   (`assets/logo/logo_bg_burgundy.png`) matching the native Android launch
///   drawable, and renders only transparent Cupid layers on top (without the H
///   monogram PNG) so there is zero rectangular gradient seam.
/// - Composition: One central focal point (the Cupid emblem choreography) with
///   generous structural whitespace and a synchronized shimmer progress bar.
/// - Typography: PlayfairDisplay serif for the brand wordmark and Inter sentence
///   case for the subtitle and stage status to match DESIGN.md rules.
/// - Motion (Dial MOTION 3, 3.4s 3-act choreography, no endless loops):
///   1. Act 1 (0.06..0.58): Empty gradient canvas (`logo_bg_burgundy.png`)
///      settles while the spotlight aura blooms and the atmospheric Cupid
///      silhouette (`logo_cupid_mark.png`) sweeps across the background.
///   2. Act 2 (0.28..0.66): Foreground Cupid (`logo_cupid_lockup.png`) swoops in
///      along a curved flight path from upper-left with banking rotation and
///      overshoot before landing in center stage.
///   3. Act 3 (0.65..0.96): Bow-draw tension pull-back followed by an elastic
///      release recoil, dual expanding shockwave rings from the arrow tip, and
///      staggered reveal of the wordmark and shimmer progress bar.
class SplashScreen extends StatefulWidget {
  const SplashScreen({
    super.key,
    this.autoNavigate = true,
  });

  /// Whether the splash screen automatically transitions to [AuthGate]
  /// after the entrance choreography completes. Can be disabled in widget tests.
  final bool autoNavigate;

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  static const String _kCupidLockupAsset = 'assets/logo/logo_cupid_lockup.png';
  static const String _kCupidHeroAsset = 'assets/logo/logo_cupid_mark.png';
  static const String _kBgCanvasAsset = 'assets/logo/logo_bg_burgundy.png';

  late final AnimationController _controller;

  // Background & spotlight aura
  late final Animation<double> _bgScale;
  late final Animation<double> _auraScale;
  late final Animation<double> _auraOpacity;

  // Act 1: Atmospheric Cupid sweep
  late final Animation<double> _watermarkOpacity;
  late final Animation<double> _watermarkSlideX;
  late final Animation<double> _watermarkSlideY;
  late final Animation<double> _watermarkScale;

  // Act 2: Foreground Cupid curved swoop & banking rotation
  late final Animation<double> _cupidOpacity;
  late final Animation<double> _cupidScale;
  late final Animation<double> _cupidFlightProgress;
  late final Animation<double> _cupidTilt;

  // Act 3: Bow-draw tension, elastic recoil & shockwave rings
  late final Animation<double> _lockupRecoilScale;
  late final Animation<double> _lockupPullX;
  late final Animation<double> _shockwaveProgress;

  // Typography & synchronized shimmer progress bar
  late final Animation<double> _titleOpacity;
  late final Animation<double> _titleSlideY;
  late final Animation<double> _titleScale;
  late final Animation<double> _subtitleOpacity;
  late final Animation<double> _subtitleSlideY;
  late final Animation<double> _progressValue;
  late final Animation<double> _progressShimmer;

  Timer? _navigationTimer;
  bool _precached = false;

  @override
  void initState() {
    super.initState();

    _controller = AnimationController(
      duration: const Duration(milliseconds: 3400),
      vsync: this,
    );

    const editorialOut = Cubic(0.22, 1.0, 0.36, 1.0);
    const dramaticOut = Cubic(0.16, 1.0, 0.30, 1.0);

    // Background settle & radial spotlight bloom
    _bgScale = Tween<double>(begin: 1.10, end: 1.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.0, 0.75, curve: editorialOut),
      ),
    );
    _auraScale = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween<double>(begin: 0.45, end: 1.15)
            .chain(CurveTween(curve: editorialOut)),
        weight: 60,
      ),
      TweenSequenceItem(
        tween: Tween<double>(begin: 1.15, end: 0.95)
            .chain(CurveTween(curve: Curves.easeInOut)),
        weight: 40,
      ),
    ]).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.06, 0.88),
      ),
    );
    _auraOpacity = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween<double>(begin: 0.0, end: 0.24)
            .chain(CurveTween(curve: Curves.easeOut)),
        weight: 45,
      ),
      TweenSequenceItem(
        tween: Tween<double>(begin: 0.24, end: 0.12)
            .chain(CurveTween(curve: Curves.easeInOut)),
        weight: 55,
      ),
    ]).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.06, 0.90),
      ),
    );

    // Act 1: Large atmospheric Cupid silhouette sweep (logo_cupid_mark.png)
    _watermarkOpacity = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween<double>(begin: 0.0, end: 0.16)
            .chain(CurveTween(curve: Curves.easeOut)),
        weight: 40,
      ),
      TweenSequenceItem(
        tween: Tween<double>(begin: 0.16, end: 0.0)
            .chain(CurveTween(curve: Curves.easeIn)),
        weight: 60,
      ),
    ]).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.06, 0.58),
      ),
    );
    _watermarkSlideX = Tween<double>(begin: -110.0, end: 75.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.06, 0.58, curve: editorialOut),
      ),
    );
    _watermarkSlideY = Tween<double>(begin: 24.0, end: -28.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.06, 0.58, curve: editorialOut),
      ),
    );
    _watermarkScale = Tween<double>(begin: 1.12, end: 1.38).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.06, 0.58, curve: Curves.easeOut),
      ),
    );

    // Act 2: Foreground Cupid curved swoop & landing (logo_cupid_lockup.png)
    _cupidOpacity = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.28, 0.44, curve: Curves.easeOut),
      ),
    );
    _cupidFlightProgress = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.28, 0.66, curve: dramaticOut),
      ),
    );
    _cupidScale = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween<double>(begin: 0.52, end: 1.07)
            .chain(CurveTween(curve: dramaticOut)),
        weight: 76,
      ),
      TweenSequenceItem(
        tween: Tween<double>(begin: 1.07, end: 1.0)
            .chain(CurveTween(curve: Curves.easeOutCubic)),
        weight: 24,
      ),
    ]).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.28, 0.66),
      ),
    );
    _cupidTilt = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween<double>(begin: -0.44, end: 0.08)
            .chain(CurveTween(curve: dramaticOut)),
        weight: 74,
      ),
      TweenSequenceItem(
        tween: Tween<double>(begin: 0.08, end: 0.0)
            .chain(CurveTween(curve: Curves.easeOut)),
        weight: 26,
      ),
    ]).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.28, 0.66),
      ),
    );

    // Act 3: Bow-draw tension pull-back & elastic release + shockwave ripple
    _lockupRecoilScale = TweenSequence<double>([
      // Draw bow (compress)
      TweenSequenceItem(
        tween: Tween<double>(begin: 1.0, end: 0.92)
            .chain(CurveTween(curve: Curves.easeInOutCubic)),
        weight: 32,
      ),
      // Release arrow (elastic burst)
      TweenSequenceItem(
        tween: Tween<double>(begin: 0.92, end: 1.10)
            .chain(CurveTween(curve: Curves.easeOutBack)),
        weight: 38,
      ),
      // Settle
      TweenSequenceItem(
        tween: Tween<double>(begin: 1.10, end: 1.0)
            .chain(CurveTween(curve: editorialOut)),
        weight: 30,
      ),
    ]).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.65, 0.90),
      ),
    );
    _lockupPullX = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween<double>(begin: 0.0, end: -7.0)
            .chain(CurveTween(curve: Curves.easeInOut)),
        weight: 35,
      ),
      TweenSequenceItem(
        tween: Tween<double>(begin: -7.0, end: 4.0)
            .chain(CurveTween(curve: Curves.easeOut)),
        weight: 35,
      ),
      TweenSequenceItem(
        tween: Tween<double>(begin: 4.0, end: 0.0)
            .chain(CurveTween(curve: Curves.easeOutCubic)),
        weight: 30,
      ),
    ]).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.65, 0.90),
      ),
    );
    _shockwaveProgress = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.72, 0.96, curve: editorialOut),
      ),
    );

    // Staggered Editorial Wordmark & Subtitle
    _titleOpacity = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.52, 0.78, curve: Curves.easeOut),
      ),
    );
    _titleSlideY = Tween<double>(begin: 22.0, end: 0.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.52, 0.78, curve: dramaticOut),
      ),
    );
    _titleScale = Tween<double>(begin: 0.92, end: 1.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.52, 0.78, curve: dramaticOut),
      ),
    );
    _subtitleOpacity = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.64, 0.88, curve: Curves.easeOut),
      ),
    );
    _subtitleSlideY = Tween<double>(begin: 14.0, end: 0.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.64, 0.88, curve: editorialOut),
      ),
    );

    // Synchronized 3-act progress bar & shimmer
    _progressValue = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween<double>(begin: 0.06, end: 0.38)
            .chain(CurveTween(curve: editorialOut)),
        weight: 38,
      ),
      TweenSequenceItem(
        tween: Tween<double>(begin: 0.38, end: 0.76)
            .chain(CurveTween(curve: editorialOut)),
        weight: 34,
      ),
      TweenSequenceItem(
        tween: Tween<double>(begin: 0.76, end: 1.0)
            .chain(CurveTween(curve: editorialOut)),
        weight: 28,
      ),
    ]).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.05, 0.95),
      ),
    );
    _progressShimmer = Tween<double>(begin: -1.0, end: 2.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.10, 0.96, curve: Curves.linear),
      ),
    );

    _controller.forward();

    if (widget.autoNavigate) {
      _navigationTimer = Timer(
        const Duration(milliseconds: 3450),
        _navigateNext,
      );
    }
  }

  /// Computes a curved flight path with an arc dip and slight overshoot for Cupid.
  Offset _computeCupidArcOffset(double t) {
    if (t >= 1.0) return Offset.zero;
    // Quadratic Bezier from (-185, -110) through control (-45, 36) to (0, 0)
    // plus a subtle overshoot wave near landing.
    final u = 1.0 - t;
    const start = Offset(-185.0, -110.0);
    const control = Offset(-45.0, 36.0);
    final baseDx = (u * u * start.dx) + (2 * u * t * control.dx);
    final baseDy = (u * u * start.dy) + (2 * u * t * control.dy);

    final overshoot = math.sin(t * math.pi) * (1.0 - t) * 18.0;
    return Offset(baseDx + overshoot, baseDy - (overshoot * 0.4));
  }

  String _stageStatusLabel(double v) {
    if (v < 0.38) return 'Menyiapkan kanvas...';
    if (v < 0.78) return 'Memuat koleksi terkurasi...';
    return 'Siap dijelajahi';
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.value = 1.0;
    }
    if (!_precached) {
      _precached = true;
      final dpr = MediaQuery.devicePixelRatioOf(context).clamp(1.0, 3.0);
      final layerCacheSize = (260 * dpr).round();
      final bgCacheWidth = (360 * dpr).round();

      precacheImage(
        ResizeImage(const AssetImage(_kBgCanvasAsset), width: bgCacheWidth),
        context,
      );
      precacheImage(
        ResizeImage(
          const AssetImage(_kCupidLockupAsset),
          width: layerCacheSize,
        ),
        context,
      );
      precacheImage(
        ResizeImage(
          const AssetImage(_kCupidHeroAsset),
          width: layerCacheSize,
        ),
        context,
      );
    }
  }

  void _navigateNext() {
    if (!mounted) return;

    Navigator.of(context).pushReplacement(
      PageRouteBuilder<void>(
        pageBuilder: (_, animation, _) => const AuthGate(),
        transitionsBuilder: (_, animation, _, child) {
          final curved = CurvedAnimation(
            parent: animation,
            curve: const Cubic(0.22, 1.0, 0.36, 1.0),
          );
          return FadeTransition(
            opacity: curved,
            child: ScaleTransition(
              scale: Tween<double>(begin: 0.96, end: 1.0).animate(curved),
              child: child,
            ),
          );
        },
        transitionDuration: const Duration(milliseconds: 520),
      ),
    );
  }

  @override
  void dispose() {
    _navigationTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final dpr = media.devicePixelRatio.clamp(1.0, 3.0);
    final screenWidth = media.size.width;
    final emblemSize = math.min(screenWidth * 0.66, 256.0);
    final layerCachePx = (emblemSize * dpr).round();
    final bgCachePx = (math.min(screenWidth, 440.0) * dpr).round();

    return Scaffold(
      backgroundColor: const Color(0xFF740016),
      body: Semantics(
        label: 'Hearts Collective, memuat koleksi terkurasi',
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) {
            final cupidOffset = _computeCupidArcOffset(
              _cupidFlightProgress.value,
            );

            return DecoratedBox(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Color(0xFF740016),
                    Color(0xFF77122D),
                    Color(0xFF7B2B55),
                  ],
                ),
              ),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  // Layer 1: Unified full-screen burgundy gradient canvas (logo_bg_burgundy.png)
                  Transform.scale(
                    scale: _bgScale.value,
                    child: Image.asset(
                      _kBgCanvasAsset,
                      fit: BoxFit.cover,
                      cacheWidth: bgCachePx,
                      filterQuality: FilterQuality.medium,
                    ),
                  ),

                  // Layer 2: Soft radial spotlight aura behind the emblem
                  if (_auraOpacity.value > 0.005)
                    Center(
                      child: IgnorePointer(
                        child: Transform.translate(
                          offset: const Offset(0, -28),
                          child: Transform.scale(
                            scale: _auraScale.value,
                            child: Container(
                              width: emblemSize * 1.45,
                              height: emblemSize * 1.45,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: RadialGradient(
                                  colors: [
                                    Colors.white.withValues(
                                      alpha: _auraOpacity.value,
                                    ),
                                    Colors.white.withValues(alpha: 0.0),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),

                  // Layer 3: Atmospheric Cupid silhouette sweep (logo_cupid_mark.png)
                  if (_watermarkOpacity.value > 0.005)
                    Center(
                      child: IgnorePointer(
                        child: Opacity(
                          opacity: _watermarkOpacity.value,
                          child: Transform.translate(
                            offset: Offset(
                              _watermarkSlideX.value,
                              _watermarkSlideY.value - 24,
                            ),
                            child: Transform.scale(
                              scale: _watermarkScale.value,
                              child: Image.asset(
                                _kCupidHeroAsset,
                                width: emblemSize * 1.25,
                                height: emblemSize * 1.25,
                                fit: BoxFit.contain,
                                color: Colors.white,
                                colorBlendMode: BlendMode.srcIn,
                                cacheWidth: layerCachePx,
                                filterQuality: FilterQuality.medium,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),

                  // Layer 4: 3-Act Transparent Cupid Lockup (without H PNG) + Typography + Shimmer Progress
                  SafeArea(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.lg,
                        vertical: AppSpacing.xl,
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Spacer(flex: 5),

                          // Transparent Cupid Lockup with Bow-Release Shockwave
                          Transform.translate(
                            offset: Offset(_lockupPullX.value, 0),
                            child: Transform.scale(
                              scale: _lockupRecoilScale.value,
                              child: SizedBox(
                                width: emblemSize,
                                height: emblemSize,
                                child: Stack(
                                  alignment: Alignment.center,
                                  clipBehavior: Clip.none,
                                  children: [
                                    // Act 3 Shockwave rings radiating from Cupid's bow tip
                                    if (_shockwaveProgress.value > 0.005 &&
                                        _shockwaveProgress.value < 0.995)
                                      Positioned.fill(
                                        child: IgnorePointer(
                                          child: CustomPaint(
                                            painter: _BowShockwavePainter(
                                              progress:
                                                  _shockwaveProgress.value,
                                            ),
                                          ),
                                        ),
                                      ),

                                    // Act 2: Cupid swooping in on an arc (logo_cupid_lockup.png)
                                    Opacity(
                                      opacity: _cupidOpacity.value,
                                      child: Transform.translate(
                                        offset: cupidOffset,
                                        child: Transform.rotate(
                                          angle: _cupidTilt.value,
                                          child: Transform.scale(
                                            scale: _cupidScale.value,
                                            child: Image.asset(
                                              _kCupidLockupAsset,
                                              width: emblemSize,
                                              height: emblemSize,
                                              fit: BoxFit.contain,
                                              cacheWidth: layerCachePx,
                                              filterQuality:
                                                  FilterQuality.medium,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),

                          const SizedBox(height: AppSpacing.lg),

                          // Staggered Editorial Wordmark & Subtitle
                          Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Opacity(
                                opacity: _titleOpacity.value,
                                child: Transform.translate(
                                  offset: Offset(0, _titleSlideY.value),
                                  child: Transform.scale(
                                    scale: _titleScale.value,
                                    child: const Text(
                                      'Hearts Collective',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 28,
                                        fontWeight: FontWeight.w500,
                                        fontFamily: 'PlayfairDisplay',
                                        height: 1.2,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 6),
                              Opacity(
                                opacity: _subtitleOpacity.value,
                                child: Transform.translate(
                                  offset: Offset(0, _subtitleSlideY.value),
                                  child: Text(
                                    'Preloved, reloved',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: Colors.white.withValues(
                                        alpha: 0.88,
                                      ),
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w400,
                                      fontFamily: 'Inter',
                                      height: 1.4,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),

                          const Spacer(flex: 4),

                          // Synchronized Shimmer Progress Bar & Stage Label (R-27)
                          Opacity(
                            opacity: _titleOpacity.value,
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                SizedBox(
                                  width: 136,
                                  child: Stack(
                                    alignment: Alignment.centerLeft,
                                    children: [
                                      ClipRRect(
                                        borderRadius: BorderRadius.circular(
                                          AppRadius.full,
                                        ),
                                        child: LinearProgressIndicator(
                                          key: const Key(
                                            'splash_loading_indicator',
                                          ),
                                          value: _progressValue.value,
                                          minHeight: 3.5,
                                          backgroundColor: Colors.white
                                              .withValues(alpha: 0.20),
                                          valueColor:
                                              const AlwaysStoppedAnimation<
                                                Color
                                              >(Colors.white),
                                        ),
                                      ),
                                      // Moving shimmer highlight across the progress bar
                                      Positioned.fill(
                                        child: IgnorePointer(
                                          child: ClipRRect(
                                            borderRadius: BorderRadius.circular(
                                              AppRadius.full,
                                            ),
                                            child: FractionallySizedBox(
                                              alignment: Alignment(
                                                _progressShimmer.value.clamp(
                                                  -1.0,
                                                  1.0,
                                                ),
                                                0.0,
                                              ),
                                              widthFactor: 0.35,
                                              child: Container(
                                                decoration: BoxDecoration(
                                                  gradient: LinearGradient(
                                                    colors: [
                                                      Colors.white.withValues(
                                                        alpha: 0.0,
                                                      ),
                                                      Colors.white.withValues(
                                                        alpha: 0.65,
                                                      ),
                                                      Colors.white.withValues(
                                                        alpha: 0.0,
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: AppSpacing.sm),
                                AnimatedSwitcher(
                                  duration: const Duration(milliseconds: 220),
                                  child: Text(
                                    _stageStatusLabel(_progressValue.value),
                                    key: ValueKey<String>(
                                      _stageStatusLabel(_progressValue.value),
                                    ),
                                    style: TextStyle(
                                      color: Colors.white.withValues(
                                        alpha: 0.82,
                                      ),
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w400,
                                      fontFamily: 'Inter',
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Paints dual expanding shockwave rings radiating from the Cupid's bow tip
/// during Act 3 when the arrow is drawn and released.
class _BowShockwavePainter extends CustomPainter {
  const _BowShockwavePainter({required this.progress});

  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    // Focal point near the right stem / Cupid's arrow tip
    final center = Offset(size.width * 0.64, size.height * 0.56);
    final maxRadius = size.width * 0.78;

    // Outer primary wave
    final outerOpacity = (1.0 - progress).clamp(0.0, 1.0) * 0.52;
    final outerPaint = Paint()
      ..color = Colors.white.withValues(alpha: outerOpacity)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2 * (1.0 - progress * 0.6);
    canvas.drawCircle(center, maxRadius * progress, outerPaint);

    // Inner trailing wave
    final innerProgress = ((progress - 0.18) / 0.82).clamp(0.0, 1.0);
    if (innerProgress > 0.0) {
      final innerOpacity = (1.0 - innerProgress).clamp(0.0, 1.0) * 0.36;
      final innerPaint = Paint()
        ..color = Colors.white.withValues(alpha: innerOpacity)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4 * (1.0 - innerProgress * 0.5);
      canvas.drawCircle(center, maxRadius * 0.72 * innerProgress, innerPaint);
    }
  }

  @override
  bool shouldRepaint(_BowShockwavePainter oldDelegate) =>
      oldDelegate.progress != progress;
}
