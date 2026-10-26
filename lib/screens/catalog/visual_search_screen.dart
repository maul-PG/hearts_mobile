import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/constants/api_constants.dart';
import '../../core/services/api_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/image_compress_util.dart';
import '../../core/utils/marketplace_links.dart';
import '../../widgets/preloved_product_grid.dart';

/// Pencarian visual: foto barang -> produk paling mirip di katalog.
///
/// Skor kemiripan dihitung server dari embedding gambar, bukan dari teks, jadi
/// foto yang diambil langsung dari kamera tetap bisa dicocokkan.
class VisualSearchScreen extends StatefulWidget {
  const VisualSearchScreen({super.key});

  @override
  State<VisualSearchScreen> createState() => _VisualSearchScreenState();
}

class _VisualSearchScreenState extends State<VisualSearchScreen> {
  final _picker = ImagePicker();

  File? _queryImage;
  bool _isSearching = false;
  String? _errorMessage;
  List<Map<String, dynamic>> _matches = [];
  Map<String, dynamic>? _analysis;

  Future<void> _pickAndSearch(ImageSource source) async {
    final picked = await _picker.pickImage(
      source: source,
      maxWidth: 1600,
      imageQuality: 85,
    );
    if (picked == null) return;

    final file = await ImageCompressUtil.compressImage(File(picked.path));
    if (!mounted) return;

    setState(() {
      _queryImage = file;
      _matches = [];
      _analysis = null;
      _errorMessage = null;
    });

    await _search(file);
  }

