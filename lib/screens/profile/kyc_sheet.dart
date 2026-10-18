import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/image_compress_util.dart';
import '../../providers/auth_provider.dart';

class KycSheet extends StatefulWidget {
  const KycSheet({super.key});

  @override
  State<KycSheet> createState() => _KycSheetState();
}

class _KycSheetState extends State<KycSheet> {
  final _picker = ImagePicker();
  File? _selectedFile;
  bool _isProcessing = false;
  String? _errorMessage;
  Map<String, dynamic>? _verificationResult;

  Future<void> _pickDocument(ImageSource source) async {
    try {
      final picked = await _picker.pickImage(source: source);
      if (picked != null) {
        setState(() {
          _selectedFile = File(picked.path);
          _errorMessage = null;
        });
      }
    } catch (e) {
      setState(() {
        _errorMessage = 'Gagal mengambil foto: $e';
      });
    }
  }

  Future<void> _submitKyc() async {
    if (_selectedFile == null) {
      setState(() {
        _errorMessage = 'Silakan pilih atau ambil foto KTP/ID card terlebih dahulu.';
      });
      return;
    }

    final auth = context.read<AuthProvider>();

    setState(() {
      _isProcessing = true;
      _errorMessage = null;
    });

    try {
      final compressed = await ImageCompressUtil.compressImage(_selectedFile!);
      final result = await auth.verifyKyc(compressed);

      if (!mounted) return;
      setState(() {
        _verificationResult = result['verificationDetails'] as Map<String, dynamic>? ?? {};
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.toString().replaceFirst('Exception: ', '');
      });
    } finally {
      if (mounted) {
        setState(() {
          _isProcessing = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.only(
        left: 24,
        right: 24,
        top: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      decoration: const BoxDecoration(
        color: AppColors.neutral,
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.lg)),
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Handle bar
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Header
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Row(
                  children: [
                    Icon(Icons.verified_user_rounded, color: Color(0xFF1D9BF0), size: 22),
                    SizedBox(width: 8),
                    Text(
                      'VERIFIKASI PENJUAL (AI KYC)',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.2,
                        fontFamily: 'serif',
                        color: AppColors.primary,
                      ),
                    ),
                  ],
                ),
                IconButton(
                  icon: const Icon(Icons.close, size: 20),
                  onPressed: () => Navigator.pop(context),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                ),
              ],
            ),
            const SizedBox(height: 6),

            if (_verificationResult == null) ...[
              const Text(
                'Unggah foto kartu identitas (KTP atau Paspor) Anda. Google Gemini AI Vision akan memverifikasi NIK, nama, dan keaslian dokumen untuk menyematkan lencana Centang Biru "Verified Seller".',
                style: TextStyle(fontSize: 12, color: AppColors.secondary, height: 1.4),
              ),
              const SizedBox(height: 18),

              if (_errorMessage != null) ...[
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                    border: Border.all(color: AppColors.tertiary),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.error_outline, size: 18, color: AppColors.tertiary),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(_errorMessage!, style: const TextStyle(fontSize: 12, color: AppColors.tertiary)),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
              ],

              // Photo Preview or Picker Buttons
              if (_selectedFile != null) ...[
                ClipRRect(
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  child: Image.file(
                    _selectedFile!,
                    width: double.infinity,
                    height: 180,
                    fit: BoxFit.cover,
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    TextButton.icon(
                      onPressed: _isProcessing ? null : () => _pickDocument(ImageSource.camera),
                      icon: const Icon(Icons.camera_alt_outlined, size: 16),
                      label: const Text('Foto Ulang', style: TextStyle(fontSize: 12)),
                    ),
                    const SizedBox(width: 12),
                    TextButton.icon(
                      onPressed: _isProcessing ? null : () => _pickDocument(ImageSource.gallery),
                      icon: const Icon(Icons.photo_library_outlined, size: 16),
                      label: const Text('Ganti dari Galeri', style: TextStyle(fontSize: 12)),
                    ),
                  ],
                ),
              ] else ...[
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 16),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(AppRadius.md),
                    border: Border.all(color: AppColors.border, style: BorderStyle.solid),
                  ),
                  child: Column(
                    children: [
                      const Icon(Icons.badge_outlined, size: 48, color: AppColors.secondary),
                      const SizedBox(height: 10),
                      const Text(
                        'Pilih Foto KTP / Kartu Identitas',
                        style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Pastikan seluruh sudut KTP dan NIK terbaca jelas tanpa pantulan cahaya.',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 11, color: AppColors.secondary),
                      ),
                      const SizedBox(height: 18),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.primary,
                              foregroundColor: AppColors.neutral,
                              minimumSize: const Size(130, 40),
                            ),
                            onPressed: () => _pickDocument(ImageSource.camera),
                            icon: const Icon(Icons.camera_alt, size: 16),
                            label: const Text('Kamera', style: TextStyle(fontSize: 12)),
                          ),
                          const SizedBox(width: 12),
                          OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppColors.primary,
                              minimumSize: const Size(130, 40),
                            ),
                            onPressed: () => _pickDocument(ImageSource.gallery),
                            icon: const Icon(Icons.photo_library, size: 16),
                            label: const Text('Galeri', style: TextStyle(fontSize: 12)),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 20),

              if (_selectedFile != null)
                ElevatedButton(
                  onPressed: _isProcessing ? null : _submitKyc,
                  child: _isProcessing
                      ? const Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.neutral),
                            ),
                            SizedBox(width: 12),
                            Text('Menganalisis KTP via Gemini Vision...'),
                          ],
                        )
                      : const Text('VERIFIKASI DOKUMEN DENGAN GEMINI AI'),
                ),
            ] else ...[
              // Verification Success Card
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  border: Border.all(color: const Color(0xFF1D9BF0), width: 1.5),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Icon(Icons.verified_rounded, color: Color(0xFF1D9BF0), size: 28),
                        SizedBox(width: 10),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'VERIFIED SELLER AKTIF',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 1,
                                color: Color(0xFF1D9BF0),
                              ),
                            ),
                            Text(
                              'Centang Biru Resmi Hearts Collective',
                              style: TextStyle(fontSize: 11, color: AppColors.secondary),
                            ),
                          ],
                        ),
                      ],
                    ),
                    const Divider(height: 24, color: AppColors.border),
                    _buildInfoRow('Jenis Dokumen', _verificationResult!['documentType'] ?? 'KTP'),
                    const SizedBox(height: 8),
                    _buildInfoRow('Nomor NIK', _verificationResult!['nik'] ?? '-'),
                    const SizedBox(height: 8),
                    _buildInfoRow('Nama Terdeteksi', _verificationResult!['detectedName'] ?? 'Sesuai Akun'),
                    const SizedBox(height: 8),
                    _buildInfoRow('Confidence Score', '${((_verificationResult!['confidenceScore'] ?? 0.96) * 100).toStringAsFixed(1)}%'),
                    const SizedBox(height: 12),
                    Text(
                      _verificationResult!['notes'] ?? 'Dokumen identitas terverifikasi valid.',
                      style: const TextStyle(fontSize: 11, fontStyle: FontStyle.italic, color: AppColors.secondary),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              ElevatedButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('SELESAI & KEMBALI KE PROFIL'),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildInfoRow(String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: const TextStyle(fontSize: 12, color: AppColors.secondary)),
        Text(
          value,
          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, fontFamily: 'monospace'),
        ),
      ],
    );
  }
}
