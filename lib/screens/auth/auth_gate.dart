import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_theme.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/app_ui.dart';
import 'biometric_lock_screen.dart';
import 'login_screen.dart';
import '../main_nav_screen.dart';

/// Resolves the destination screen from the live authentication state.
///
/// This has to stay reactive: after a successful sign-in the
/// [AuthProvider] flips `isAuthenticated` and the gate swaps the login
/// screen for the main shell without anyone having to navigate manually.
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<AuthProvider>(
      builder: (context, auth, _) {
        if (auth.isInitializing && auth.currentUser == null) {
          return const Scaffold(
            backgroundColor: AppColors.surface,
            body: Center(child: BrandedLoader()),
          );
        }

        if (!auth.isAuthenticated) {
          return const LoginScreen();
        }

        if (auth.isBiometricLocked) {
          return const BiometricLockScreen();
        }

        return const MainNavScreen();
      },
    );
  }
}
