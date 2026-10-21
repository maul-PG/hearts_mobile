import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/theme/app_theme.dart';
import '../providers/catalog_provider.dart';
import '../providers/connectivity_provider.dart';

/// Strip status jaringan di bawah AppBar.
///
/// Tampil saat perangkat benar-benar offline atau saat katalog gagal
/// menghubungi server dan terpaksa memakai cache Hive. Tombol "Coba Lagi"
/// hanya muncul pada kondisi cache supaya user bisa langsung memicu ulang
/// request tanpa harus menarik halaman.
class OfflineBanner extends StatelessWidget {
  const OfflineBanner({super.key});

  @override
  Widget build(BuildContext context) {
    final connectivity = context.watch<ConnectivityProvider>();
    final catalog = context.watch<CatalogProvider>();
    final isOffline = connectivity.isOffline;
    final usingCache = catalog.isUsingCachedCatalog;
    final productCount = catalog.products.length;

    final title = isOffline ? 'Mode Offline' : 'Server Tidak Terjangkau';
    final subtitle = isOffline
        ? (usingCache && productCount > 0
              ? 'Menampilkan $productCount produk dari cache lokal'
              : 'Periksa koneksi internet Anda')
        : (productCount > 0
              ? 'Menampilkan $productCount produk tersimpan'
              : 'Menampilkan katalog tersimpan');

    return AnimatedCrossFade(
      firstChild: Container(
        key: const Key('offline_banner'),
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(16, 8, 10, 8),
        decoration: const BoxDecoration(
          color: AppColors.muted,
          border: Border(
            bottom: BorderSide(color: AppColors.tertiary, width: 2),
          ),
        ),
        child: Row(
          children: [
            Icon(
              isOffline ? Icons.wifi_off_rounded : Icons.cloud_off_rounded,
              size: 18,
              color: AppColors.tertiary,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.primary,
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    subtitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11.5,
                      height: 1.25,
                      fontWeight: FontWeight.w500,
                      color: AppColors.secondary,
                    ),
                  ),
                ],
              ),
            ),
            if (usingCache) ...[
              const SizedBox(width: 8),
              _RetryButton(
                isLoading: catalog.isLoading,
                onPressed: catalog.loadCatalog,
              ),
            ],
          ],
        ),
      ),
      secondChild: const SizedBox.shrink(),
      crossFadeState: (isOffline || usingCache)
          ? CrossFadeState.showFirst
          : CrossFadeState.showSecond,
      duration: const Duration(milliseconds: 300),
    );
  }
}

class _RetryButton extends StatelessWidget {
  const _RetryButton({
    required this.isLoading,
    required this.onPressed,
  });

  final bool isLoading;
  final Future<void> Function() onPressed;

  @override
  Widget build(BuildContext context) {
    return TextButton(
      key: const Key('btn_retry_catalog'),
      onPressed: isLoading ? null : onPressed,
      style: TextButton.styleFrom(
        backgroundColor: AppColors.neutral,
        foregroundColor: AppColors.primary,
        disabledForegroundColor: AppColors.secondary,
        minimumSize: const Size(0, 34),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.full),
          side: const BorderSide(color: AppColors.border),
        ),
        textStyle: const TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (isLoading)
            const SizedBox(
              width: 13,
              height: 13,
              child: CircularProgressIndicator(
                strokeWidth: 1.8,
                color: AppColors.primary,
              ),
            )
          else
            const Icon(Icons.refresh_rounded, size: 15),
          const SizedBox(width: 5),
          Text(isLoading ? 'Memuat' : 'Coba Lagi'),
        ],
      ),
    );
  }
}
