import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/constants/api_constants.dart';
import '../../core/services/api_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/image_compress_util.dart';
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
      ) as Map<String, dynamic>?;

      if (!mounted) return;

      final matches = (response?['matches'] as List? ?? const [])
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList();

      setState(() {
        _matches = matches;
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
              child: Center(child: CircularProgressIndicator()),
            ),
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
                style: const TextStyle(fontSize: 12, color: AppColors.secondary),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
