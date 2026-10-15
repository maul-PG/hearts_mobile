import 'dart:io';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import '../../core/constants/api_constants.dart';
import '../../core/services/api_service.dart';
import '../../core/services/notification_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/currency_converter.dart';
import '../../core/utils/image_compress_util.dart';
import '../../providers/auth_provider.dart';
import '../../providers/cart_wishlist_provider.dart';
import '../../providers/catalog_provider.dart';
import '../tab1_explore/cart_sheet.dart';
import 'ledger_transactions_sheet.dart';
import 'my_orders_sheet.dart';
import 'topup_sheet.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _picker = ImagePicker();
  bool _isUploadingAvatar = false;

  Future<void> _updateAvatar(ImageSource source) async {
    try {
      final picked = await _picker.pickImage(source: source);
      if (picked != null) {
        setState(() => _isUploadingAvatar = true);

        final compressed = await ImageCompressUtil.compressImage(File(picked.path));

        await ApiService.putMultipart(
          ApiConstants.usersProfile,
          fileFieldName: 'avatar',
          file: compressed,
        );

        if (mounted) {
          final messenger = ScaffoldMessenger.of(context);
          await context.read<AuthProvider>().initAuth();
          messenger.showSnackBar(
            const SnackBar(
              backgroundColor: AppColors.statusSuccess,
              content: Text('Foto profil berhasil diperbarui!'),
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal memperbarui avatar: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isUploadingAvatar = false);
      }
    }
  }

  void _showAvatarPicker() {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.neutral,
      builder: (ctx) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: const Icon(Icons.camera_alt_outlined),
              title: const Text('Ambil Foto Kamera'),
              onTap: () {
                Navigator.pop(ctx);
                _updateAvatar(ImageSource.camera);
              },
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Pilih dari Galeri'),
              onTap: () {
                Navigator.pop(ctx);
                _updateAvatar(ImageSource.gallery);
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final catalog = context.watch<CatalogProvider>();
    final cartWishlist = context.watch<CartWishlistProvider>();

    final user = auth.currentUser;
    final fullName = user?['fullName'] ?? 'Pengguna Hearts';
    final username = user?['username'] ?? 'user';
    final email = user?['email'] ?? '-';
    final avatarUrl = user?['avatarUrl'] as String?;
    final double walletBalance = (user?['walletBalance'] as num?)?.toDouble() ?? 0.0;
    final currency = catalog.selectedCurrency;
    final fxRates = catalog.fxRates;

    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        title: const Text('PROFIL & PENGATURAN'),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 1. User Avatar & Info Card
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: AppColors.neutral,
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  border: Border.all(color: AppColors.border),
                ),
                child: Row(
                  children: [
                    Stack(
                      children: [
                        CircleAvatar(
                          radius: 34,
                          backgroundColor: AppColors.surface,
                          backgroundImage: avatarUrl != null && avatarUrl.isNotEmpty
                              ? CachedNetworkImageProvider(ApiConstants.resolveImageUrl(avatarUrl))
                              : null,
                          child: avatarUrl == null || avatarUrl.isEmpty
                              ? Text(
                                  fullName.isNotEmpty ? fullName[0].toUpperCase() : 'U',
                                  style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700, fontFamily: 'serif', color: AppColors.primary),
                                )
                              : null,
                        ),
                        if (_isUploadingAvatar)
                          const Positioned.fill(
                            child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.primary),
                          ),
                        Positioned(
                          bottom: 0,
                          right: 0,
                          child: GestureDetector(
                            onTap: _showAvatarPicker,
                            child: Container(
                              padding: const EdgeInsets.all(4),
                              decoration: const BoxDecoration(
                                color: AppColors.primary,
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(Icons.camera_alt, size: 12, color: AppColors.neutral),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(fullName, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                          const SizedBox(height: 2),
                          Text('@$username', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: AppColors.secondary)),
                          const SizedBox(height: 2),
                          Text(email, style: const TextStyle(fontSize: 11, color: AppColors.secondary)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // 2. Hearts Pay Wallet Balance Card (FR-14)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: AppColors.primary,
                  borderRadius: BorderRadius.circular(AppRadius.md),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'HEARTS PAY LEDGER',
                          style: TextStyle(fontSize: 11, letterSpacing: 1.5, fontWeight: FontWeight.w600, color: AppColors.muted),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(AppRadius.sm),
                          ),
                          child: const Text('In-App Escrow', style: TextStyle(fontSize: 10, color: AppColors.neutral)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      CurrencyConverter.format(walletBalance, currency: currency, fxRates: fxRates),
                      style: const TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.w700,
                        color: AppColors.neutral,
                        fontFamily: 'monospace',
                        letterSpacing: -0.5,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.neutral,
                              foregroundColor: AppColors.primary,
                              minimumSize: const Size(double.infinity, 38),
                              padding: const EdgeInsets.symmetric(horizontal: 10),
                            ),
                            onPressed: () {
                              showModalBottomSheet(
                                context: context,
                                isScrollControlled: true,
                                backgroundColor: Colors.transparent,
                                builder: (_) => const TopupSheet(),
                              );
                            },
                            icon: const Icon(Icons.add_card_rounded, size: 16),
                            label: const Text('+ Top-Up Saldo', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              backgroundColor: Colors.transparent,
                              foregroundColor: AppColors.neutral,
                              side: const BorderSide(color: Colors.white38),
                              minimumSize: const Size(double.infinity, 38),
                              padding: const EdgeInsets.symmetric(horizontal: 10),
                            ),
                            onPressed: () {
                              showModalBottomSheet(
                                context: context,
                                isScrollControlled: true,
                                backgroundColor: Colors.transparent,
                                builder: (_) => const LedgerTransactionsSheet(),
                              );
                            },
                            icon: const Icon(Icons.history_rounded, size: 16, color: AppColors.neutral),
                            label: const Text('Mutasi Ledger', style: TextStyle(fontSize: 12, color: AppColors.neutral)),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              // 3. Transactions & Hive Management Shortcuts
              const Text(
                'AKTIVITAS & PENYIMPANAN OFFLINE',
                style: TextStyle(fontSize: 11, letterSpacing: 1, fontWeight: FontWeight.w600, color: AppColors.secondary),
              ),
              const SizedBox(height: 8),

              Container(
                decoration: BoxDecoration(
                  color: AppColors.neutral,
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  border: Border.all(color: AppColors.border),
                ),
                child: Column(
                  children: [
                    ListTile(
                      leading: const Icon(Icons.receipt_long_outlined, color: AppColors.primary),
                      title: const Text('Pesanan & Escrow Saya', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
                      subtitle: const Text('Konfirmasi penerimaan, cetak block kepemilikan, atau relist', style: TextStyle(fontSize: 11, color: AppColors.secondary)),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () {
                        showModalBottomSheet(
                          context: context,
                          isScrollControlled: true,
                          backgroundColor: Colors.transparent,
                          builder: (_) => const MyOrdersSheet(),
                        );
                      },
                    ),
                    const Divider(height: 1, color: AppColors.border),
                    ListTile(
                      leading: const Icon(Icons.shopping_bag_outlined, color: AppColors.primary),
                      title: const Text('Keranjang Belanja Offline (Hive)', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
                      subtitle: Text('${cartWishlist.cartCount} item tersimpan di box lokal terenkripsi AES-256', style: const TextStyle(fontSize: 11, color: AppColors.secondary)),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () {
                        showModalBottomSheet(
                          context: context,
                          isScrollControlled: true,
                          backgroundColor: Colors.transparent,
                          builder: (_) => const CartSheet(),
                        );
                      },
                    ),
                    const Divider(height: 1, color: AppColors.border),
                    ListTile(
                      leading: const Icon(Icons.favorite_outline_rounded, color: AppColors.primary),
                      title: const Text('Daftar Keinginan (Wishlist Hive)', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
                      subtitle: Text('${cartWishlist.wishlistCount} produk tersimpan di wishlist', style: const TextStyle(fontSize: 11, color: AppColors.secondary)),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('Wishlist menyimpan ${cartWishlist.wishlistCount} item di Hive box.')),
                        );
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              // 4. Security & Biometrics Section (FR-04)
              const Text(
                'KEAMANAN & AUTENTIKASI',
                style: TextStyle(fontSize: 11, letterSpacing: 1, fontWeight: FontWeight.w600, color: AppColors.secondary),
              ),
              const SizedBox(height: 8),
              Container(
                decoration: BoxDecoration(
                  color: AppColors.neutral,
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  border: Border.all(color: AppColors.border),
                ),
                child: SwitchListTile(
                  title: const Text('Login Sidik Jari / Biometrik', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
                  subtitle: const Text('Kunci aplikasi dengan sensor biometrik saat dibuka kembali', style: TextStyle(fontSize: 12, color: AppColors.secondary)),
                  value: auth.biometricEnabled,
                  activeThumbColor: AppColors.primary,
                  onChanged: (val) async {
                    await auth.toggleBiometric(val);
                  },
                ),
              ),
              const SizedBox(height: 24),

              // 5. Local Notification Test
              const Text(
                'UJI COBA NOTIFIKASI LOKAL',
                style: TextStyle(fontSize: 11, letterSpacing: 1, fontWeight: FontWeight.w600, color: AppColors.secondary),
              ),
              const SizedBox(height: 8),
              Container(
                decoration: BoxDecoration(
                  color: AppColors.neutral,
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  border: Border.all(color: AppColors.border),
                ),
                child: ListTile(
                  leading: const Icon(Icons.notifications_active_outlined, color: AppColors.primary),
                  title: const Text('Picu Notifikasi Drop / Voucher', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
                  subtitle: const Text('Test flutter_local_notifications instan di ponsel Anda', style: TextStyle(fontSize: 12, color: AppColors.secondary)),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () async {
                    await NotificationService.showInstantNotification(
                      title: '🔥 Exclusive Drop Dimulai!',
                      body: 'Helmut Lang 1999 Astro Biker Jacket kini tersedia untuk dibeli di Hearts Collective.',
                    );
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Notifikasi lokal berhasil dipicu ke status bar.'), duration: Duration(seconds: 2)),
                      );
                    }
                  },
                ),
              ),
              const SizedBox(height: 36),

              // 6. Logout Button
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.tertiary,
                  side: const BorderSide(color: AppColors.tertiary, width: 1.5),
                  backgroundColor: AppColors.neutral,
                ),
                onPressed: () async {
                  await auth.logout();
                },
                icon: const Icon(Icons.logout_rounded, color: AppColors.tertiary, size: 20),
                label: const Text('LOGOUT DARI AKUN', style: TextStyle(fontWeight: FontWeight.w600, letterSpacing: 0.5)),
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }
}
