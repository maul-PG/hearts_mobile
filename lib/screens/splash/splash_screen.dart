import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../auth/auth_gate.dart';

/// Brand splash.
///
/// The mark, the wordmark and the tagline arrive in sequence, each one a
/// beat after the last. Everything fades and scales in from a slightly
/// reduced size so nothing pops into existence abruptly.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _markScale;
  late Animation<double> _markFade;
  late Animation<double> _wordFade;
  late Animation<double> _tagFade;

  @override
  void initState() {
    super.initState();

    _controller = AnimationController(
      duration: const Duration(milliseconds: 1500),
      vsync: this,
    );

    const curve = Cubic(0.23, 1, 0.32, 1);

    _markScale = Tween<double>(begin: 0.94, end: 1.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.0, 0.75, curve: curve),
      ),
    );

    _markFade = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.0, 0.55, curve: Curves.easeOut),
      ),
    );

    _wordFade = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.3, 0.8, curve: Curves.easeOut),
      ),
    );

    _tagFade = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.5, 1.0, curve: Curves.easeOut),
      ),
    );

    _controller.forward();

    Future.delayed(const Duration(milliseconds: 2000), _navigateNext);
  }

  void _navigateNext() {
    if (!mounted) return;

    Navigator.of(context).pushReplacement(
      PageRouteBuilder(
        pageBuilder: (_, animation, child) => const AuthGate(),
        transitionsBuilder: (_, animation, _, child) {
          return FadeTransition(
            opacity: CurvedAnimation(
              parent: animation,
              curve: const Cubic(0.23, 1, 0.32, 1),
            ),
            child: child,
          );
        },
        transitionDuration: const Duration(milliseconds: 400),
      ),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.brandBurgundy,
      body: SafeArea(
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AnimatedBuilder(
                animation: _controller,
                builder: (context, child) {
                  return Opacity(
                    opacity: _markFade.value,
                    child: Transform.scale(
                      scale: _markScale.value,
                      child: child,
                    ),
                  );
                },
                child: Image.asset(
                  'assets/images/tranparanH.png',
                  width: 160,
                  fit: BoxFit.contain,
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              AnimatedBuilder(
                animation: _controller,
                builder: (context, child) =>
                    Opacity(opacity: _wordFade.value, child: child),
                child: const Text(
                  'Hearts Collective',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 24,
                    fontWeight: FontWeight.w600,
                    fontFamily: 'PlayfairDisplay',
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              AnimatedBuilder(
                animation: _controller,
                builder: (context, child) =>
                    Opacity(opacity: _tagFade.value, child: child),
                child: const Text(
                  'PRELOVED, RELOVED',
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
