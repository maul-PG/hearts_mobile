import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import '../../core/constants/api_constants.dart';
import '../../core/services/api_service.dart';
import '../../core/services/notification_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/image_compress_util.dart';
import '../../core/utils/time_converter.dart';
import '../../providers/catalog_provider.dart';

class SellProductScreen extends StatefulWidget {
  const SellProductScreen({super.key});

  @override
  State<SellProductScreen> createState() => _SellProductScreenState();
}

class _SellProductScreenState extends State<SellProductScreen> {
  final _picker = ImagePicker();
  File? _selectedImage;
  bool _isCompressing = false;
  bool _isAiGenerating = false;
  bool _isSubmitting = false;

  final _titleController = TextEditingController();
  final _brandController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _priceController = TextEditingController();

  String _selectedCategory = 'Tops';
  String _selectedSize = 'M';
  String _selectedCondition = 'Used - Very Good';
  List<String> _styleTags = ['Vintage', 'Curated'];

  bool _isTimedDrop = false;
  DateTime? _dropTimeUtc;

  final List<String> _categories = ['Tops', 'Outerwear', 'Pants', 'Footwear', 'Archive'];
  final List<String> _sizes = ['S', 'M', 'L', 'XL'];
  final List<String> _conditions = [
    'Mint 99%',
    'Like New',
    'Used - Very Good',
    'Used - Good',
    'Distressed Authentic',
    'Museum Grade',
  ];

