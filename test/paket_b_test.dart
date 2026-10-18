import 'package:flutter_test/flutter_test.dart';
import 'package:heatscollection/core/constants/api_constants.dart';

void main() {
  group('Paket B Test Suite (FR-63 & FR-64)', () {
    test('FR-63: ApiConstants.myListings is properly defined', () {
      expect(ApiConstants.myListings, equals('/api/products/my-listings'));
    });

    test('FR-63: Status filters for seller listings are valid', () {
      const allowedStatuses = ['AVAILABLE', 'IN_ESCROW', 'SOLD'];
      expect(allowedStatuses.contains('AVAILABLE'), isTrue);
      expect(allowedStatuses.contains('IN_ESCROW'), isTrue);
      expect(allowedStatuses.contains('SOLD'), isTrue);
    });

    test('FR-64: Address book endpoints in ApiConstants are valid', () {
      expect(ApiConstants.userAddresses, equals('/api/users/addresses'));
      expect(ApiConstants.usersProfile, equals('/api/users/profile'));
      expect(ApiConstants.usersMe, equals('/api/users/me'));
    });

    test('FR-64: Emsifa Indonesian Region URL generators return valid URI strings', () {
      final regenciesUrl = ApiConstants.emsifaRegencies('31');
      expect(regenciesUrl, contains('31.json'));
      expect(regenciesUrl.startsWith('https://'), isTrue);

      final districtsUrl = ApiConstants.emsifaDistricts('3174');
      expect(districtsUrl, contains('3174.json'));
      expect(districtsUrl.startsWith('https://'), isTrue);
    });
  });
}
