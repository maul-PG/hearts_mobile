import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';

import '../../core/constants/api_constants.dart';
import '../../core/services/api_service.dart';
import '../../core/services/hive_service.dart';
import '../../core/services/sync_service.dart';
import '../../core/theme/app_theme.dart';
import '../../providers/auth_provider.dart';
import '../profile/public_profile_screen.dart';
import 'feedback_edit_dialog.dart';

/// Komponen bersama untuk fitur Saran & Kesan PAM (FR-39).
///
/// Dipakai oleh tab bottom-nav, halaman form, dan halaman standalone
/// (di Profile) agar logic form, rating, penyimpanan offline, dan sinkronisasi
/// hanya ada di satu tempat.

/// Ambil daftar evaluasi terbaru dari server; fallback ke cache offline.
Future<List<Map<String, dynamic>>> fetchPamFeedbacks(String userId) async {
  try {
    final res =
        await ApiService.get(ApiConstants.pamFeedback) as Map<String, dynamic>?;
    if (res != null && res['feedbacks'] != null) {
      final serverList = (res['feedbacks'] as List)
          .map((e) => Map<String, dynamic>.from(e as Map))
          .toList();
      await HiveService.saveOfflinePamFeedbacks(userId, serverList);
      return serverList;
    }
  } catch (_) {
    // Offline fallback: pertahankan data Hive lokal
  }
  return HiveService.getOfflinePamFeedbacks(userId);
}

/// Kartu ringkasan: rating rata-rata, jumlah evaluasi, dan status offline.
class PamFeedbackSummaryCard extends StatelessWidget {
  const PamFeedbackSummaryCard({super.key, required this.feedbacks});

  final List<Map<String, dynamic>> feedbacks;

  double get _averageRating {
    if (feedbacks.isEmpty) return 0;
    final total = feedbacks.fold<int>(
      0,
      (sum, fb) => sum + ((fb['rating'] as num?)?.toInt() ?? 0),
    );
    return total / feedbacks.length;
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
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
            children: [
              const Icon(
                Icons.rate_review_outlined,
                size: 18,
                color: AppColors.primary,
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Evaluasi & Kesan',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1,
                    fontFamily: 'PlayfairDisplay',
                    color: AppColors.primary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              _Stat(
                icon: Icons.star_rounded,
                iconColor: const Color(0xFFFFB800),
                value: feedbacks.isEmpty
                    ? '—'
                    : _averageRating.toStringAsFixed(1),
                label: 'Rating',
              ),
              const SizedBox(width: 20),
              _Stat(
                icon: Icons.list_alt_rounded,
                iconColor: AppColors.secondary,
                value: '${feedbacks.length}',
                label: 'Evaluasi',
              ),
              const SizedBox(width: 20),
              _Stat(
                icon: Icons.cloud_done_outlined,
                iconColor: AppColors.statusSuccess,
                value: '${feedbacks.length}',
                label: 'Tersimpan',
              ),
            ],
          ),
          const SizedBox(height: 14),
          const Text(
            'Sampaikan saran dan kesan Anda untuk peningkatan kualitas layanan dan pengembangan platform Hearts Collective.',
            style: TextStyle(
              fontSize: 11.5,
              color: AppColors.secondary,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }
}

/// Satu metrik pada kartu ringkasan.
class _Stat extends StatelessWidget {
  const _Stat({
    required this.icon,
    required this.iconColor,
    required this.value,
    required this.label,
  });

  final IconData icon;
  final Color iconColor;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: iconColor),
            const SizedBox(width: 4),
            Text(
              value,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                fontFamily: 'monospace',
                color: AppColors.primary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: const TextStyle(
            fontSize: 10,
            color: AppColors.secondary,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

/// Formulir evaluasi PAM (FR-39).
///
/// Menyimpan ke Hive lalu mencoba sinkronisasi ke server di background.
class PamFeedbackForm extends StatefulWidget {
  const PamFeedbackForm({super.key, this.onSaved});

  /// Dipanggil setelah data berhasil disimpan.
  final VoidCallback? onSaved;

  @override
  State<PamFeedbackForm> createState() => _PamFeedbackFormState();
}

class _PamFeedbackFormState extends State<PamFeedbackForm> {
  final _nameController = TextEditingController();
  final _nimController = TextEditingController();
  final _impressionController = TextEditingController();
  final _suggestionController = TextEditingController();
  int _rating = 5;

  @override
  void dispose() {
    _nameController.dispose();
    _nimController.dispose();
    _impressionController.dispose();
    _suggestionController.dispose();
    super.dispose();
  }

  Future<void> _saveFeedback() async {
    final name = _nameController.text.trim();
    final nim = _nimController.text.trim();
    final impression = _impressionController.text.trim();
    final suggestion = _suggestionController.text.trim();

    if (name.isEmpty ||
        nim.isEmpty ||
        impression.isEmpty ||
        suggestion.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Seluruh field form evaluasi wajib diisi.'),
        ),
      );
      return;
    }

    final userId = Provider.of<AuthProvider>(
      context,
      listen: false,
    ).currentUserId;
    if (userId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('User tidak ditemukan. Silakan login ulang.'),
        ),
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

    final currentList = HiveService.getOfflinePamFeedbacks(userId);
    currentList.insert(0, newItem);
    await HiveService.saveOfflinePamFeedbacks(userId, currentList);

    _impressionController.clear();
    _suggestionController.clear();

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        backgroundColor: AppColors.statusSuccess,
        content: Text('Kesan dan saran berhasil disimpan.'),
      ),
    );

    widget.onSaved?.call();

    // Attempt instant background sync to PostgreSQL (FR-39)
    SyncService.syncPamFeedbacks(userId).then((count) {
      if (count > 0) fetchPamFeedbacks(userId);
    });
  }

