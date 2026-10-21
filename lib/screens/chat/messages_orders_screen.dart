import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_theme.dart';
import '../../providers/cart_wishlist_provider.dart';
import '../../widgets/app_ui.dart';
import '../catalog/cart_sheet.dart';

/// Troli Keranjang — tempat utama belanjaan yang mau dibeli.
///
/// Di sini hanya ada keranjang. Wishlist dan notifikasi sudah jadi tab
/// sendiri di bottom navigation.
class MessagesOrdersScreen extends StatefulWidget {
  const MessagesOrdersScreen({super.key});

  @override
  State<MessagesOrdersScreen> createState() => _MessagesOrdersScreenState();
}

class _MessagesOrdersScreenState extends State<MessagesOrdersScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<CartWishlistProvider>().syncCartWithServer();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        title: const AppBarTitle('Troli Keranjang'),
      ),
      body: const CartSheet(embedded: true),
    );
  }
}
