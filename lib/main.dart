import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'core/services/hive_service.dart';
import 'core/services/notification_service.dart';
import 'core/services/preferences_service.dart';
import 'core/services/sync_service.dart';
import 'core/theme/app_theme.dart';
import 'core/utils/time_converter.dart';
import 'providers/admin_provider.dart';
import 'providers/auction_provider.dart';
import 'providers/auth_provider.dart';
import 'providers/cart_wishlist_provider.dart';
import 'providers/catalog_provider.dart';
import 'providers/connectivity_provider.dart';
import 'providers/wallet_order_provider.dart';
import 'providers/chat_provider.dart';
import 'providers/notification_provider.dart';
import 'screens/splash/splash_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize Core Services
  await PreferencesService.init();
  await HiveService.initHive();
  await NotificationService.init();
  TimeConverter.initTimeZones();
  SyncService.init();

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => ConnectivityProvider()),
        ChangeNotifierProvider(create: (_) => AuthProvider()),
        ChangeNotifierProvider(create: (_) => CatalogProvider()),
        ChangeNotifierProvider(create: (_) => CartWishlistProvider()),
        ChangeNotifierProvider(create: (_) => WalletOrderProvider()),
        ChangeNotifierProvider(create: (_) => ChatProvider()),
        ChangeNotifierProvider(create: (_) => NotificationProvider()),
        ChangeNotifierProvider(create: (_) => AuctionProvider()),
        ChangeNotifierProvider(create: (_) => AdminProvider()),
      ],
      child: const HeartsCollectiveApp(),
    ),
  );
}

class HeartsCollectiveApp extends StatelessWidget {
  const HeartsCollectiveApp({super.key});

  @override
  Widget build(BuildContext context) {
    return const _UserStateBinder(child: _AppView());
  }
}

class _AppView extends StatelessWidget {
  const _AppView();

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Hearts Collective',
    debugShowCheckedModeBanner: false,
    theme: AppTheme.lightTheme,
    home: const SplashScreen(),
  );
}

class _UserStateBinder extends StatefulWidget {
  const _UserStateBinder({required this.child});

  final Widget child;

  @override
  State<_UserStateBinder> createState() => _UserStateBinderState();
}

class _UserStateBinderState extends State<_UserStateBinder> {
  String? _loadedUserId;

  @override
  void initState() {
    super.initState();
    NotificationService.onNotification = (title, body, category) async {
      if (!mounted) return;
      context.read<NotificationProvider>().addNotification(
        title: title,
        body: body,
        category: category,
      );
    };
  }

  @override
  Widget build(BuildContext context) {
    final userId = context.watch<AuthProvider>().currentUserId;
    if (userId != _loadedUserId) {
      _loadedUserId = userId;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        context.read<CartWishlistProvider>().loadForUser(userId);
        context.read<NotificationProvider>().loadForUser(userId);
        context.read<NotificationProvider>().syncFromServer();
        if (userId != null) {
          context.read<CatalogProvider>().loadCurrencyForUser(userId);
        }
      });
    }
    return widget.child;
  }
}