  @override
  Widget build(BuildContext context) {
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
              const Text(
                'Rating:',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
              ),
              const SizedBox(width: 10),
              ...List.generate(5, (index) {
                final star = index + 1;
                return GestureDetector(
                  onTap: () => setState(() => _rating = star),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    child: Icon(
                      star <= _rating
                          ? Icons.star_rounded
                          : Icons.star_border_rounded,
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
            label: const Text('Kirim Evaluasi', style: TextStyle(fontSize: 12)),
          ),
        ],
      ),
    );
  }
}

/// Daftar evaluasi tersimpan lengkap dengan aksi edit & hapus.
class PamFeedbackHistoryList extends StatefulWidget {
  const PamFeedbackHistoryList({
    super.key,
    required this.feedbacks,
    this.onChanged,
  });

  final List<Map<String, dynamic>> feedbacks;

  /// Dipanggil setelah data berubah (edit / hapus / refresh).
  final VoidCallback? onChanged;

  @override
  State<PamFeedbackHistoryList> createState() => _PamFeedbackHistoryListState();
}

class _PamFeedbackHistoryListState extends State<PamFeedbackHistoryList> {
  void _editFeedback(Map<String, dynamic> feedback) {
    final userId = Provider.of<AuthProvider>(
      context,
      listen: false,
    ).currentUserId;
    if (userId == null) return;
    showDialog(
      context: context,
      builder: (_) => FeedbackEditDialog(
        feedback: feedback,
        onSave: (updated) async {
          final list = HiveService.getOfflinePamFeedbacks(userId);
          final idx = list.indexWhere(
            (e) => e['clientId'] == updated['clientId'],
          );
          if (idx != -1) {
            list[idx] = updated;
          } else {
            list.insert(0, updated);
          }
          await HiveService.saveOfflinePamFeedbacks(userId, list);
          widget.onChanged?.call();
          SyncService.syncPamFeedbacks(userId)
              .then((_) => fetchPamFeedbacks(userId));
        },
      ),
    );
  }

