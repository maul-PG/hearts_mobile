import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:heatscollection/screens/hub/dress_up_wardrobe.dart';

void main() {
  test('KeriAvatarState default values and asset path generation', () {
    const state = KeriAvatarState();
    expect(state.skin, 1);
    expect(state.hairChoice, 1);
    expect(state.hairColor, 1);
    expect(state.topChoice, 1);
    expect(state.topStyle, 1);
    expect(state.bottomChoice, 1);
    expect(state.bottomStyle, 1);
    expect(state.eyesChoice, 1);
    expect(state.eyesColor, 1);
    expect(state.mouth, 1);
    expect(state.blush, 1);

    expect(state.baseAsset, 'assets/images/dress_up/base/base1.png');
    expect(state.bottomAsset, 'assets/images/dress_up/bottoms/bottom1_1.png');
    expect(state.topAsset, 'assets/images/dress_up/tops/top1_1.png');
    expect(state.eyebrowsAsset, 'assets/images/dress_up/eyebrows/eyebrows1_1.png');
    expect(state.eyesAsset, 'assets/images/dress_up/eyes/eyes1_1.png');
    expect(state.mouthAsset, 'assets/images/dress_up/mouth/mouth1_1.png');
    expect(state.hairAsset, 'assets/images/dress_up/hair/hair1_1.png');
    expect(state.blushAsset, 'assets/images/dress_up/misc/blush.png');
  });

  test('KeriAvatarState serialization round-trip', () {
    final original = const KeriAvatarState().copyWith(
      skin: 3,
      hairChoice: 4,
      hairColor: 12,
      topChoice: 2,
      topStyle: 5,
      bottomChoice: 3,
      bottomStyle: 6,
      eyesChoice: 2,
      eyesColor: 7,
      mouth: 4,
      blush: 2,
    );

    final map = original.toMap();
    final restored = KeriAvatarState.fromMap(map);

    expect(restored.skin, 3);
    expect(restored.hairChoice, 4);
    expect(restored.hairColor, 12);
    expect(restored.topChoice, 2);
    expect(restored.topStyle, 5);
    expect(restored.bottomChoice, 3);
    expect(restored.bottomStyle, 6);
    expect(restored.eyesChoice, 2);
    expect(restored.eyesColor, 7);
    expect(restored.mouth, 4);
    expect(restored.blush, 2);
    expect(restored.blushAsset, 'assets/images/dress_up/misc/blush_2.png');
  });

  test('KeriAvatarState randomize produces values in range', () {
    for (int i = 0; i < 20; i++) {
      final rand = KeriAvatarState.randomize();
      expect(rand.skin, inInclusiveRange(1, 5));
      expect(rand.hairChoice, inInclusiveRange(1, 5));
      expect(rand.hairColor, inInclusiveRange(1, 15));
      expect(rand.topChoice, inInclusiveRange(1, 5));
      expect(rand.topStyle, inInclusiveRange(1, 6));
      expect(rand.bottomChoice, inInclusiveRange(1, 3));
      expect(rand.bottomStyle, inInclusiveRange(1, 6));
      expect(rand.eyesChoice, inInclusiveRange(1, 3));
      expect(rand.eyesColor, inInclusiveRange(1, 10));
      expect(rand.mouth, inInclusiveRange(1, 5));
      expect(rand.blush, inInclusiveRange(0, 2));
    }
  });

  test('semua file asset Keri yang dirujuk benar-benar ada di disk', () {
    // 5 base
    for (int i = 1; i <= 5; i++) {
      expect(File('assets/images/dress_up/base/base$i.png').existsSync(), isTrue);
      expect(File('assets/images/dress_up/eyebrows/eyebrows${i}_1.png').existsSync(), isTrue);
      expect(File('assets/images/dress_up/mouth/mouth${i}_1.png').existsSync(), isTrue);
    }

    // 75 hair (5 choices x 15 colors)
    for (int c = 1; c <= 5; c++) {
      for (int clr = 1; clr <= 15; clr++) {
        expect(File('assets/images/dress_up/hair/hair${c}_$clr.png').existsSync(), isTrue);
      }
    }

    // 30 tops (5 choices x 6 styles)
    for (int c = 1; c <= 5; c++) {
      for (int s = 1; s <= 6; s++) {
        expect(File('assets/images/dress_up/tops/top${c}_$s.png').existsSync(), isTrue);
      }
    }

    // 18 bottoms (3 choices x 6 styles)
    for (int c = 1; c <= 3; c++) {
      for (int s = 1; s <= 6; s++) {
        expect(File('assets/images/dress_up/bottoms/bottom${c}_$s.png').existsSync(), isTrue);
      }
    }

    // 30 eyes (3 shapes x 10 colors)
    for (int c = 1; c <= 3; c++) {
      for (int clr = 1; clr <= 10; clr++) {
        expect(File('assets/images/dress_up/eyes/eyes${c}_$clr.png').existsSync(), isTrue);
      }
    }

    // Misc blush
    expect(File('assets/images/dress_up/misc/blush.png').existsSync(), isTrue);
    expect(File('assets/images/dress_up/misc/blush_2.png').existsSync(), isTrue);

    // Thumbnails: tops (30), bottoms (18), hair (75), eyes (30)
    for (int c = 1; c <= 5; c++) {
      for (int s = 1; s <= 6; s++) {
        expect(File(KeriAvatarState.topThumbnail(c, s)).existsSync(), isTrue);
      }
    }
    for (int c = 1; c <= 3; c++) {
      for (int s = 1; s <= 6; s++) {
        expect(File(KeriAvatarState.bottomThumbnail(c, s)).existsSync(), isTrue);
      }
    }
    for (int c = 1; c <= 5; c++) {
      for (int clr = 1; clr <= 15; clr++) {
        expect(File(KeriAvatarState.hairThumbnail(c, clr)).existsSync(), isTrue);
      }
    }
    for (int c = 1; c <= 3; c++) {
      for (int clr = 1; clr <= 10; clr++) {
        expect(File(KeriAvatarState.eyesThumbnail(c, clr)).existsSync(), isTrue);
      }
    }
  });
}
