import 'dart:math';
import 'package:flutter/material.dart';
import '../../core/services/hive_service.dart';
import '../../core/constants/api_constants.dart';
import '../../core/services/api_service.dart';
import '../../core/theme/app_theme.dart';
import '../../providers/auth_provider.dart';
import 'package:provider/provider.dart';

class StyleChallengeGame extends StatefulWidget {
  const StyleChallengeGame({super.key});

  @override
  State<StyleChallengeGame> createState() => _StyleChallengeGameState();
}

class _StyleChallengeGameState extends State<StyleChallengeGame> {
  static const _looks = [
    ('Archive Street', ['Tee grafis', 'Jaket denim', 'Sneakers'], Icons.directions_walk),
    ('Quiet Luxury', ['Kemeja putih', 'Blazer vintage', 'Loafers'], Icons.diamond_outlined),
    ('90s Grunge', ['Band tee', 'Flannel', 'Boots'], Icons.music_note),
    ('Soft Vintage', ['Cardigan', 'Rok lipit', 'Mary Janes'], Icons.checkroom),
  ];
  final _random = Random();
  int _look = 0;
  int _score = 0;
  int _round = 1;
  bool _claimed = false;
  bool _submitting = false;
  bool _dailyExhausted = false;
  String? _sessionId;

  @override
  void initState() {
    super.initState();
    _startSession();
  }

  Future<void> _startSession() async {
    if (_sessionId != null || _dailyExhausted) return;
    try {
      final response = await ApiService.post(ApiConstants.gameStart) as Map<String, dynamic>?;
      final sessionId = response?['gameSessionId']?.toString();
      if (mounted && sessionId != null) setState(() => _sessionId = sessionId);
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.code == 'DAILY_TICKET_EXHAUSTED' || e.code == 'DAILY_VOUCHER_LIMIT_REACHED') {
        setState(() => _dailyExhausted = true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final look = _looks[_look];
    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(title: const Text('Hearts Style Studio')),
      body: ListView(padding: const EdgeInsets.all(20), children: [
        Text('TANTANGAN $_round', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.secondary)),
        const SizedBox(height: 8),
        const Text('Susun look sesuai tema', style: TextStyle(fontFamily: 'PlayfairDisplay', fontSize: 24)),
        const SizedBox(height: 16),
        Container(
          height: 320,
          decoration: BoxDecoration(color: Colors.white, border: Border.all(color: AppColors.border), borderRadius: BorderRadius.circular(8)),
          child: Stack(alignment: Alignment.center, children: [
            Positioned(top: 24, child: CircleAvatar(radius: 36, backgroundColor: const Color(0xFFF2D4C5), child: const Icon(Icons.face_3_rounded, size: 44, color: Color(0xFF543D36)))),
            Positioned(top: 95, child: Icon(look.$3, size: 138, color: AppColors.primary)),
            Positioned(bottom: 24, child: Container(width: 180, height: 130, decoration: BoxDecoration(color: const Color(0xFFDB2124).withValues(alpha: .12), borderRadius: BorderRadius.circular(70)))),
            Positioned(top: 14, right: 14, child: Text('Skor $_score', style: const TextStyle(fontWeight: FontWeight.w700))),
          ]),
        ),
        const SizedBox(height: 16),
        Text(look.$1, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        for (final item in look.$2)
          ListTile(dense: true, leading: const Icon(Icons.checkroom_outlined), title: Text(item), trailing: const Icon(Icons.check_circle, color: AppColors.statusSuccess)),
        const SizedBox(height: 12),
        ElevatedButton.icon(
          onPressed: _submitting ? null : _submitLook,
          icon: _submitting
              ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
              : const Icon(Icons.auto_awesome),
          label: Text(_submitting ? 'Mengirim...' : 'Kirim look'),
        ),
        if (_claimed) const Padding(padding: EdgeInsets.only(top: 12), child: Text('Tantangan selesai. Reward kosmetik tersimpan di koleksi game.', textAlign: TextAlign.center)),
        if (_dailyExhausted) const Padding(padding: EdgeInsets.only(top: 12), child: Text('Tiket harian Style Studio hari ini sudah dipakai. Main lagi besok ya!', textAlign: TextAlign.center)),
      ]),
    );
  }

  Future<void> _submitLook() async {
    if (_submitting) return;
    final userId = context.read<AuthProvider>().currentUserId;
    setState(() {
      _score += 70 + _random.nextInt(31);
      _claimed = true;
      _submitting = true;
    });

    if (userId == null) {
      if (mounted) setState(() => _submitting = false);
      return;
    }

    if (_sessionId == null) await _startSession();
    if (_sessionId == null) {
      if (mounted) {
        setState(() => _submitting = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(_dailyExhausted
              ? 'Tiket harian Style Studio hari ini sudah dipakai. Main lagi besok ya!'
              : 'Sesi game belum tersedia. Coba lagi sebentar lagi.'),
        ));
      }
      return;
    }

    try {
      final response = await ApiService.post(
        ApiConstants.styleReward,
        body: {'score': _score, 'gameSessionId': _sessionId},
      ) as Map<String, dynamic>?;
      final reward = response?['reward'];
      if (reward is Map) {
        await HiveService.saveClaimedVoucher(userId, {...Map<String, dynamic>.from(reward), 'badge': 'Style Studio'});
      }
      _sessionId = null;
      if (!mounted) return;
      setState(() => _dailyExhausted = true);
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Skor bertambah. Voucher dan item kosmetik dibuka.')));
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.code == 'INVALID_GAME_DURATION') {
        _sessionId = null;
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Main sebentar lagi sebelum klaim, ya.'),
        ));
      } else if (e.code == 'DAILY_TICKET_EXHAUSTED' || e.code == 'DAILY_VOUCHER_LIMIT_REACHED') {
        setState(() => _dailyExhausted = true);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
      }
    } finally {
      if (mounted) {
        setState(() {
          _submitting = false;
          _round++;
          _look = (_look + 1 + _random.nextInt(_looks.length - 1)) % _looks.length;
          _claimed = false;
        });
      }
    }
  }
}
