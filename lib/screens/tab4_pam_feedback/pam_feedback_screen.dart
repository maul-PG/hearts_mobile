import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';
import '../../core/constants/api_constants.dart';
import '../../core/services/api_service.dart';
import '../../core/services/hive_service.dart';
import '../../core/services/sync_service.dart';
import '../../core/theme/app_theme.dart';
import 'feedback_edit_dialog.dart';

class PamFeedbackScreen extends StatefulWidget {
  const PamFeedbackScreen({super.key});

  @override
  State<PamFeedbackScreen> createState() => _PamFeedbackScreenState();
}

class _PamFeedbackScreenState extends State<PamFeedbackScreen> {
  final _nameController = TextEditingController();
  final _nimController = TextEditingController();
  final _impressionController = TextEditingController();
  final _suggestionController = TextEditingController();
  int _rating = 5;

  List<Map<String, dynamic>> _feedbacks = [];
  bool _isSyncing = false;

  @override
  void initState() {
    super.initState();
    _loadFeedbacks();
    _fetchServerFeedbacks();
  }

  void _loadFeedbacks() {
    setState(() {
      _feedbacks = HiveService.getOfflinePamFeedbacks();
    });
  }

  Future<void> _fetchServerFeedbacks() async {
    try {
      final res = await ApiService.get(ApiConstants.pamFeedback) as Map<String, dynamic>?;
      if (res != null && res['feedbacks'] != null) {
        final serverList = (res['feedbacks'] as List)
            .map((e) => Map<String, dynamic>.from(e as Map))
            .toList();

        // Merge with local Hive store
        await HiveService.saveOfflinePamFeedbacks(serverList);
        if (mounted) {
          setState(() {
            _feedbacks = serverList;
          });
        }
      }
    } catch (_) {
      // Offline fallback: retain local Hive feedbacks
    }
  }

  Future<void> _saveFeedback() async {
    final name = _nameController.text.trim();
    final nim = _nimController.text.trim();
    final impression = _impressionController.text.trim();
    final suggestion = _suggestionController.text.trim();

    if (name.isEmpty || nim.isEmpty || impression.isEmpty || suggestion.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Seluruh field form evaluasi wajib diisi.')),
      );
      return;
    }

    final newItem = {
      'clientId': const Uuid().v4(),
      'studentName': name,
      'studentNim': nim,
      'impressionText': impression,
      'suggestionText': suggestion,
      'rating': _rating,
      'updatedAt': DateTime.now().toUtc().toIso8601String(),
    };

    final currentList = HiveService.getOfflinePamFeedbacks();
    currentList.insert(0, newItem);
    await HiveService.saveOfflinePamFeedbacks(currentList);

