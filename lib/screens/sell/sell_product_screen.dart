import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../core/constants/api_constants.dart';
import '../../core/constants/catalog_categories.dart';
import '../../core/constants/product_sizes.dart';
import '../../core/services/api_service.dart';
import '../../core/services/notification_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/image_compress_util.dart';
import '../../providers/catalog_provider.dart';

class SellProductScreen extends StatefulWidget {
  const SellProductScreen({super.key});

  @override
  State<SellProductScreen> createState() => _SellProductScreenState();
}

class _SellProductScreenState extends State<SellProductScreen> {
  final _picker = ImagePicker();
  final List<File> _selectedImages = [];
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

  bool _isAuctionMode = false;
  final _proposedStartPriceController = TextEditingController();

  final List<String> _categories = kCatalogCategories
      .where((category) => category.value != 'All')
      .map((category) => category.value)
      .toList();
  List<String> get _availableSizes => sizeOptionsForCategory(_selectedCategory);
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
    _proposedStartPriceController.dispose();
    super.dispose();
  }

  void _selectCategory(String? value) {
    if (value == null) return;
    setState(() {
      _selectedCategory = value;
      _selectedSize = defaultSizeForCategory(value);
    });
  }

  Future<void> _pickImages(ImageSource source) async {
    final remainingSlots = 5 - _selectedImages.length;
    if (remainingSlots <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Maksimal 5 foto produk yang diperbolehkan.'),
        ),
      );
      return;
    }

    try {
      if (source == ImageSource.gallery) {
        final pickedFiles = await _picker.pickMultiImage(limit: remainingSlots);
        if (pickedFiles.isNotEmpty) {
          setState(() {
            _isCompressing = true;
          });
          final filesToCompress = pickedFiles.take(remainingSlots);
          for (final xFile in filesToCompress) {
            final compressed = await ImageCompressUtil.compressImage(
              File(xFile.path),
            );
            if (_selectedImages.length < 5) {
              _selectedImages.add(compressed);
            }
          }
          setState(() {
            _isCompressing = false;
          });
        }
      } else {
        final picked = await _picker.pickImage(source: source);
        if (picked != null) {
          setState(() {
            _isCompressing = true;
          });
          final compressed = await ImageCompressUtil.compressImage(
            File(picked.path),
          );
          if (_selectedImages.length < 5) {
            _selectedImages.add(compressed);
          }
          setState(() {
            _isCompressing = false;
          });
        }
      }
    } catch (e) {
      setState(() {
        _isCompressing = false;
      });
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Gagal memilih gambar: $e')));
      }
    }
  }

  void _removeImageAt(int index) {
    if (index >= 0 && index < _selectedImages.length) {
      setState(() {
        _selectedImages.removeAt(index);
      });
    }
  }

  void _showImageSourcePicker() {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.neutral,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.lg)),
      ),
      builder: (ctx) => SafeArea(
        child: Material(
          type: MaterialType.transparency,
          child: Wrap(
            children: [
              ListTile(
                leading: const Icon(Icons.camera_alt_outlined),
                title: const Text('Ambil dari Kamera'),
                onTap: () {
                  Navigator.pop(ctx);
                  _pickImages(ImageSource.camera);
                },
              ),
              ListTile(
                leading: const Icon(Icons.photo_library_outlined),
                title: const Text('Pilih dari Galeri'),
                onTap: () {
                  Navigator.pop(ctx);
                  _pickImages(ImageSource.gallery);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _generateWithAi() async {
    final title = _titleController.text.trim();
    if (title.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Mohon isi Judul Barang terlebih dahulu untuk acuan AI',
          ),
        ),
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
          'brand': _brandController.text.trim().isNotEmpty
              ? _brandController.text.trim()
              : null,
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
            _styleTags = (response['styleTags'] as List)
                .map((e) => e.toString())
                .toList();
          }
        });

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              backgroundColor: AppColors.statusSuccess,
              content: Text(
                '✨ AI Gemini berhasil membuat deskripsi, taksiran harga, dan style tags!',
              ),
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('AI Generator error: $e')));
      }
    } finally {
      if (mounted) {
        setState(() {
          _isAiGenerating = false;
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
        const SnackBar(
          content: Text('Judul, deskripsi, dan harga wajib diisi.'),
        ),
      );
      return;
    }

    if (_selectedImages.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Wajib memilih foto produk untuk verifikasi kondisi.'),
        ),
      );
      return;
    }

    if (!isValidSizeForCategory(_selectedCategory, _selectedSize)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Ukuran tidak valid untuk kategori yang dipilih.'),
        ),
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

    if (_isAuctionMode) {
      final proposed = double.tryParse(
        _proposedStartPriceController.text.replaceAll(RegExp(r'[^0-9]'), ''),
      );
      if (proposed == null || proposed <= 0) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Harga awal lelang yang diusulkan wajib diisi.'),
          ),
        );
        return;
      }
    }

    setState(() {
      _isSubmitting = true;
    });
    final isAuctionMode = _isAuctionMode;

    try {
      final fields = <String, String>{
        'title': title,
        'description': description,
        'category': _selectedCategory,
        'size': _selectedSize,
        'conditionRating': _selectedCondition,
        'priceIdr': price.toString(),
        'styleTags': jsonEncode(_styleTags),
        'isTimedDrop': 'false',
        'saleMode': isAuctionMode ? 'AUCTION' : 'DIRECT',
        if (isAuctionMode)
          'proposedStartPrice': _proposedStartPriceController.text.replaceAll(
            RegExp(r'[^0-9]'),
            '',
          ),
        if (isAuctionMode) 'sellerNote': 'Pengajuan lelang dari penjual.',
      };

      await ApiService.postMultipart(
        ApiConstants.products,
        fields: fields,
        filesFieldName: 'images',
        files: _selectedImages,
      );

      // Instant notification on Genesis Block creation (FR-29, FR-36)
      await NotificationService.showInstantNotification(
        title: isAuctionMode
            ? '💎 Produk masuk antrean lelang'
            : '💎 Genesis Block #0 Dicetak!',
        body: isAuctionMode
            ? 'Produk "$title" menunggu review admin dan belum tampil di katalog.'
            : 'Produk "$title" berhasil ditayangkan dengan paspor blockchain keaslian SHA-256.',
      );

      // Refresh catalog in background
      if (mounted) {
        context.read<CatalogProvider>().loadCatalog();
      }

      // Reset form
      setState(() {
        _selectedImages.clear();
        _titleController.clear();
        _brandController.clear();
        _descriptionController.clear();
        _priceController.clear();
        _isAuctionMode = false;
        _proposedStartPriceController.clear();
      });

      if (mounted) {
        showDialog(
          context: context,
          builder: (_) => AlertDialog(
            backgroundColor: AppColors.neutral,
            title: Text(
              isAuctionMode
                  ? 'Pengajuan Lelang Terkirim'
                  : 'Produk Berhasil Ditayangkan!',
            ),
            content: Text(
              isAuctionMode
                  ? 'Barang masuk antrean review admin dan tidak tampil di katalog sebelum disetujui.'
                  : 'Barang preloved Anda kini aktif di katalog. Sertifikat Genesis Block #0 SHA-256 terpasang pada Digital Garment Passport.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text(
                  'OK',
                  style: TextStyle(
                    color: AppColors.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Gagal publikasi barang: $e')));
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
    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(title: const Text('Jual Barang Preloved')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 1. Photo Picker Section (FR-11, FR-61)
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'FOTO BARANG (OTENTIKASI KONDISI)',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.5,
                    color: AppColors.secondary,
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.neutral,
                    borderRadius: BorderRadius.circular(AppRadius.full),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Text(
                    '${_selectedImages.length}/5 Foto',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: AppColors.primary,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            const Text(
              'Unggah hingga 5 foto (Depan, Belakang, Wash-tag, Detail/Minus) untuk memaksimalkan daya tarik.',
              style: TextStyle(fontSize: 11, color: AppColors.secondary),
            ),
            const SizedBox(height: 10),
            if (_isCompressing)
              Container(
                height: 160,
                width: double.infinity,
                decoration: BoxDecoration(
                  color: AppColors.neutral,
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  border: Border.all(color: AppColors.border),
                ),
                child: const Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      CircularProgressIndicator(
                        strokeWidth: 2,
                        color: AppColors.primary,
                      ),
                      SizedBox(height: 10),
                      Text(
                        'Mengompresi gambar (≤ 500 KB)...',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.secondary,
                        ),
                      ),
                    ],
                  ),
                ),
              )
            else if (_selectedImages.isEmpty)
              GestureDetector(
                onTap: _showImageSourcePicker,
                child: Container(
                  height: 160,
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: AppColors.neutral,
                    borderRadius: BorderRadius.circular(AppRadius.md),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: const Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.add_a_photo_outlined,
                        size: 36,
                        color: AppColors.secondary,
                      ),
                      SizedBox(height: 8),
                      Text(
                        'Sentuh untuk Unggah Foto Produk (Maks 5 Foto)',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        'Kamera / Galeri • Otomatis dikompresi ≤ 500 KB',
                        style: TextStyle(
                          fontSize: 11,
                          color: AppColors.secondary,
                        ),
                      ),
                    ],
                  ),
                ),
              )
            else
              SizedBox(
                height: 160,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount:
                      _selectedImages.length +
                      (_selectedImages.length < 5 ? 1 : 0),
                  separatorBuilder: (_, _) => const SizedBox(width: 10),
                  itemBuilder: (context, index) {
                    if (index == _selectedImages.length) {
                      return GestureDetector(
                        onTap: _showImageSourcePicker,
                        child: Container(
                          width: 115,
                          decoration: BoxDecoration(
                            color: AppColors.neutral,
                            borderRadius: BorderRadius.circular(AppRadius.md),
                            border: Border.all(color: AppColors.border),
                          ),
                          child: const Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.add_photo_alternate_outlined,
                                size: 28,
                                color: AppColors.secondary,
                              ),
                              SizedBox(height: 6),
                              Text(
                                '+ Tambah Foto',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              Text(
                                'Maks 5',
                                style: TextStyle(
                                  fontSize: 10,
                                  color: AppColors.secondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }

                    final file = _selectedImages[index];
                    final labels = [
                      '1. Depan',
                      '2. Belakang',
                      '3. Wash-tag',
                      '4. Minus/Detail',
                      '5. Detail',
                    ];
                    final label = index < labels.length
                        ? labels[index]
                        : 'Foto ${index + 1}';

                    return Stack(
                      children: [
                        Container(
                          width: 115,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(AppRadius.md),
                            border: Border.all(
                              color: index == 0
                                  ? AppColors.primary
                                  : AppColors.border,
                              width: index == 0 ? 2 : 1,
                            ),
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(AppRadius.md),
                            child: Image.file(
                              file,
                              fit: BoxFit.cover,
                              width: 115,
                              height: 160,
                            ),
                          ),
                        ),
                        Positioned(
                          left: 4,
                          bottom: 4,
                          right: 4,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 4,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.75),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              label,
                              textAlign: TextAlign.center,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 9,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                        Positioned(
                          top: 4,
                          right: 4,
                          child: GestureDetector(
                            onTap: () => _removeImageAt(index),
                            child: Container(
                              padding: const EdgeInsets.all(3),
                              decoration: const BoxDecoration(
                                color: Colors.black87,
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.close,
                                size: 14,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                      ],
                    );
                  },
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
                    items: _categories
                        .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                        .toList(),
                    onChanged: _selectCategory,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: DropdownButtonFormField<String>(
                    key: ValueKey('sell_size_$_selectedCategory'),
                    initialValue: _selectedSize,
                    decoration: const InputDecoration(labelText: 'Ukuran'),
                    items: _availableSizes
                        .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                        .toList(),
                    onChanged: _availableSizes.length > 1
                        ? (val) => setState(() => _selectedSize = val!)
                        : null,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // Condition Rating
            DropdownButtonFormField<String>(
              initialValue: _selectedCondition,
              decoration: const InputDecoration(labelText: 'Kondisi Pakaian'),
              items: _conditions
                  .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                  .toList(),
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
                  const Icon(
                    Icons.auto_awesome,
                    color: AppColors.primary,
                    size: 24,
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'AI Smart Listing Generator',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          'Buat deskripsi kurasi, style tags, dan rekomendasi harga dalam 1 detik dengan Gemini AI.',
                          style: TextStyle(
                            fontSize: 11,
                            color: AppColors.secondary,
                          ),
                        ),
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
                        ? const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(
                              strokeWidth: 1.5,
                              color: AppColors.neutral,
                            ),
                          )
                        : const Text(
                            '✨ Buat AI',
                            style: TextStyle(fontSize: 12),
                          ),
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
              decoration: InputDecoration(
                labelText: _isAuctionMode
                    ? 'Harga katalog jika lelang gagal (IDR)'
                    : 'Harga Jual (IDR)',
                prefixText: 'Rp ',
                helperText: _isAuctionMode
                    ? 'Produk otomatis kembali ke katalog dengan harga ini jika lelang kedaluwarsa.'
                    : null,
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

            // 5. Metode Penjualan (Jual Langsung vs Lelang Timed Drop)
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.neutral,
                borderRadius: BorderRadius.circular(AppRadius.md),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Metode Penjualan',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: InkWell(
                          onTap: () => setState(() => _isAuctionMode = false),
                          borderRadius: BorderRadius.circular(AppRadius.sm),
                          child: Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: !_isAuctionMode
                                  ? AppColors.primary
                                  : AppColors.surface,
                              borderRadius: BorderRadius.circular(AppRadius.sm),
                              border: Border.all(
                                color: !_isAuctionMode
                                    ? AppColors.primary
                                    : AppColors.border,
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Jual Langsung',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: !_isAuctionMode
                                        ? AppColors.neutral
                                        : AppColors.primary,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Fixed Price',
                                  style: TextStyle(
                                    fontSize: 10,
                                    color: !_isAuctionMode
                                        ? AppColors.neutral.withValues(
                                            alpha: 0.8,
                                          )
                                        : AppColors.secondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: InkWell(
                          onTap: () {
                            setState(() {
                              _isAuctionMode = true;
                              if (_proposedStartPriceController.text.isEmpty) {
                                _proposedStartPriceController.text =
                                    _priceController.text.trim();
                              }
                            });
                          },
                          borderRadius: BorderRadius.circular(AppRadius.sm),
                          child: Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: _isAuctionMode
                                  ? AppColors.primary
                                  : AppColors.surface,
                              borderRadius: BorderRadius.circular(AppRadius.sm),
                              border: Border.all(
                                color: _isAuctionMode
                                    ? AppColors.primary
                                    : AppColors.border,
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Ajukan Lelang',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: _isAuctionMode
                                        ? AppColors.neutral
                                        : AppColors.primary,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Timed Drop',
                                  style: TextStyle(
                                    fontSize: 10,
                                    color: _isAuctionMode
                                        ? AppColors.neutral.withValues(
                                            alpha: 0.8,
                                          )
                                        : AppColors.secondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (_isAuctionMode) ...[
                    const SizedBox(height: 12),
                    TextField(
                      controller: _proposedStartPriceController,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Usulan Harga Awal Lelang (IDR)',
                        prefixText: 'Rp ',
                        helperText:
                            'Harga final akan disetujui admin saat approval.',
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 28),

            // Submit Button
            ElevatedButton(
              onPressed: _isSubmitting ? null : _submitListing,
              child: _isSubmitting
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: AppColors.neutral,
                      ),
                    )
                  : const Text('TAYANGKAN & CETAK BLOCK #0 SHA-256'),
            ),
            const SizedBox(height: 32),
          ],
        ),
      ),
    );
  }
}
