import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:heatscollection/core/constants/api_constants.dart';
import 'package:heatscollection/core/services/api_service.dart';
import 'package:heatscollection/core/theme/app_theme.dart';
import 'package:heatscollection/core/utils/currency_converter.dart';
import 'package:heatscollection/screens/catalog/product_detail_screen.dart';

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
    final response = await ApiService.get(
      ApiConstants.publicProfile(widget.userId),
    ) as Map<String, dynamic>?;
    final profile = response?['profile'];
    return profile is Map ? Map<String, dynamic>.from(profile) : null;
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Profil Pengguna')),
    body: FutureBuilder<Map<String, dynamic>?>(
      future: _profile,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        final profile = snapshot.data;
        if (profile == null) {
          return const Center(child: Text('Profil tidak tersedia.'));
        }
        final reviews = profile['reviewsReceived'] is List
            ? profile['reviewsReceived'] as List
            : const [];
        final products = profile['products'] is List
            ? profile['products'] as List
            : const [];
        final avatar = profile['avatarUrl']?.toString();
        final username = profile['username']?.toString() ?? '-';
        final risk = profile['buyerRisk'];
        final riskNoShowCount = risk is Map
            ? (risk['noShowCount'] as num?)?.toInt() ?? 0
            : 0;
        final riskActive =
            profile['buyerRiskFlag'] == true ||
            (risk is Map && risk['active'] == true);
        final riskMessage = riskNoShowCount > 0
            ? 'Buyer memiliki $riskNoShowCount laporan tidak hadir COD dalam 90 hari terakhir'
            : 'Buyer memiliki riwayat laporan tidak hadir COD';
        return ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 34,
                  backgroundImage: avatar != null
                      ? CachedNetworkImageProvider(
                          ApiConstants.resolveImageUrl(avatar),
                        )
                      : null,
                  child: avatar == null ? const Icon(Icons.person) : null,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        profile['fullName']?.toString() ?? '-',
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text('@$username'),
                      Text(
                        '${profile['city'] ?? 'Lokasi belum tersedia'}${profile['province'] == null ? '' : ', ${profile['province']}'}',
                        style: const TextStyle(color: Colors.black54),
                      ),
                    ],
                  ),
                ),
                if (profile['isKycVerified'] == true)
                  const Icon(Icons.verified, color: Colors.blue),
                if (profile['isAuctionBlacklisted'] == true)
                  const Tooltip(
                    message: 'Akun memiliki peringatan transaksi',
                    child: Icon(Icons.favorite, color: Colors.red),
                  ),
                if (riskActive)
                  Tooltip(
                    message: riskMessage,
                    child: const Icon(
                      Icons.warning_amber_rounded,
                      color: Colors.orange,
                    ),
                  ),
              ],
            ),
            if (profile['bio'] != null && profile['bio'].toString().isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 16),
                child: Text(profile['bio'].toString()),
              ),
            const SizedBox(height: 18),
            Text(
              'Rating ${profile['rating'] ?? '-'} · ${profile['reviewCount'] ?? 0} ulasan · ${profile['completedSales'] ?? 0} transaksi selesai',
            ),
            const Divider(height: 28),
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Produk',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
                Text(
                  '${profile['productCount'] ?? products.length} item',
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppColors.secondary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (products.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 8),
                child: Text(
                  'Belum ada produk yang dijual saat ini.',
                  style: TextStyle(fontSize: 12, color: AppColors.secondary),
                ),
              )
            else
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: products.length,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 10,
                  childAspectRatio: 0.68,
                ),
                itemBuilder: (context, index) {
                  final item = products[index] is Map
                      ? Map<String, dynamic>.from(products[index] as Map)
                      : <String, dynamic>{};
                  final image = item['imageUrl']?.toString();
                    final price =
                        double.tryParse(item['priceIdr']?.toString() ?? '') ?? 0;
                  return InkWell(
                    borderRadius: BorderRadius.circular(AppRadius.md),
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => ProductDetailScreen(
                            product: {
                              ...item,
                              'sellerId': profile['id'],
                              'seller': {
                                'id': profile['id'],
                                'username': username,
                                'fullName': profile['fullName'],
                                'avatarUrl': profile['avatarUrl'],
                                'isKycVerified': profile['isKycVerified'],
                              },
                            },
                          ),
                        ),
                      );
                    },
                    child: Container(
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(AppRadius.md),
                        border: Border.all(color: AppColors.border),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          AspectRatio(
                            aspectRatio: 1,
                            child: image != null && image.isNotEmpty
                                ? CachedNetworkImage(
                                    imageUrl: ApiConstants.resolveImageUrl(
                                      image,
                                    ),
                                    fit: BoxFit.cover,
                                    placeholder: (_, _) =>
                                        Container(color: AppColors.neutral),
                                    errorWidget: (_, _, _) => Container(
                                      color: AppColors.neutral,
                                      child: const Icon(
                                        Icons.broken_image_outlined,
                                        color: AppColors.secondary,
                                      ),
                                    ),
                                  )
                                : Container(
                                    color: AppColors.neutral,
                                    child: const Icon(
                                      Icons.checkroom_outlined,
                                      color: AppColors.secondary,
                                    ),
                                  ),
                          ),
                          Padding(
                            padding: const EdgeInsets.fromLTRB(8, 8, 8, 4),
                            child: Text(
                              item['title']?.toString() ?? 'Preloved Item',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                height: 1.25,
                              ),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            child: Text(
                              CurrencyConverter.format(price),
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                fontFamily: 'monospace',
                              ),
                            ),
                          ),
                          const Spacer(),
                          Padding(
                            padding: const EdgeInsets.fromLTRB(8, 2, 8, 8),
                            child: Text(
                              '${item['size'] ?? '-'} · ${item['conditionRating'] ?? '-'}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 10,
                                color: AppColors.secondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            const Divider(height: 28),
            const Text('Ulasan', style: TextStyle(fontWeight: FontWeight.w700)),
            for (final value in reviews)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.star, color: Colors.amber),
                title: Text(
                  '${value['rating']}/5 · @${value['reviewer']?['username'] ?? 'buyer'}',
                ),
                subtitle: Text(value['comment']?.toString() ?? ''),
              ),
          ],
        );
      },
    ),
  );
}
