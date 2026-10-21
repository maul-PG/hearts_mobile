import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/api_constants.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/currency_converter.dart';
import '../../core/utils/map_utils.dart';
import '../../providers/auth_provider.dart';
import '../../providers/chat_provider.dart';
import 'chat_screen.dart';

/// The conversation list body, without a Scaffold of its own.
///
/// Kept separate so the same list can be hosted both as a pushed screen and
/// as a section of the "Pesan & Pesanan" tab.
class ConversationListView extends StatelessWidget {
  const ConversationListView({super.key});

  @override
  Widget build(BuildContext context) {
    final chatProvider = context.watch<ChatProvider>();
    final auth = context.watch<AuthProvider>();
    final currentUserId = auth.currentUser?['id'] as String?;
    final conversations = chatProvider.conversations;

    return RefreshIndicator(
      onRefresh: () => chatProvider.loadConversations(),
      child: chatProvider.isLoading && conversations.isEmpty
          ? const Center(child: CircularProgressIndicator(strokeWidth: 2))
          : conversations.isEmpty
              ? ListView(
                  children: [
                    SizedBox(height: MediaQuery.of(context).size.height * 0.25),
                    const Center(
                      child: Column(
                        children: [
                          Icon(Icons.forum_outlined, size: 56, color: AppColors.tertiary),
                          SizedBox(height: 16),
                          Text(
                            'Belum Ada Percakapan',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              fontFamily: 'PlayfairDisplay',
                              color: AppColors.primary,
                            ),
                          ),
                          SizedBox(height: 8),
                          Padding(
                            padding: EdgeInsets.symmetric(horizontal: 40),
                            child: Text(
                              'Jelajahi kurasi katalog pakaian, ketuk "Tanya Penjual / Chat", atau ajukan tawaran harga resmi ke seller.',
                              textAlign: TextAlign.center,
                              style: TextStyle(fontSize: 12, color: AppColors.secondary, height: 1.4),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                )
              : ListView.separated(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  itemCount: conversations.length,
                  separatorBuilder: (_, _) => const Divider(height: 1, indent: 72, color: AppColors.border),
                  itemBuilder: (context, idx) {
                    final conv = conversations[idx];
                    final isBuyer = conv['buyerId'] == currentUserId;
                    final otherUser = isBuyer
                        ? asStringMapOrNull(conv['seller'])
                        : asStringMapOrNull(conv['buyer']);
                    final product = asStringMapOrNull(conv['product']);
                    final int unreadCount = (conv['unreadCount'] as num?)?.toInt() ?? 0;
                    final otherUsername = otherUser?['username'] ?? 'User';
                    final otherAvatar = otherUser?['avatarUrl'] as String?;
                    final lastMsg = conv['lastMessage'] ?? 'Percakapan baru';
                    final updatedStr = conv['updatedAt'] != null
                        ? conv['updatedAt'].toString().substring(0, 10)
                        : '';

                    return ListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => ChatScreen(conversation: conv),
                          ),
                        ).then((_) => chatProvider.loadConversations());
                      },
                      leading: Stack(
                        children: [
                          CircleAvatar(
                            radius: 24,
                            backgroundColor: AppColors.neutral,
                            backgroundImage: otherAvatar != null && otherAvatar.isNotEmpty
                                ? CachedNetworkImageProvider(ApiConstants.resolveImageUrl(otherAvatar))
                                : null,
                            child: otherAvatar == null || otherAvatar.isEmpty
                                ? Text(
                                    otherUsername.isNotEmpty ? otherUsername[0].toUpperCase() : 'U',
                                    style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.primary),
                                  )
                                : null,
                          ),
                          if (product != null && product['imageUrl'] != null)
                            Positioned(
                              bottom: 0,
                              right: 0,
                              child: Container(
                                decoration: BoxDecoration(
                                  border: Border.all(color: AppColors.surface, width: 1.5),
                                  borderRadius: BorderRadius.circular(AppRadius.sm),
                                ),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(AppRadius.sm),
                                  child: CachedNetworkImage(
                                    imageUrl: ApiConstants.resolveImageUrl(product['imageUrl']),
                                    width: 20,
                                    height: 20,
                                    fit: BoxFit.cover,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                      title: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            '@$otherUsername',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: unreadCount > 0 ? FontWeight.w800 : FontWeight.w600,
                            ),
                          ),
                          Text(
                            updatedStr,
                            style: const TextStyle(fontSize: 10, color: AppColors.secondary),
                          ),
                        ],
                      ),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (product != null)
                            Padding(
                              padding: const EdgeInsets.only(top: 2, bottom: 2),
                              child: Text(
                                '${product['title']} • ${CurrencyConverter.format((product['priceIdr'] as num?)?.toDouble() ?? 0)}',
                                style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: AppColors.primary),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          Text(
                            lastMsg,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              color: unreadCount > 0 ? AppColors.primary : AppColors.secondary,
                              fontWeight: unreadCount > 0 ? FontWeight.w600 : FontWeight.normal,
                            ),
                          ),
                        ],
                      ),
                      trailing: unreadCount > 0
                          ? Container(
                              padding: const EdgeInsets.all(6),
                              decoration: const BoxDecoration(
                                color: AppColors.primary,
                                shape: BoxShape.circle,
                              ),
                              child: Text(
                                '$unreadCount',
                                style: const TextStyle(color: AppColors.neutral, fontSize: 10, fontWeight: FontWeight.w700),
                              ),
                            )
                          : const Icon(Icons.chevron_right, size: 18, color: AppColors.secondary),
                    );
                  },
                ),
    );
  }
}

class ConversationListScreen extends StatefulWidget {
  const ConversationListScreen({super.key});

  @override
  State<ConversationListScreen> createState() => _ConversationListScreenState();
}

class _ConversationListScreenState extends State<ConversationListScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<ChatProvider>().loadConversations();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        title: const Text('Pesan & Negosiasi'),
      ),
      body: const ConversationListView(),
    );
  }
}
