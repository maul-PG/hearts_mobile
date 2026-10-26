import 'dart:async';
import 'package:flutter/foundation.dart';
import '../core/constants/api_constants.dart';
import '../core/services/api_service.dart';

class ChatProvider with ChangeNotifier {
  List<Map<String, dynamic>> _conversations = [];
  List<Map<String, dynamic>> _currentMessages = [];
  Map<String, dynamic>? _activeConversation;
  Map<String, dynamic>? _activeCodOrder;
  bool _isLoading = false;
  String? _errorMessage;

  List<Map<String, dynamic>> get conversations => _conversations;
  List<Map<String, dynamic>> get currentMessages => _currentMessages;
  Map<String, dynamic>? get activeConversation => _activeConversation;
  Map<String, dynamic>? get activeCodOrder => _activeCodOrder;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  int get totalUnreadCount {
    return _conversations.fold<int>(0, (sum, c) {
      final unread = (c['unreadCount'] as num?)?.toInt() ?? 0;
      return sum + unread;
    });
  }

  /// Load all conversations for current user
  Future<void> loadConversations() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final res = await ApiService.get(ApiConstants.chatConversations) as Map<String, dynamic>?;
      if (res != null && res['conversations'] != null) {
        _conversations = (res['conversations'] as List)
            .map((e) => Map<String, dynamic>.from(e as Map))
            .toList();
      }
    } catch (e) {
      _errorMessage = e.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Start or retrieve conversation for a product
  Future<Map<String, dynamic>> startOrGetConversation(String productId) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final res = await ApiService.post(
        ApiConstants.chatConversations,
        body: {'productId': productId},
      ) as Map<String, dynamic>;

      final conv = Map<String, dynamic>.from(res['conversation'] as Map);
      _activeConversation = conv;
      await loadConversations();
      return conv;
    } catch (e) {
      _errorMessage = e.toString();
      rethrow;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Load messages for a specific conversation
  Future<void> loadMessages(String conversationId) async {
    if (_activeConversation?['id']?.toString() != conversationId) {
      _activeCodOrder = null;
    }
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final res = await ApiService.get(
        '${ApiConstants.chatConversations}/$conversationId/messages',
      ) as Map<String, dynamic>?;

      if (res != null) {
        if (res['conversation'] != null) {
          _activeConversation = Map<String, dynamic>.from(res['conversation'] as Map);
        }
        _activeCodOrder = res['codOrder'] != null
            ? Map<String, dynamic>.from(res['codOrder'] as Map)
            : null;
        if (res['messages'] != null) {
          _currentMessages = (res['messages'] as List)
              .map((e) => Map<String, dynamic>.from(e as Map))
              .toList();
        }
      }
    } catch (e) {
      _errorMessage = e.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Send text message
  Future<void> sendMessage(String conversationId, String content) async {
    if (content.trim().isEmpty) return;

    try {
      final res = await ApiService.post(
        '${ApiConstants.chatConversations}/$conversationId/messages',
        body: {'content': content.trim()},
      ) as Map<String, dynamic>;

      if (res['message'] != null) {
        final newMsg = Map<String, dynamic>.from(res['message'] as Map);
        _currentMessages.add(newMsg);
        notifyListeners();
      }

      await loadConversations();
    } catch (e) {
      _errorMessage = e.toString();
      rethrow;
    }
  }

  /// Make an offer (FR-47 & FR-57)
  Future<Map<String, dynamic>> makeOffer(String conversationId, double offerPriceIdr) async {
    try {
      final res = await ApiService.post(
        '${ApiConstants.chatConversations}/$conversationId/offer',
        body: {'offerPriceIdr': offerPriceIdr},
      ) as Map<String, dynamic>;

      if (res['message'] != null) {
        final newMsg = Map<String, dynamic>.from(res['message'] as Map);
        _currentMessages.add(newMsg);
        notifyListeners();
      }

      await loadConversations();
      return res;
    } catch (e) {
      _errorMessage = e.toString();
      rethrow;
    }
  }

  /// Respond to an offer (ACCEPT, DECLINE, COUNTER) (FR-47, FR-57)
  Future<Map<String, dynamic>> respondToOffer({
    required String messageId,
    required String conversationId,
    required String action,
    double? counterPriceIdr,
  }) async {
    try {
      final body = <String, dynamic>{'action': action};
      if (counterPriceIdr != null && counterPriceIdr > 0) {
        body['counterPriceIdr'] = counterPriceIdr;
      }

      final res = await ApiService.patch(
        '/api/chat/messages/$messageId/offer-action',
        body: body,
      ) as Map<String, dynamic>;

      // Reload messages to reflect updated status and new system/counter messages
      await loadMessages(conversationId);
      await loadConversations();
      return res;
    } catch (e) {
      _errorMessage = e.toString();
      rethrow;
    }
  }
}
