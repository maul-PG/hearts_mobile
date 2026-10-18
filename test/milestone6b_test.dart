import 'package:flutter_test/flutter_test.dart';
import 'package:heatscollection/core/constants/api_constants.dart';
import 'package:heatscollection/core/services/address_service.dart';

void main() {
  group('Milestone 6B Logistics & Payment Suite', () {
    test('FR-48: Emsifa and Address API Constants are properly formed', () {
      expect(ApiConstants.emsifaProvinces, 'https://emsifa.github.io/api-wilayah-indonesia/api/provinces.json');
      expect(ApiConstants.emsifaRegencies('31'), 'https://emsifa.github.io/api-wilayah-indonesia/api/regencies/31.json');
      expect(ApiConstants.emsifaDistricts('3174'), 'https://emsifa.github.io/api-wilayah-indonesia/api/districts/3174.json');
      expect(ApiConstants.userAddresses, '/api/users/addresses');
    });

    test('FR-48: IndonesianRegion model parses correctly', () {
      final json = {'id': '317406', 'name': 'KEBAYORAN BARU'};
      final region = IndonesianRegion.fromJson(json);

      expect(region.id, '317406');
      expect(region.name, 'KEBAYORAN BARU');
    });

    test('FR-51: QRServer URL generation produces valid scannable URI', () {
      const payload = 'HEARTSPAY-QRIS-TEST-AMOUNT-500000';
      final qrUrl = ApiConstants.qrCodeUrl(payload, size: 250);

      expect(qrUrl.contains('api.qrserver.com'), isTrue);
      expect(qrUrl.contains('size=250x250'), isTrue);
      expect(qrUrl.contains(Uri.encodeComponent(payload)), isTrue);
    });
  });
}
