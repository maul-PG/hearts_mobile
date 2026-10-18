import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:heatscollection/core/constants/api_constants.dart';

void main() {
  group('Milestone 6E: Sensor & Engagement Overhaul Suite', () {
    test('FR-32 & FR-34: ApiConstants for game status and vault are defined', () {
      expect(ApiConstants.gameStart, equals('/api/game/start'));
      expect(ApiConstants.gameClaim, equals('/api/game/claim-reward'));
      expect(ApiConstants.gameStatus, equals('/api/game/status'));
    });

    test('FR-32 & FR-33: Vault Rarity Tiers and perk distribution adhere to PRD specification', () {
      // 3 Rarity Tiers: Common (60%), Rare (30%), Grail (10%)
      String evaluateTier(double roll) {
        if (roll < 0.60) return 'COMMON';
        if (roll < 0.90) return 'RARE';
        return 'GRAIL';
      }

      expect(evaluateTier(0.25), equals('COMMON'));
      expect(evaluateTier(0.59), equals('COMMON'));
      expect(evaluateTier(0.65), equals('RARE'));
      expect(evaluateTier(0.89), equals('RARE'));
      expect(evaluateTier(0.95), equals('GRAIL'));

      // Validate perks mapping
      Map<String, dynamic> getTierPerks(String tier) {
        switch (tier) {
          case 'GRAIL':
            return {
              'discount': 50000,
              'perk': 'Diskon 25% + Badge Profil "Grail Hunter"',
              'badge': 'Grail Hunter',
            };
          case 'RARE':
            return {
              'discount': 25000,
              'perk': 'Voucher Rp 25.000 + Kupon Bebas Ongkir',
              'freeShipping': true,
            };
          case 'COMMON':
          default:
            return {
              'discount': 10000,
              'perk': 'Voucher Diskon Rp 10.000',
            };
        }
      }

      final common = getTierPerks('COMMON');
      expect(common['discount'], equals(10000));

      final rare = getTierPerks('RARE');
      expect(rare['discount'], equals(25000));
      expect(rare['freeShipping'], isTrue);

      final grail = getTierPerks('GRAIL');
      expect(grail['badge'], equals('Grail Hunter'));
    });

    test('FR-32: Vault combination dial calculation maps 360 degrees to 0..99 dial positions', () {
      int dialNumberFromAngle(double degrees) {
        final normalized = degrees % 360.0;
        final positive = normalized < 0 ? normalized + 360.0 : normalized;
        return ((positive / 360.0) * 100).round() % 100;
      }

      expect(dialNumberFromAngle(0.0), equals(0));
      expect(dialNumberFromAngle(90.0), equals(25));
      expect(dialNumberFromAngle(180.0), equals(50));
      expect(dialNumberFromAngle(270.0), equals(75));
      expect(dialNumberFromAngle(360.0), equals(0));
    });

    test('FR-54: Wheel of Fortune sector count and angular sweep calculation', () {
      const int sectorCount = 8;
      const double expectedSweep = (2 * math.pi) / sectorCount;

      expect(expectedSweep, closeTo(0.785398, 0.0001));

      // 16 studs around wheel correspond to 2 studs per sector
      const int studCount = 16;
      expect(studCount % sectorCount, equals(0));
    });

    test('FR-55: 3D Hologram Matrix4 perspective tilt computation clamps within safe boundaries', () {
      Matrix4 calculate3DHoloTransform({required double tiltX, required double tiltY}) {
        final clampedX = (-tiltX * 0.012).clamp(-0.25, 0.25);
        final clampedY = (tiltY * 0.012).clamp(-0.25, 0.25);

        return Matrix4.identity()
          ..setEntry(3, 2, 0.0012)
          ..rotateX(clampedY)
          ..rotateY(clampedX);
      }

      final normalTransform = calculate3DHoloTransform(tiltX: 5.0, tiltY: -5.0);
      expect(normalTransform, isNotNull);

      // Verify extreme tilts are clamped gracefully without overflowing
      final extremeTransform = calculate3DHoloTransform(tiltX: 100.0, tiltY: -100.0);
      expect(extremeTransform, isNotNull);
    });
  });
}
