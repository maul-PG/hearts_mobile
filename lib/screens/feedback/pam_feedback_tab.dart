import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/services/hive_service.dart';
import '../../core/services/sync_service.dart';
import '../../core/theme/app_theme.dart';
import '../../widgets/app_ui.dart';
import '../../providers/auth_provider.dart';
import 'pam_feedback_view.dart';

/// Tab "Saran" pada bottom navigation.
///
/// Halaman ringkas: ringkasan evaluasi, tombol untuk menulis evaluasi baru,
/// dan riwayat evaluasi yang sudah tersimpan. Formulirnya dipisah ke
/// halaman tersendiri agar tab ini tetap ringan.
class PamFeedbackTab extends StatefulWidget {
  const PamFeedbackTab({super.key});

  @override
  State<PamFeedbackTab> createState() => _PamFeedbackTabState();
}

class _PamFeedbackTabState extends State<PamFeedbackTab> {
  List<Map<String, dynamic>> _feedbacks = [];
  bool _isSyncing = false;

  @override
  void initState() {
    super.initState();
    _loadFeedbacks();
  }

  void _loadFeedbacks() {
    if (!mounted) return;
    final userId = Provider.of<AuthProvider>(
      context,
      listen: false,
    ).currentUserId;
    if (userId != null) {
      setState(() {
        _feedbacks = HiveService.getOfflinePamFeedbacks(userId);
      });
    }
  }

  Future<void> _refresh() async {
    final userId = Provider.of<AuthProvider>(
      context,
      listen: false,
    ).currentUserId;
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
    final userId = Provider.of<AuthProvider>(
      context,
      listen: false,
    ).currentUserId;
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
              content: Text(
                'Sinkronisasi selesai! $synced entri berhasil diperbarui.',
              ),
            ),
          );
        })
        .catchError((e) {
          if (!mounted) return;
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text('Sinkronisasi gagal: $e')));
        })
        .whenComplete(() {
          if (mounted) setState(() => _isSyncing = false);
        });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        title: const AppBarTitle('Saran & Kesan PAM'),
        actions: [
          IconButton(
            key: const Key('btn_pam_sync_tab'),
            tooltip: 'Sinkronkan Data',
            icon: _isSyncing
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.sync_rounded, size: 20),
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
            const SizedBox(height: 14),

            AppPrimaryButton(
              key: const Key('btn_pam_new_evaluation'),
              label: 'Tulis Evaluasi Baru',
              icon: Icons.edit_outlined,
              onPressed: () async {
                await Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const PamFeedbackFormPage(),
                  ),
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
                  child: const Text(
                    'Perbarui Data',
                    style: TextStyle(fontSize: 11),
                  ),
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
    );
  }
}

/// Halaman formulir evaluasi PAM.
class PamFeedbackFormPage extends StatelessWidget {
  const PamFeedbackFormPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(title: const AppBarTitle('Formulir Evaluasi')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'FORMULIR EVALUASI',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.5,
                color: AppColors.secondary,
              ),
            ),
            const SizedBox(height: 10),
            PamFeedbackForm(
              onSaved: () {
                // Kembali ke tab setelah data tersimpan
              },
            ),
          ],
        ),
      ),
    );
  }
}
