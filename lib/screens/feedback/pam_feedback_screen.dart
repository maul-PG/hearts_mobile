import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/services/hive_service.dart';
import '../../core/services/sync_service.dart';
import '../../core/theme/app_theme.dart';
import '../../providers/auth_provider.dart';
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
    final userId = Provider.of<AuthProvider>(context, listen: false).currentUserId;
    if (userId != null) {
      setState(() {
        _feedbacks = HiveService.getOfflinePamFeedbacks(userId);
      });
    }
  }

  Future<void> _refresh() async {
    final userId = Provider.of<AuthProvider>(context, listen: false).currentUserId;
    if (userId != null) {
      final list = await fetchPamFeedbacks(userId);
      if (!mounted) return;
      setState(() {
        _feedbacks = list;
      });
    }
  }

  Future<void> _manualSync() async {
    setState(() => _isSyncing = true);
    final userId = Provider.of<AuthProvider>(context, listen: false).currentUserId;
    if (userId == null) {
      if (mounted) setState(() => _isSyncing = false);
      return;
    }

    await SyncService.syncPamFeedbacks(userId)
        .then((synced) async {
          await _refresh();
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              backgroundColor: AppColors.statusSuccess,
              content: Text('Sinkronisasi selesai! $synced entri berhasil diperbarui.'),
            ),
          );
        })
        .catchError((e) {
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Sinkronisasi gagal: $e')),
          );
        })
        .whenComplete(() {
          if (mounted) setState(() => _isSyncing = false);
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        title: const Text(
          'SARAN & KESAN PAM',
          style: TextStyle(fontSize: 13, letterSpacing: 2),
        ),
      ),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
          children: [
            PamFeedbackSummaryCard(feedbacks: _feedbacks),
            const SizedBox(height: 14),

            AppPrimaryButton(
              key: const Key('btn_pam_new_evaluation'),
              label: 'Tulis Evaluasi Baru',
              icon: Icons.edit_outlined,
              onPressed: () async {
                await Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const PamFeedbackFormPage()),
                );
                _refresh();
              },
            ),
            const SizedBox(height: 24),

            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Riwayat Evaluasi (${_feedbacks.length})',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w400,
                    fontFamily: 'PlayfairDisplay',
                  ),
                ),
                TextButton(
                  onPressed: _refresh,
                  child: const Text('Perbarui Data', style: TextStyle(fontSize: 11)),
                ),
              ],
            ),
            const SizedBox(height: 8),

            PamFeedbackHistoryList(
              feedbacks: _feedbacks,
              onChanged: _loadFeedbacks,
            ),
          ],
        ),
      ),
      bottomNavigationBar: _isSyncing
          ? Padding(
              padding: const EdgeInsets.all(16),
              child: const LinearProgressIndicator(),
            )
          : null,
    );
  }
}