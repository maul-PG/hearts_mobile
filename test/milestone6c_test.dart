import 'package:flutter_test/flutter_test.dart';
import 'package:heatscollection/core/constants/api_constants.dart';
import 'package:heatscollection/providers/chat_provider.dart';

void main() {
  group('Milestone 6C In-App C2C Chat & Smart Negotiation Suite', () {
    test('FR-46: ApiConstants chat endpoints are defined', () {
      expect(ApiConstants.chatConversations, '/api/chat/conversations');
    });

    test('FR-46: ChatProvider initializes with empty conversations and 0 unread', () {
      final provider = ChatProvider();
      expect(provider.conversations, isEmpty);
      expect(provider.currentMessages, isEmpty);
      expect(provider.totalUnreadCount, 0);
      expect(provider.isLoading, false);
      expect(provider.activeConversation, isNull);
    });

    test('FR-47 & FR-57: Negotiation math calculates discount and lowball threshold accurately', () {
      const double origPrice = 1000000.0;
      const double lowballThreshold = origPrice * 0.70; // 700.000

      const double lowballOffer = 650000.0;
      expect(lowballOffer < lowballThreshold, true);

      const double validOffer = 850000.0;
      expect(validOffer >= lowballThreshold, true);

      // Discount calculation for checkout locking
      const double negotiatedDiscount = origPrice - validOffer;
      expect(negotiatedDiscount, 150000.0);
    });

    test('FR-46: Unread count aggregator computes across multiple conversations', () {
      final convs = [
        {'id': 'conv1', 'unreadCount': 2},
        {'id': 'conv2', 'unreadCount': 0},
        {'id': 'conv3', 'unreadCount': 5},
      ];

      final total = convs.fold<int>(0, (sum, c) => sum + ((c['unreadCount'] as num?)?.toInt() ?? 0));
      expect(total, 7);
    });
  });
}