  Future<void> _search(File file) async {
    setState(() {
      _isSearching = true;
      _errorMessage = null;
    });

    try {
      final response = await ApiService.postMultipart(
        ApiConstants.aiVisualSearch,
        fileFieldName: 'image',
        file: file,
        fields: const {'limit': '12'},
        timeout: const Duration(seconds: 60),
      ) as Map<String, dynamic>?;

      if (!mounted) return;

      final matches = (response?['matches'] as List? ?? const [])
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList();
      final analysis = response?['analysis'];
      final parsedAnalysis = analysis is Map
          ? Map<String, dynamic>.from(analysis)
          : null;

      setState(() {
        _matches = matches;
        _analysis = parsedAnalysis;
        if (matches.isEmpty) {
          _errorMessage = 'Belum ada produk yang cukup mirip di katalog.';
        }
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.code == 'NO_VISUAL_MATCH'
            ? 'Belum ada produk yang cukup mirip di katalog.'
            : e.message;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _errorMessage = 'Pencarian gagal: $e');
    } finally {
      if (mounted) setState(() => _isSearching = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded, size: 22),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          'Cari dengan Foto',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 32),
        children: [
          _buildIntro(),
          if (_errorMessage != null) _buildError(_errorMessage!),
          if (_isSearching)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Column(
                children: [
                  CircularProgressIndicator(),
                  SizedBox(height: 12),
                  Text(
                    'Menganalisis foto...',
                    style: TextStyle(fontSize: 12, color: AppColors.secondary),
                  ),
                ],
              ),
            ),
          if (!_isSearching && _analysis != null)
            _buildAnalysisCard(_analysis!),
          if (!_isSearching && _matches.isNotEmpty) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
              child: Text(
                '${_matches.length} busana paling mirip',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppColors.primary,
                ),
              ),
            ),
            PrelovedProductGrid(products: _matches),
          ],
        ],
      ),
    );
  }

  Widget _buildAnalysisCard(Map<String, dynamic> analysis) {
    final isFashion = analysis['isFashion'] != false;
    final summary = (analysis['outfitSummary'] as String? ?? '').trim();
    final items = (analysis['items'] as List? ?? const [])
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .where((item) => (item['itemType'] as String? ?? '').trim().isNotEmpty)
        .toList();
    final keywords = (analysis['searchKeywords'] as List? ?? const [])
        .whereType<String>()
        .map((keyword) => keyword.trim())
        .where((keyword) => keyword.isNotEmpty)
        .toList();

    if (summary.isEmpty && items.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.neutral,
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.auto_awesome_rounded,
                  size: 18,
                  color: AppColors.primary,
                ),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'Analisis AI',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppColors.primary,
                    ),
                  ),
                ),
                if (!isFashion)
                  const Text(
                    'Bukan fashion',
                    style: TextStyle(fontSize: 10, color: AppColors.secondary),
                  ),
              ],
            ),
            if (summary.isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(
                summary,
                style: const TextStyle(
                  fontSize: 12,
                  height: 1.45,
                  color: AppColors.secondary,
                ),
              ),
            ],
            if (items.isNotEmpty) ...[
              const SizedBox(height: 12),
              ...items.map(_buildDetectedItem),
            ],
            if (isFashion && keywords.isNotEmpty) ...[
              const SizedBox(height: 12),
              const Text(
                'Kata kunci marketplace',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: keywords
                    .map((keyword) => Chip(label: Text(keyword)))
                    .toList(),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    onPressed: () => _openMarketplace(keywords, shopee: true),
                    icon: const Icon(Icons.shopping_bag_outlined, size: 15),
                    label: const Text('Shopee', style: TextStyle(fontSize: 12)),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      minimumSize: const Size(0, 34),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      visualDensity: VisualDensity.compact,
                    ),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => _openMarketplace(keywords, shopee: false),
                    icon: const Icon(Icons.storefront_outlined, size: 15),
                    label: const Text(
                      'Tokopedia',
                      style: TextStyle(fontSize: 12),
                    ),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      minimumSize: const Size(0, 34),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      visualDensity: VisualDensity.compact,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              TextButton.icon(
                onPressed: () => _copyKeywords(keywords),
                icon: const Icon(Icons.copy_rounded, size: 15),
                label: const Text(
                  'Salin kata kunci',
                  style: TextStyle(fontSize: 12),
                ),
                style: TextButton.styleFrom(
                  padding: EdgeInsets.zero,
                  minimumSize: const Size(0, 34),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildDetectedItem(Map<String, dynamic> item) {
    final itemType = (item['itemType'] as String? ?? '').trim();
    final category = (item['category'] as String? ?? '').trim();
    final colors = (item['colors'] as List? ?? const [])
        .whereType<String>()
        .map((color) => color.trim())
        .where((color) => color.isNotEmpty)
        .toList();
    final styleTags = (item['styleTags'] as List? ?? const [])
        .whereType<String>()
        .map((tag) => tag.trim())
        .where((tag) => tag.isNotEmpty)
        .toList();
    final detail = [...colors, ...styleTags].join(' · ');
    final label =
        category.isEmpty || category.toLowerCase() == itemType.toLowerCase()
        ? itemType
        : '$itemType · $category';

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppColors.primary,
            ),
          ),
          if (detail.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(
                detail,
                style: const TextStyle(
                  fontSize: 11,
                  color: AppColors.secondary,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _openMarketplace(
    List<String> keywords, {
    required bool shopee,
  }) async {
    final keyword = keywords.first;
    final uri = shopee ? shopeeSearchUri(keyword) : tokopediaSearchUri(keyword);

    var launched = false;
    try {
      launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      launched = false;
    }
    if (launched) return;

    await _copyKeywords(
      keywords,
      message: 'Marketplace tidak bisa dibuka. Kata kunci disalin, tempel manual di aplikasi.',
    );
  }

  Future<void> _copyKeywords(List<String> keywords, {String? message}) async {
    await Clipboard.setData(ClipboardData(text: keywords.join(', ')));
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          message ?? 'Kata kunci disalin. Tempel di Shopee atau Tokopedia.',
        ),
      ),
    );
  }

  Widget _buildIntro() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (_queryImage != null)
            ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.md),
              child: Image.file(
                _queryImage!,
                height: 180,
                width: double.infinity,
                fit: BoxFit.cover,
              ),
            )
          else
            Container(
              height: 180,
              width: double.infinity,
              decoration: BoxDecoration(
                color: AppColors.neutral,
                borderRadius: BorderRadius.circular(AppRadius.md),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: const [
                  Icon(
                    Icons.center_focus_strong_outlined,
                    size: 34,
                    color: AppColors.secondary,
                  ),
                  SizedBox(height: 10),
                  Text(
                    'Foto barangnya, kami carikan yang mirip\ndi katalog Hearts Collective.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 12, color: AppColors.secondary),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: _isSearching
                      ? null
                      : () => _pickAndSearch(ImageSource.camera),
                  icon: const Icon(Icons.photo_camera_outlined, size: 18),
                  label: const Text('Kamera', style: TextStyle(fontSize: 13)),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _isSearching
                      ? null
                      : () => _pickAndSearch(ImageSource.gallery),
                  icon: const Icon(Icons.photo_library_outlined, size: 18),
                  label: const Text('Galeri', style: TextStyle(fontSize: 13)),
                ),
              ),
            ],
          ),
          if (_matches.isNotEmpty && !_isSearching)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: TextButton.icon(
                onPressed: () => _search(_queryImage!),
                icon: const Icon(Icons.refresh_rounded, size: 16),
                label: const Text(
                  'Cari ulang dengan foto ini',
                  style: TextStyle(fontSize: 12),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildError(String message) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.neutral,
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(
              Icons.info_outline_rounded,
              size: 18,
              color: AppColors.secondary,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                message,
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.secondary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
