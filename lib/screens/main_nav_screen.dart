import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/theme/app_theme.dart';
import '../providers/notification_provider.dart';
import '../providers/auth_provider.dart';
import '../widgets/hub_icons.dart';
import '../widgets/offline_banner.dart';
import 'catalog/home_screen.dart';
import 'catalog/wishlist_tab.dart';
import 'feedback/pam_feedback_tab.dart';
import 'profile/profile_screen.dart';
import 'sell/sell_product_screen.dart';
import 'admin/admin_dashboard_screen.dart';

class MainNavScreen extends StatefulWidget {
  const MainNavScreen({super.key});

  @override
  State<MainNavScreen> createState() => _MainNavScreenState();
}

class _MainNavScreenState extends State<MainNavScreen> {
  int _currentIndex = 0;

  final List<Widget> _tabs = [
    const HomeScreen(),
    const WishlistTab(),
    const SellProductScreen(),
    const PamFeedbackTab(),
    const ProfileScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final notif = context.watch<NotificationProvider>();

    if (auth.isAdmin) {
      return const Scaffold(
        body: SafeArea(
          top: true,
          bottom: false,
          child: Column(
            children: [
              OfflineBanner(),
              Expanded(child: AdminDashboardScreen()),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      body: SafeArea(
        top: true,
        bottom: false,
        child: Column(
          children: [
            const OfflineBanner(),
            Expanded(
              child: IndexedStack(index: _currentIndex, children: _tabs),
            ),
          ],
        ),
      ),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: AppColors.border, width: 1)),
        ),
        child: BottomNavigationBar(
          currentIndex: _currentIndex,
          onTap: (index) {
            setState(() {
              _currentIndex = index;
            });
          },
          items: [
            const BottomNavigationBarItem(
              icon: Icon(Icons.home_outlined),
              activeIcon: Icon(Icons.home),
              label: 'Home',
            ),
            BottomNavigationBarItem(
              icon: _NavBadge(
                count: notif.unreadCount,
                child: Image.asset(
                  'assets/images/LogoHalamanHomeKiriAtas.png',
                  width: 24,
                  height: 24,
                  fit: BoxFit.contain,
                ),
              ),
              activeIcon: _NavBadge(
                count: notif.unreadCount,
                child: Image.asset(
                  'assets/images/LogoHalamanHomeKiriAtas.png',
                  width: 24,
                  height: 24,
                  fit: BoxFit.contain,
                ),
              ),
              label: 'Wishlist',
            ),
            BottomNavigationBarItem(
              icon: const _NavAddButton(active: false),
              activeIcon: const _NavAddButton(active: true),
              label: 'Jual',
            ),
            const BottomNavigationBarItem(
              icon: HubIcon(HubIconKind.feedback, size: 22),
              activeIcon: HubIcon(HubIconKind.feedback, size: 22),
              label: 'Saran',
            ),
            const BottomNavigationBarItem(
              icon: Icon(Icons.person_outline),
              activeIcon: Icon(Icons.person),
              label: 'Profil',
            ),
          ],
        ),
      ),
    );
  }
}

/// Ikon "+" untuk tab Jual — aksi utama, dilingkari penuh saat aktif.
class _NavAddButton extends StatelessWidget {
  const _NavAddButton({required this.active});

  final bool active;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 30,
      height: 30,
      decoration: BoxDecoration(
        color: active ? AppColors.primary : AppColors.neutral,
        shape: BoxShape.circle,
        border: Border.all(
          color: active ? AppColors.primary : AppColors.border,
        ),
      ),
      child: Icon(
        Icons.add_rounded,
        size: 18,
        color: active ? AppColors.neutral : AppColors.primary,
      ),
    );
  }
}

/// Badge kecil di atas ikon tab, dipakai untuk notifikasi belum dibaca.
class _NavBadge extends StatelessWidget {
  const _NavBadge({required this.count, required this.child});

  final int count;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (count <= 0) return child;

    return Stack(
      clipBehavior: Clip.none,
      children: [
        child,
        Positioned(
          right: -7,
          top: -4,
          child: Container(
            key: const Key('badge_nav_unread'),
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
            constraints: const BoxConstraints(minWidth: 15, minHeight: 15),
            decoration: BoxDecoration(
              color: AppColors.tertiary,
              borderRadius: BorderRadius.circular(AppRadius.full),
            ),
            child: Text(
              '$count',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 9,
                fontWeight: FontWeight.w800,
                color: AppColors.neutral,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
