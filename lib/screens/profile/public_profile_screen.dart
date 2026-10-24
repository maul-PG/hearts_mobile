import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:heatscollection/core/constants/api_constants.dart';
import 'package:heatscollection/core/services/api_service.dart';

class PublicProfileScreen extends StatefulWidget {
  const PublicProfileScreen({super.key, required this.userId});
  final String userId;

  @override
  State<PublicProfileScreen> createState() => _PublicProfileScreenState();
}

class _PublicProfileScreenState extends State<PublicProfileScreen> {
  late Future<Map<String, dynamic>?> _profile;

  @override
  void initState() {
    super.initState();
    _profile = _load();
  }

  Future<Map<String, dynamic>?> _load() async {
    final response = await ApiService.get(ApiConstants.publicProfile(widget.userId)) as Map<String, dynamic>?;
    final profile = response?['profile'];
    return profile is Map ? Map<String, dynamic>.from(profile) : null;
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Profil Pengguna')),
        body: FutureBuilder<Map<String, dynamic>?>(
          future: _profile,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
            final profile = snapshot.data;
            if (profile == null) return const Center(child: Text('Profil tidak tersedia.'));
            final reviews = profile['reviewsReceived'] is List ? profile['reviewsReceived'] as List : const [];
            final avatar = profile['avatarUrl']?.toString();
            final risk = profile['buyerRisk'];
            final riskNoShowCount = risk is Map ? (risk['noShowCount'] as num?)?.toInt() ?? 0 : 0;
            final riskActive = profile['buyerRiskFlag'] == true || (risk is Map && risk['active'] == true);
            final riskMessage = riskNoShowCount > 0
                ? 'Buyer memiliki $riskNoShowCount laporan tidak hadir COD dalam 90 hari terakhir'
                : 'Buyer memiliki riwayat laporan tidak hadir COD';
            return ListView(padding: const EdgeInsets.all(20), children: [
              Row(children: [
                CircleAvatar(radius: 34, backgroundImage: avatar != null ? CachedNetworkImageProvider(ApiConstants.resolveImageUrl(avatar)) : null, child: avatar == null ? const Icon(Icons.person) : null),
                const SizedBox(width: 14),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(profile['fullName']?.toString() ?? '-', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                  Text('@${profile['username'] ?? '-'}'),
                  Text('${profile['city'] ?? 'Lokasi belum tersedia'}${profile['province'] == null ? '' : ', ${profile['province']}'}', style: const TextStyle(color: Colors.black54)),
                ])),
                if (profile['isKycVerified'] == true) const Icon(Icons.verified, color: Colors.blue),
                if (profile['isAuctionBlacklisted'] == true) const Tooltip(message: 'Akun memiliki peringatan transaksi', child: Icon(Icons.favorite, color: Colors.red)),
                if (riskActive) Tooltip(message: riskMessage, child: const Icon(Icons.warning_amber_rounded, color: Colors.orange)),
              ]),
              if (profile['bio'] != null && profile['bio'].toString().isNotEmpty) Padding(padding: const EdgeInsets.only(top: 16), child: Text(profile['bio'].toString())),
              const SizedBox(height: 18),
              Text('Rating ${profile['rating'] ?? '-'} · ${profile['reviewCount'] ?? 0} ulasan · ${profile['completedSales'] ?? 0} transaksi selesai'),
              const Divider(height: 28),
              const Text('Ulasan', style: TextStyle(fontWeight: FontWeight.w700)),
              for (final value in reviews)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.star, color: Colors.amber),
                  title: Text('${value['rating']}/5 · @${value['reviewer']?['username'] ?? 'buyer'}'),
                  subtitle: Text(value['comment']?.toString() ?? ''),
                ),
            ]);
          },
        ),
      );
}