    _impressionController.clear();
    _suggestionController.clear();
    _loadFeedbacks();

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        backgroundColor: AppColors.statusSuccess,
        content: Text('Kesan & saran berhasil disimpan di database Hive lokal!'),
      ),
    );

    // Attempt instant background sync to PostgreSQL (FR-39)
    SyncService.syncPamFeedbacks().then((count) {
      if (mounted && count > 0) {
        _fetchServerFeedbacks();
      }
    });
  }

  Future<void> _manualSync() async {
    setState(() => _isSyncing = true);
    try {
      final synced = await SyncService.syncPamFeedbacks();
      await _fetchServerFeedbacks();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppColors.statusSuccess,
            content: Text('Sinkronisasi selesai! $synced entri disinkronkan ke PostgreSQL.'),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Sinkronisasi gagal: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isSyncing = false);
    }
  }

  void _editFeedback(Map<String, dynamic> feedback) {
    showDialog(
      context: context,
      builder: (_) => FeedbackEditDialog(
        feedback: feedback,
        onSave: (updated) async {
          final list = HiveService.getOfflinePamFeedbacks();
          final idx = list.indexWhere((e) => e['clientId'] == updated['clientId']);
          if (idx != -1) {
            list[idx] = updated;
          } else {
            list.insert(0, updated);
          }
          await HiveService.saveOfflinePamFeedbacks(list);
          _loadFeedbacks();
          SyncService.syncPamFeedbacks().then((_) => _fetchServerFeedbacks());
        },
      ),
    );
  }

  void _deleteFeedback(String clientId) async {
    final list = HiveService.getOfflinePamFeedbacks();
    list.removeWhere((e) => e['clientId'] == clientId);
    await HiveService.saveOfflinePamFeedbacks(list);
    _loadFeedbacks();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Catatan feedback dihapus dari penyimpanan lokal Hive.')),
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _nimController.dispose();
    _impressionController.dispose();
    _suggestionController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('SARAN & KESAN PAM', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, letterSpacing: 2)),
            Text('Evaluasi Mata Kuliah Pemrograman Aplikasi Mobile', style: TextStyle(fontSize: 10, color: AppColors.secondary)),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Sinkronkan ke PostgreSQL',
            icon: _isSyncing
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.sync_rounded),
            onPressed: _isSyncing ? null : _manualSync,
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 1. Group & Project Identity Card
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: AppColors.neutral,
                borderRadius: BorderRadius.circular(AppRadius.md),
                border: Border.all(color: AppColors.border),
              ),
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.school_outlined, size: 20, color: AppColors.primary),
                      SizedBox(width: 8),
                      Text(
                        'HEARTS COLLECTIVE • PROYEK AKHIR PAM',
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 1.5, fontFamily: 'serif'),
                      ),
                    ],
                  ),
                  SizedBox(height: 8),
                  Text(
                    'Marketplace C2C Preloved Fashion dengan enkripsi Hive AES-256 (Offline-First), Blockchain Digital Garment Passport, Escrow In-App, Sensor Hardware (Accelerometer & Gyroscope), LBS Map, dan Gemini AI Stylist.',
                    style: TextStyle(fontSize: 12, color: AppColors.secondary, height: 1.4),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // 2. Input Feedback Form (FR-39)
            const Text(
              'FORMULIR EVALUASI MAHASISWA',
              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 1.5, color: AppColors.secondary),
            ),
            const SizedBox(height: 10),

            Container(
              padding: const EdgeInsets.all(18),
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
                      Expanded(
                        flex: 3,
                        child: TextField(
                          controller: _nameController,
                          decoration: const InputDecoration(labelText: 'Nama Lengkap'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        flex: 2,
                        child: TextField(
                          controller: _nimController,
                          decoration: const InputDecoration(labelText: 'NIM'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _impressionController,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: 'Kesan Terhadap Mata Kuliah PAM',
                      hintText: 'Tulis kesan Anda selama mengikuti perkuliahan...',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _suggestionController,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: 'Saran untuk Perkuliahan Mendatang',
                      hintText: 'Tulis saran membangun untuk materi atau dosen...',
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      const Text('Rating:', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                      const SizedBox(width: 10),
                      ...List.generate(5, (index) {
                        final star = index + 1;
                        return GestureDetector(
                          onTap: () => setState(() => _rating = star),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 2),
                            child: Icon(
                              star <= _rating ? Icons.star_rounded : Icons.star_border_rounded,
                              color: Colors.amber,
                              size: 26,
                            ),
                          ),
                        );
                      }),
                    ],
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton.icon(
                    onPressed: _saveFeedback,
                    icon: const Icon(Icons.send_rounded, size: 16),
                    label: const Text('Simpan ke Hive & Sinkronkan', style: TextStyle(fontSize: 12)),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),

            // 3. Feedback History List
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'DAFTAR EVALUASI TERSIMPAN (${_feedbacks.length})',
                  style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 1.5, color: AppColors.secondary),
                ),
                TextButton(
                  onPressed: _fetchServerFeedbacks,
                  child: const Text('Perbarui Data', style: TextStyle(fontSize: 11)),
                ),
              ],
            ),
            const SizedBox(height: 6),

            if (_feedbacks.isEmpty)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: AppColors.neutral,
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  border: Border.all(color: AppColors.border),
                ),
                child: const Center(
                  child: Text('Belum ada evaluasi yang tercatat. Silakan isi form di atas.', style: TextStyle(fontSize: 12, color: AppColors.secondary)),
                ),
              )
            else
              ListView.separated(
                physics: const NeverScrollableScrollPhysics(),
                shrinkWrap: true,
                itemCount: _feedbacks.length,
                separatorBuilder: (_, _) => const SizedBox(height: 12),
                itemBuilder: (context, index) {
                  final fb = _feedbacks[index];
                  final String clientId = fb['clientId'] ?? '';
                  final String name = fb['studentName'] ?? '-';
                  final String nim = fb['studentNim'] ?? '-';
                  final String impression = fb['impressionText'] ?? '-';
                  final String suggestion = fb['suggestionText'] ?? '-';
                  final int rating = fb['rating'] ?? 5;
                  final String date = fb['updatedAt'] != null
                      ? fb['updatedAt'].toString().substring(0, 10)
                      : '';

                  return Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: AppColors.neutral,
                      borderRadius: BorderRadius.circular(AppRadius.md),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              children: [
                                Text(name, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                                const SizedBox(width: 6),
                                Text('($nim)', style: const TextStyle(fontSize: 12, color: AppColors.secondary)),
                              ],
                            ),
                            Row(
                              children: List.generate(5, (sIdx) {
                                return Icon(
                                  sIdx < rating ? Icons.star_rounded : Icons.star_border_rounded,
                                  color: Colors.amber,
                                  size: 16,
                                );
                              }),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text('Kesan: "$impression"', style: const TextStyle(fontSize: 12, height: 1.35, color: AppColors.primary)),
                        const SizedBox(height: 4),
                        Text('Saran: "$suggestion"', style: const TextStyle(fontSize: 12, height: 1.35, color: AppColors.secondary)),
                        const Divider(height: 16, color: AppColors.border),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(date, style: const TextStyle(fontSize: 10, color: AppColors.secondary)),
                            Row(
                              children: [
                                TextButton(
                                  style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                                  onPressed: () => _editFeedback(fb),
                                  child: const Text('Edit', style: TextStyle(fontSize: 11)),
                                ),
                                TextButton(
                                  style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                                  onPressed: () => _deleteFeedback(clientId),
                                  child: const Text('Hapus', style: TextStyle(fontSize: 11, color: AppColors.tertiary)),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ],
                    ),
                  );
                },
              ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}
