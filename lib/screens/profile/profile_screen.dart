import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../core/constants/api_constants.dart';
import '../../core/services/api_service.dart';
import '../../core/services/hive_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/currency_converter.dart';
import '../../core/utils/image_compress_util.dart';
import '../../widgets/app_ui.dart';
import '../../providers/auth_provider.dart';
import '../../providers/catalog_provider.dart';
import '../admin/admin_dashboard_screen.dart';
import 'ledger_transactions_sheet.dart';
import 'my_orders_sheet.dart';
import 'topup_sheet.dart';
import 'withdraw_sheet.dart';
import 'kyc_sheet.dart';
import 'edit_profile_dialog.dart';
import 'seller_dashboard_screen.dart';
import 'address_management_screen.dart';
import 'change_password_sheet.dart';
import '../hub/dress_up_wardrobe.dart';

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

        final compressed = await ImageCompressUtil.compressImage(
          File(picked.path),
        );

        await ApiService.putMultipart(
          ApiConstants.usersProfile,
          fileFieldName: 'avatar',
          file: compressed,
        );

        if (mounted) {
          final messenger = ScaffoldMessenger.of(context);
          final authProvider = context.read<AuthProvider>();
          final currentUid = authProvider.currentUserId;
          if (currentUid != null) {
            await HiveService.setDressUpAvatarUsedForProfile(currentUid, false);
          }
          await authProvider.refreshProfile();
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
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Gagal memperbarui avatar: $e')));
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
        child: Material(
          type: MaterialType.transparency,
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
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final catalog = context.watch<CatalogProvider>();

    final user = auth.currentUser;
    final fullName = user?['fullName'] ?? 'Pengguna Hearts';
    final username = user?['username'] ?? 'user';
    final email = user?['email'] ?? '-';
    final phone = user?['phone'] as String?;
    final bool isKycVerified = user?['isKycVerified'] == true;
    final avatarUrl = user?['avatarUrl'] as String?;
    final double walletBalance =
        (user?['walletBalance'] as num?)?.toDouble() ?? 0.0;
    final currency = catalog.selectedCurrency;
    final fxRates = catalog.fxRates;
    final currentUserId = auth.currentUserId;
    final useDressUpAvatar = currentUserId != null &&
        HiveService.isDressUpAvatarUsedForProfile(currentUserId);
    final dressUpData =
        useDressUpAvatar ? HiveService.getDressUpAvatar(currentUserId) : null;
    final dressUpState =
        dressUpData != null ? KeriAvatarState.fromMap(dressUpData) : null;

    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(title: const AppBarTitle('Profil')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // User Profile Card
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
                          backgroundImage:
                              dressUpState == null &&
                                      avatarUrl != null &&
                                      avatarUrl.isNotEmpty
                                  ? CachedNetworkImageProvider(
                                      ApiConstants.resolveImageUrl(avatarUrl),
                                    )
                                  : null,
                          child: dressUpState != null
                              ? SizedBox(
                                  width: 68,
                                  height: 68,
                                  child: KeriAvatarWidget(
                                    state: dressUpState,
                                    isHeadshot: true,
                                  ),
                                )
                              : (avatarUrl == null || avatarUrl.isEmpty
                                  ? Text(
                                      fullName.isNotEmpty
                                          ? fullName[0].toUpperCase()
                                          : 'U',
                                      style: const TextStyle(
                                        fontSize: 24,
                                        fontWeight: FontWeight.w700,
                                        fontFamily: 'PlayfairDisplay',
                                        color: AppColors.primary,
                                      ),
                                    )
                                  : null),
                        ),
                        if (_isUploadingAvatar)
                          const Positioned.fill(
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: AppColors.primary,
                            ),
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
                              child: const Icon(
                                Icons.camera_alt,
                                size: 12,
                                color: AppColors.neutral,
                              ),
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
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  fullName,
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              if (isKycVerified) ...[
                                const SizedBox(width: 4),
                                const Icon(
                                  Icons.verified_rounded,
                                  size: 16,
                                  color: Color(0xFF1D9BF0),
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 2),
                          Row(
                            children: [
                              Text(
                                '@$username',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                  color: AppColors.secondary,
                                ),
                              ),
                              const SizedBox(width: 8),
                              const Icon(
                                Icons.star_rounded,
                                size: 13,
                                color: Colors.amber,
                              ),
                              const SizedBox(width: 2),
                              Text(
                                '${auth.sellerRating.toStringAsFixed(1)} (${auth.totalReviews})',
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.primary,
                                ),
                              ),
                              if (auth.isVacationMode) ...[
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 5,
                                    vertical: 1.5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.statusWarning.withValues(
                                      alpha: 0.2,
                                    ),
                                    borderRadius: BorderRadius.circular(
                                      AppRadius.sm,
                                    ),
                                  ),
                                  child: const Text(
                                    'LIBUR',
                                    style: TextStyle(
                                      fontSize: 9,
                                      fontWeight: FontWeight.w800,
                                      color: AppColors.statusWarning,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '$email${phone != null && phone.isNotEmpty ? ' • $phone' : ''}',
                            style: const TextStyle(
                              fontSize: 11,
                              color: AppColors.secondary,
                            ),
                          ),
                          if (auth.bio != null && auth.bio!.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text(
                              auth.bio!,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 11,
                                fontStyle: FontStyle.italic,
                                color: AppColors.secondary,
                              ),
                            ),
                          ],
                          const SizedBox(height: 6),
                          InkWell(
                            onTap: () async {
                              final updated = await EditProfileDialog.show(
                                context,
                              );
                              if (updated == true && context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    backgroundColor: AppColors.statusSuccess,
                                    content: Text(
                                      'Profil berhasil diperbarui!',
                                    ),
                                  ),
                                );
                              }
                            },
                            borderRadius: BorderRadius.circular(AppRadius.sm),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3.5,
                              ),
                              decoration: BoxDecoration(
                                border: Border.all(color: AppColors.border),
                                borderRadius: BorderRadius.circular(
                                  AppRadius.sm,
                                ),
                                color: AppColors.surface,
                              ),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.edit_outlined,
                                    size: 12,
                                    color: AppColors.primary,
                                  ),
                                  SizedBox(width: 4),
                                  Text(
                                    'Ubah Profil',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.primary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          if (HiveService.hasGrailHunterBadge(context.read<AuthProvider>().currentUserId ?? '')) ...[
                            const SizedBox(height: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2.5,
                              ),
                              decoration: BoxDecoration(
                                gradient: const LinearGradient(
                                  colors: [
                                    Color(0xFFD4AF37),
                                    Color(0xFFFFE082),
                                    Color(0xFFAA771C),
                                  ],
                                ),
                                borderRadius: BorderRadius.circular(
                                  AppRadius.sm,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: const Color(0xFFD4AF37)
                                        .withValues(alpha: 0.3),
                                    blurRadius: 4,
                                    offset: const Offset(0, 1),
                                  ),
                                ],
                              ),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.military_tech_rounded,
                                    size: 13,
                                    color: Colors.black87,
                                  ),
                                  SizedBox(width: 4),
                                  Text(
                                    'GRAIL HUNTER',
                                    style: TextStyle(
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w800,
                                      color: Colors.black87,
                                      letterSpacing: 0.8,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Hearts Pay Wallet Balance Card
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
                          'Hearts Pay',
                          style: TextStyle(
                            fontSize: 12,
                            letterSpacing: 0.4,
                            fontWeight: FontWeight.w600,
                            color: AppColors.muted,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(AppRadius.sm),
                          ),
                          child: const Text(
                            'In-App Escrow',
                            style: TextStyle(
                              fontSize: 10,
                              color: AppColors.neutral,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      CurrencyConverter.format(
                        walletBalance,
                        currency: currency,
                        fxRates: fxRates,
                      ),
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
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                              ),
                            ),
                            onPressed: () {
                              showModalBottomSheet(
                                context: context,
                                isScrollControlled: true,
                                backgroundColor: Colors.transparent,
                                builder: (_) => const TopupSheet(),
                              );
                            },
                            icon: const Icon(Icons.add_card_rounded, size: 15),
                            label: const Text(
                              '+ Top-Up',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.neutral,
                              foregroundColor: AppColors.primary,
                              minimumSize: const Size(double.infinity, 38),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                              ),
                            ),
                            onPressed: () {
                              showModalBottomSheet(
                                context: context,
                                isScrollControlled: true,
                                backgroundColor: Colors.transparent,
                                builder: (_) => const WithdrawSheet(),
                              );
                            },
                            icon: const Icon(Icons.outbox_rounded, size: 15),
                            label: const Text(
                              'Tarik Dana',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          backgroundColor: Colors.transparent,
                          foregroundColor: AppColors.neutral,
                          side: const BorderSide(color: Colors.white38),
                          minimumSize: const Size(double.infinity, 36),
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
                        icon: const Icon(
                          Icons.history_rounded,
                          size: 16,
                          color: AppColors.neutral,
                        ),
                        label: const Text(
                          'Lihat Riwayat Mutasi Ledger',
                          style: TextStyle(
                            fontSize: 11,
                            color: AppColors.neutral,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              // Activity & Offline Storage Shortcuts
              const Text(
                'Aktivitas',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w400,
                  fontFamily: 'PlayfairDisplay',
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(height: 8),

              Material(
                color: AppColors.neutral,
                clipBehavior: Clip.antiAlias,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  side: const BorderSide(color: AppColors.border),
                ),
                child: Column(
                  children: [
                    if (auth.isAdmin) ...[
                      ListTile(
                        leading: const Icon(
                          Icons.admin_panel_settings_outlined,
                          color: AppColors.tertiary,
                        ),
                        title: const Text(
                          'Admin Panel',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        subtitle: const Text(
                          'Review lelang, kelola pengguna & sengketa',
                          style: TextStyle(
                            fontSize: 11,
                            color: AppColors.secondary,
                          ),
                        ),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const AdminDashboardScreen(),
                            ),
                          );
                        },
                      ),
                      const Divider(height: 1, color: AppColors.border),
                    ],
                    if (!auth.isAdmin) ...[
                      ListTile(
                        leading: const Icon(
                          Icons.receipt_long_outlined,
                          color: AppColors.primary,
                        ),
                        title: const Text(
                          'Pesanan & Escrow',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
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
                        leading: const Icon(
                          Icons.storefront_outlined,
                          color: AppColors.primary,
                        ),
                        title: const Text(
                          'Dashboard Penjual',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const SellerDashboardScreen(),
                            ),
                          );
                        },
                      ),
                      const Divider(height: 1, color: AppColors.border),
                    ],
                    ListTile(
                      leading: const Icon(
                        Icons.location_on_outlined,
                        color: AppColors.primary,
                      ),
                      title: const Text(
                        'Alamat Pengiriman',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const AddressManagementScreen(),
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              // Seller KYC Verification Section
              const Text(
                'VERIFIKASI IDENTITAS PENJUAL (AI KYC)',
                style: TextStyle(
                  fontSize: 11,
                  letterSpacing: 1,
                  fontWeight: FontWeight.w600,
                  color: AppColors.secondary,
                ),
              ),
              const SizedBox(height: 8),
              Material(
                color: AppColors.neutral,
                clipBehavior: Clip.antiAlias,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  side: BorderSide(
                    color: isKycVerified
                        ? const Color(0xFF1D9BF0)
                        : AppColors.border,
                  ),
                ),
                child: ListTile(
                  leading: Icon(
                    isKycVerified
                        ? Icons.verified_rounded
                        : Icons.shield_outlined,
                    color: isKycVerified
                        ? const Color(0xFF1D9BF0)
                        : AppColors.primary,
                  ),
                  title: Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Status Verifikasi KYC',
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: isKycVerified
                                ? const Color(0xFF1D9BF0)
                                      .withValues(alpha: 0.15)
                                : AppColors.surface,
                            borderRadius: BorderRadius.circular(AppRadius.sm),
                          ),
                          child: Text(
                            isKycVerified ? 'VERIFIED' : 'BELUM TERVERIFIKASI',
                            style: TextStyle(
                              fontSize: 9,
                              fontWeight: FontWeight.w700,
                              color: isKycVerified
                                  ? const Color(0xFF1D9BF0)
                                  : AppColors.secondary,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                    ],
                  ),
                  subtitle: Text(
                    isKycVerified
                        ? 'Akun telah terverifikasi identitas resmi dengan Centang Biru Penjual.'
                        : 'Unggah KTP / Paspor untuk mendapatkan Centang Biru Penjual via Gemini AI Vision.',
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppColors.secondary,
                    ),
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () {
                    showModalBottomSheet(
                      context: context,
                      isScrollControlled: true,
                      backgroundColor: Colors.transparent,
                      builder: (_) => const KycSheet(),
                    );
                  },
                ),
              ),
              const SizedBox(height: 24),

              // Security & Biometrics Section
              const Text(
                'Keamanan',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w400,
                  fontFamily: 'PlayfairDisplay',
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(height: 8),
              Material(
                color: AppColors.neutral,
                clipBehavior: Clip.antiAlias,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  side: const BorderSide(color: AppColors.border),
                ),
                child: Column(
                  children: [
                    SwitchListTile(
                      title: const Text(
                        'Login Biometrik',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      value: auth.biometricEnabled,
                      activeThumbColor: AppColors.primary,
                      onChanged: (val) async {
                        await auth.toggleBiometric(val);
                      },
                    ),
                    const Divider(height: 1, color: AppColors.border),
                    ListTile(
                      leading: const Icon(
                        Icons.lock_reset_rounded,
                        color: AppColors.primary,
                      ),
                      title: const Text(
                        'Ubah Kata Sandi',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () => ChangePasswordSheet.show(context),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              // Seller Vacation Mode Section
              const Text(
                'Status Toko',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w400,
                  fontFamily: 'PlayfairDisplay',
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(height: 8),
              Material(
                color: AppColors.neutral,
                clipBehavior: Clip.antiAlias,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  side: BorderSide(
                    color: auth.isVacationMode
                        ? AppColors.statusWarning
                        : AppColors.border,
                  ),
                ),
                child: Column(
                  children: [
                    SwitchListTile(
                      title: const Text(
                        'Mode Libur Toko (Vacation Mode)',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      subtitle: const Text(
                        'Nonaktifkan sementara tombol checkout & tawar harga pada seluruh pakaian Anda',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.secondary,
                        ),
                      ),
                      value: auth.isVacationMode,
                      activeThumbColor: AppColors.statusWarning,
                      onChanged: (val) async {
                        await auth.toggleVacationMode(
                          val,
                          message: 'Penjual sedang libur sementara',
                        );
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              backgroundColor: val
                                  ? AppColors.statusWarning
                                  : AppColors.statusSuccess,
                              content: Text(
                                val
                                    ? 'Mode Libur Toko Aktif. Checkout & tawar dinonaktifkan sementara.'
                                    : 'Mode Libur Toko Dimatikan. Toko Anda kembali siap menerima pesanan!',
                              ),
                            ),
                          );
                        }
                      },
                    ),
                    if (auth.isVacationMode) ...[
                      const Divider(height: 1, color: AppColors.border),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        color: AppColors.statusWarning.withValues(alpha: 0.1),
                        child: const Row(
                          children: [
                            Icon(
                              Icons.beach_access_rounded,
                              size: 16,
                              color: AppColors.statusWarning,
                            ),
                            SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Toko sedang libur. Banner pengumuman ditampilkan di halaman detail produk Anda.',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: AppColors.primary,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 36),

              // Logout Action
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.tertiary,
                  side: const BorderSide(color: AppColors.tertiary, width: 1.5),
                  backgroundColor: AppColors.neutral,
                ),
                onPressed: () async {
                  await auth.logout();
                },
                icon: const Icon(
                  Icons.logout_rounded,
                  color: AppColors.tertiary,
                  size: 20,
                ),
                label: const Text(
                  'Logout dari Akun',
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }
}