  @override
  void dispose() {
    _titleController.dispose();
    _brandController.dispose();
    _descriptionController.dispose();
    _priceController.dispose();
    super.dispose();
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      final picked = await _picker.pickImage(source: source);
      if (picked != null) {
        setState(() {
          _isCompressing = true;
        });

        final rawFile = File(picked.path);
        final compressed = await ImageCompressUtil.compressImage(rawFile);

        setState(() {
          _selectedImage = compressed;
          _isCompressing = false;
        });
      }
    } catch (e) {
      setState(() {
        _isCompressing = false;
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal memilih gambar: $e')),
        );
      }
    }
  }

  Future<void> _generateWithAi() async {
    final title = _titleController.text.trim();
    if (title.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Mohon isi Judul Barang terlebih dahulu untuk acuan AI')),
      );
      return;
    }

    setState(() {
      _isAiGenerating = true;
    });

    try {
      final response = await ApiService.post(
        ApiConstants.aiGenerateListing,
        body: {
          'title': title,
          'category': _selectedCategory,
          'size': _selectedSize,
          'conditionRating': _selectedCondition,
          'brand': _brandController.text.trim().isNotEmpty ? _brandController.text.trim() : null,
        },
      ) as Map<String, dynamic>?;

      if (response != null) {
        setState(() {
          if (response['description'] != null) {
            _descriptionController.text = response['description'];
          }
          if (response['suggestedPriceIdr'] != null) {
            _priceController.text = response['suggestedPriceIdr'].toString();
          }
          if (response['styleTags'] != null) {
            _styleTags = (response['styleTags'] as List).map((e) => e.toString()).toList();
          }
        });

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              backgroundColor: AppColors.statusSuccess,
              content: Text('✨ AI Gemini berhasil membuat deskripsi, taksiran harga, dan style tags!'),
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('AI Generator error: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isAiGenerating = false;
        });
      }
    }
  }

  Future<void> _pickDropTime() async {
    final now = DateTime.now();
    final pickedDate = await showDatePicker(
      context: context,
      initialDate: now,
      firstDate: now,
      lastDate: now.add(const Duration(days: 30)),
    );

    if (pickedDate != null && mounted) {
      final pickedTime = await showTimePicker(
        context: context,
        initialTime: TimeOfDay.fromDateTime(now.add(const Duration(minutes: 30))),
      );

      if (pickedTime != null) {
        final localDateTime = DateTime(
          pickedDate.year,
          pickedDate.month,
          pickedDate.day,
          pickedTime.hour,
          pickedTime.minute,
        );
        setState(() {
          _dropTimeUtc = localDateTime.toUtc();
        });
      }
    }
  }

  Future<void> _submitListing() async {
    final title = _titleController.text.trim();
    final description = _descriptionController.text.trim();
    final priceStr = _priceController.text.trim();

    if (title.isEmpty || description.isEmpty || priceStr.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Judul, deskripsi, dan harga wajib diisi.')),
      );
      return;
    }

    if (_selectedImage == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Wajib memilih foto produk untuk verifikasi kondisi.')),
      );
      return;
    }

    final double? price = double.tryParse(priceStr);
    if (price == null || price <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Nominal harga tidak valid.')),
      );
      return;
    }

    setState(() {
      _isSubmitting = true;
    });

    try {
      final fields = <String, String>{
        'title': title,
        'description': description,
        'category': _selectedCategory,
        'size': _selectedSize,
        'conditionRating': _selectedCondition,
        'priceIdr': price.toString(),
        'styleTags': jsonEncode(_styleTags),
        'isTimedDrop': _isTimedDrop.toString(),
        if (_isTimedDrop && _dropTimeUtc != null)
          'dropTimeUtc': _dropTimeUtc!.toIso8601String(),
      };

      await ApiService.postMultipart(
        ApiConstants.products,
        fields: fields,
        fileFieldName: 'image',
        file: _selectedImage,
      );

      // Instant notification on Genesis Block creation (FR-29, FR-36)
      await NotificationService.showInstantNotification(
        title: '💎 Genesis Block #0 Dicetak!',
        body: 'Produk "$title" berhasil ditayangkan dengan paspor blockchain keaslian SHA-256.',
      );

      // Refresh catalog in background
      if (mounted) {
        context.read<CatalogProvider>().loadCatalog();
      }

      // Reset form
      setState(() {
        _selectedImage = null;
        _titleController.clear();
        _brandController.clear();
        _descriptionController.clear();
        _priceController.clear();
        _isTimedDrop = false;
        _dropTimeUtc = null;
      });

      if (mounted) {
        showDialog(
          context: context,
          builder: (_) => AlertDialog(
            backgroundColor: AppColors.neutral,
            title: const Text('Produk Berhasil Ditayangkan!'),
            content: const Text(
              'Barang preloved Anda kini aktif di katalog. Sertifikat Genesis Block #0 SHA-256 telah terpasang pada Digital Garment Passport.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('OK', style: TextStyle(color: AppColors.primary, fontWeight: FontWeight.w700)),
              ),
            ],
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal publikasi barang: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final tzPreview = _dropTimeUtc != null ? TimeConverter.formatIn4Timezones(_dropTimeUtc!) : {};

    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        title: const Text('JUAL BARANG PRELOVED'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 1. Photo Picker Section (FR-11)
            const Text(
              'FOTO BARANG (OTENTIKASI KONDISI)',
              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 1.5, color: AppColors.secondary),
            ),
            const SizedBox(height: 8),
            GestureDetector(
              onTap: () {
                showModalBottomSheet(
                  context: context,
                  backgroundColor: AppColors.neutral,
                  builder: (ctx) => SafeArea(
                    child: Wrap(
                      children: [
                        ListTile(
                          leading: const Icon(Icons.camera_alt_outlined),
                          title: const Text('Ambil dari Kamera'),
                          onTap: () {
                            Navigator.pop(ctx);
                            _pickImage(ImageSource.camera);
                          },
                        ),
                        ListTile(
                          leading: const Icon(Icons.photo_library_outlined),
                          title: const Text('Pilih dari Galeri'),
                          onTap: () {
                            Navigator.pop(ctx);
                            _pickImage(ImageSource.gallery);
                          },
                        ),
                      ],
                    ),
                  ),
                );
              },
              child: Container(
                height: 180,
                width: double.infinity,
                decoration: BoxDecoration(
                  color: AppColors.neutral,
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  border: Border.all(color: AppColors.border),
                ),
                child: _isCompressing
                    ? const Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            CircularProgressIndicator(strokeWidth: 2, color: AppColors.primary),
                            SizedBox(height: 10),
                            Text('Mengompresi gambar (≤ 500 KB)...', style: TextStyle(fontSize: 12, color: AppColors.secondary)),
                          ],
                        ),
                      )
                    : _selectedImage != null
                        ? ClipRRect(
                            borderRadius: BorderRadius.circular(AppRadius.md),
                            child: Image.file(_selectedImage!, fit: BoxFit.cover, width: double.infinity),
                          )
                        : const Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.add_a_photo_outlined, size: 36, color: AppColors.secondary),
                              SizedBox(height: 8),
                              Text('Sentuh untuk Unggah Foto Produk', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                              Text('Kamera / Galeri • Otomatis dikompresi ≤ 500 KB', style: TextStyle(fontSize: 11, color: AppColors.secondary)),
                            ],
                          ),
              ),
            ),
            const SizedBox(height: 20),

            // 2. Title & Brand
            TextField(
              controller: _titleController,
              decoration: const InputDecoration(
                labelText: 'Judul Barang',
                hintText: 'Contoh: Vintage 1996 Nirvana Tour Tee',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _brandController,
              decoration: const InputDecoration(
                labelText: 'Brand / Label (Opsional)',
                hintText: 'Contoh: Helmut Lang, Maison Margiela, Stussy',
              ),
            ),
            const SizedBox(height: 16),

            // 3. Category & Size Dropdowns
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<String>(
                    initialValue: _selectedCategory,
                    decoration: const InputDecoration(labelText: 'Kategori'),
                    items: _categories.map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(),
                    onChanged: (val) => setState(() => _selectedCategory = val!),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: DropdownButtonFormField<String>(
                    initialValue: _selectedSize,
                    decoration: const InputDecoration(labelText: 'Ukuran'),
                    items: _sizes.map((s) => DropdownMenuItem(value: s, child: Text(s))).toList(),
                    onChanged: (val) => setState(() => _selectedSize = val!),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // Condition Rating
            DropdownButtonFormField<String>(
              initialValue: _selectedCondition,
              decoration: const InputDecoration(labelText: 'Kondisi Pakaian'),
              items: _conditions.map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(),
              onChanged: (val) => setState(() => _selectedCondition = val!),
            ),
            const SizedBox(height: 16),

            // 4. AI Generator Banner & Trigger (FR-27)
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.muted,
                borderRadius: BorderRadius.circular(AppRadius.md),
                border: Border.all(color: AppColors.border),
              ),
              child: Row(
                children: [
                  const Icon(Icons.auto_awesome, color: AppColors.primary, size: 24),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('AI Smart Listing Generator', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                        Text('Buat deskripsi kurasi, style tags, dan rekomendasi harga dalam 1 detik dengan Gemini AI.', style: TextStyle(fontSize: 11, color: AppColors.secondary)),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      minimumSize: const Size(88, 38),
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                    ),
                    onPressed: _isAiGenerating ? null : _generateWithAi,
                    child: _isAiGenerating
                        ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 1.5, color: AppColors.neutral))
                        : const Text('✨ Buat AI', style: TextStyle(fontSize: 12)),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Description
            TextField(
              controller: _descriptionController,
              maxLines: 4,
              decoration: const InputDecoration(
                labelText: 'Deskripsi Kurasi',
                alignLabelWithHint: true,
              ),
            ),
            const SizedBox(height: 12),

            // Price IDR
            TextField(
              controller: _priceController,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Harga Jual (IDR)',
                prefixText: 'Rp ',
              ),
            ),
            const SizedBox(height: 12),

            // Style Tags
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: _styleTags.map((t) {
                return Chip(
                  backgroundColor: AppColors.neutral,
                  label: Text('#$t', style: const TextStyle(fontSize: 11)),
                );
              }).toList(),
            ),
            const SizedBox(height: 20),

            // 5. Timed Vintage Drop Switch & Timezone Preview (FR-10, FR-21)
            Container(
              decoration: BoxDecoration(
                color: AppColors.neutral,
                borderRadius: BorderRadius.circular(AppRadius.md),
                border: Border.all(color: AppColors.border),
              ),
              child: SwitchListTile(
                title: const Text('Jadikan Exclusive Timed Vintage Drop', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                subtitle: const Text('Rilis serentak di waktu tertentu dengan hitung mundur 4 zona waktu.', style: TextStyle(fontSize: 11, color: AppColors.secondary)),
                value: _isTimedDrop,
                activeThumbColor: AppColors.primary,
                onChanged: (val) {
                  setState(() {
                    _isTimedDrop = val;
                    if (val && _dropTimeUtc == null) {
                      _dropTimeUtc = DateTime.now().toUtc().add(const Duration(hours: 1));
                    }
                  });
                },
              ),
            ),

            if (_isTimedDrop) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  border: Border.all(color: AppColors.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('Waktu Rilis:', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                        TextButton.icon(
                          onPressed: _pickDropTime,
                          icon: const Icon(Icons.event, size: 14),
                          label: const Text('Ubah Waktu Rilis', style: TextStyle(fontSize: 11)),
                        ),
                      ],
                    ),
                    const Divider(height: 10, color: AppColors.border),
                    Text(
                      '${tzPreview['WIB'] ?? ''} • ${tzPreview['WITA'] ?? ''} • ${tzPreview['WIT'] ?? ''} • ${tzPreview['London'] ?? ''}',
                      style: const TextStyle(fontSize: 11, fontFamily: 'monospace', fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 28),

            // Submit Button
            ElevatedButton(
              onPressed: _isSubmitting ? null : _submitListing,
              child: _isSubmitting
                  ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.neutral))
                  : const Text('TAYANGKAN & CETAK BLOCK #0 SHA-256'),
            ),
            const SizedBox(height: 32),
          ],
        ),
      ),
    );
  }
}
