import 'package:flutter/material.dart';
import '../../core/services/hive_service.dart';
import '../../core/services/sync_service.dart';
import '../../core/theme/app_theme.dart';
import 'pam_feedback_view.dart';

/// Halaman Saran & Kesan PAM (FR-39) — versi halaman penuh.
///
/// Diakses dari menu Profil. Tab bottom-nav memakai [PamFeedbackTab] dengan
/// komponen yang sama.
class PamFeedbackScreen extends StatefulWidget {
  const PamFeedbackScreen({super.key});

  @override
  State<PamFeedbackScreen> createState() => _PamFeedbackScreenState();
}

class _PamFeedbackScreenState extends State<PamFeedbackScreen> {
  List<Map<String, dynamic>> _feedbacks = [];
  bool _isSyncing = false;

  @override
  void initState() {
    super.initState();
    _loadFeedbacks();
  }

  void _loadFeedbacks() {
    if (!mounted) return;
    setState(() {
      _feedbacks = HiveService.getOfflinePamFeedbacks();
    });
  }

  Future<void> _refresh() async {
    final list = await fetchPamFeedbacks();
    if (!mounted) return;
    setState(() {
      _feedbacks = list;
    });
  }

  Future<void> _manualSync() async {
    setState(() => _isSyncing = true);
    try {
      final synced = await SyncService.syncPamFeedbacks();
      await _refresh();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppColors.statusSuccess,
          content: Text('Sinkronisasi selesai! $synced entri berhasil diperbarui.'),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Sinkronisasi gagal: $e')),
      );
    } finally {
      if (mounted) setState(() => _isSyncing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Saran & Kesan', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, letterSpacing: 2)),
            Text('Evaluasi Mata Kuliah Pemrograman Aplikasi Mobile', style: TextStyle(fontSize: 10, color: AppColors.secondary)),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Sinkronkan Data',
            icon: _isSyncing
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.sync_rounded),
            onPressed: _isSyncing ? null : _manualSync,
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            PamFeedbackSummaryCard(feedbacks: _feedbacks),
            const SizedBox(height: 20),

            const Text(
              'Formulir Evaluasi',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.5,
                color: AppColors.secondary,
              ),
            ),
            const SizedBox(height: 10),

            PamFeedbackForm(onSaved: _loadFeedbacks),
            const SizedBox(height: 24),

            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'DAFTAR EVALUASI TERSIMPAN (${_feedbacks.length})',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.5,
                    color: AppColors.secondary,
                  ),
                ),
                TextButton(
                  onPressed: _refresh,
                  child: const Text('Perbarui Data', style: TextStyle(fontSize: 11)),
                ),
              ],
            ),
            const SizedBox(height: 6),

            PamFeedbackHistoryList(
              feedbacks: _feedbacks,
              onChanged: _loadFeedbacks,
            ),
          ],
        ),
      ),
    );
  }
}