  void _deleteFeedback(String clientId) async {
    final userId = Provider.of<AuthProvider>(
      context,
      listen: false,
    ).currentUserId;
    if (userId == null) return;
    final list = HiveService.getOfflinePamFeedbacks(userId);
    list.removeWhere((e) => e['clientId'] == clientId);
    await HiveService.saveOfflinePamFeedbacks(userId, list);
    widget.onChanged?.call();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Catatan evaluasi berhasil dihapus.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final feedbacks = widget.feedbacks;

    if (feedbacks.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: AppColors.neutral,
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: Border.all(color: AppColors.border),
        ),
        child: const Center(
          child: Text(
            'Belum ada evaluasi. Isi form di atas.',
            style: TextStyle(fontSize: 12, color: AppColors.secondary),
          ),
        ),
      );
    }

    final currentUserId = Provider.of<AuthProvider>(
      context,
      listen: false,
    ).currentUserId;
    return Column(
      children: feedbacks.map((fb) {
        final String clientId = fb['clientId'] ?? '';
        final Map<String, dynamic> user = fb['user'] is Map
            ? Map<String, dynamic>.from(fb['user'] as Map)
            : <String, dynamic>{};
        final String userId =
            user['id']?.toString() ?? fb['userId']?.toString() ?? '';
        final String name =
            user['fullName']?.toString() ?? fb['studentName']?.toString() ?? '-';
        final String username = user['username']?.toString() ?? '';
        final String? avatar = user['avatarUrl']?.toString();
        final String nim = fb['studentNim']?.toString() ?? '';
        final String impression = fb['impressionText'] ?? '-';
        final String suggestion = fb['suggestionText'] ?? '-';
        final int rating = fb['rating'] ?? 5;
        final bool isOwn = userId.isEmpty || userId == currentUserId;
        final DateTime? parsedDate = fb['updatedAt'] != null
            ? DateTime.tryParse(fb['updatedAt'].toString())
            : null;
        final String date = parsedDate != null
            ? DateFormat('d MMM yyyy').format(parsedDate.toLocal())
            : '';
        final String subtitle = username.isNotEmpty
            ? '@$username${nim.isEmpty ? '' : ' · $nim'}'
            : nim;

        return InkWell(
          borderRadius: BorderRadius.circular(AppRadius.md),
          onTap: userId.isEmpty
              ? null
              : () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => PublicProfileScreen(userId: userId),
                    ),
                  );
                },
          child: Container(
          margin: const EdgeInsets.only(bottom: 10),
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
                  CircleAvatar(
                    radius: 17,
                    backgroundColor: AppColors.border,
                    backgroundImage: avatar != null && avatar.isNotEmpty
                        ? CachedNetworkImageProvider(
                            ApiConstants.resolveImageUrl(avatar),
                          )
                        : null,
                    child: avatar == null || avatar.isEmpty
                        ? Text(
                            name.isNotEmpty ? name[0].toUpperCase() : '?',
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                            ),
                          )
                        : null,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          name,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        if (subtitle.isNotEmpty)
                          Text(
                            subtitle,
                            style: const TextStyle(
                              fontSize: 10,
                              color: AppColors.secondary,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                      ],
                    ),
                  ),
                  Row(
                    children: List.generate(
                      5,
                      (sIdx) => Icon(
                        sIdx < rating
                            ? Icons.star_rounded
                            : Icons.star_outline_rounded,
                        color: Colors.amber,
                        size: 14,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                'Kesan: "$impression"',
                style: const TextStyle(
                  fontSize: 12,
                  height: 1.35,
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Saran: "$suggestion"',
                style: const TextStyle(
                  fontSize: 12,
                  height: 1.35,
                  color: AppColors.secondary,
                ),
              ),
              const Divider(height: 16, color: AppColors.border),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    date,
                    style: const TextStyle(
                      fontSize: 10,
                      color: AppColors.secondary,
                    ),
                  ),
                  if (isOwn)
                    Row(
                      children: [
                        TextButton(
                          style: TextButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                          ),
                          onPressed: () => _editFeedback(fb),
                          child: const Text(
                            'Edit',
                            style: TextStyle(fontSize: 11),
                          ),
                        ),
                        TextButton(
                          style: TextButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                          ),
                          onPressed: () => _deleteFeedback(clientId),
                          child: const Text(
                            'Hapus',
                            style: TextStyle(
                              fontSize: 11,
                              color: AppColors.tertiary,
                            ),
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ],
          ),
          ),
        );
      }).toList(),
    );
  }
}
