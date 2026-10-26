import 'dart:math';
import 'package:flutter/material.dart';

/// State lengkap karakter dress-up Keri (by Konett, CC-BY).
@immutable
class KeriAvatarState {
  const KeriAvatarState({
    this.skin = 1,
    this.hairChoice = 1,
    this.hairColor = 1,
    this.topChoice = 1,
    this.topStyle = 1,
    this.bottomChoice = 1,
    this.bottomStyle = 1,
    this.eyesChoice = 1,
    this.eyesColor = 1,
    this.mouth = 1,
    this.blush = 1,
  });

  final int skin; // 1..5
  final int hairChoice; // 1..5
  final int hairColor; // 1..15
  final int topChoice; // 1..5
  final int topStyle; // 1..6
  final int bottomChoice; // 1..3
  final int bottomStyle; // 1..6
  final int eyesChoice; // 1..3
  final int eyesColor; // 1..10
  final int mouth; // 1..5
  final int blush; // 0: none, 1: blush, 2: blush_2

  String get baseAsset => 'assets/images/dress_up/base/base$skin.png';
  String get bottomAsset => 'assets/images/dress_up/bottoms/bottom${bottomChoice}_$bottomStyle.png';
  String get topAsset => 'assets/images/dress_up/tops/top${topChoice}_$topStyle.png';
  String get eyebrowsAsset => 'assets/images/dress_up/eyebrows/eyebrows${skin}_1.png';
  String get eyesAsset => 'assets/images/dress_up/eyes/eyes${eyesChoice}_$eyesColor.png';
  String get mouthAsset => 'assets/images/dress_up/mouth/mouth${skin}_1.png';
  String get hairAsset => 'assets/images/dress_up/hair/hair${hairChoice}_$hairColor.png';
  String? get blushAsset => switch (blush) {
    1 => 'assets/images/dress_up/misc/blush.png',
    2 => 'assets/images/dress_up/misc/blush_2.png',
    _ => null,
  };

  static String topThumbnail(int choice, int style) =>
      'assets/images/dress_up/thumbnails/tops/top${choice}_$style.png';
  static String bottomThumbnail(int choice, int style) =>
      'assets/images/dress_up/thumbnails/bottoms/bottom${choice}_$style.png';
  static String hairThumbnail(int choice, int color) =>
      'assets/images/dress_up/thumbnails/hair/hair${choice}_$color.png';
  static String eyesThumbnail(int choice, int color) =>
      'assets/images/dress_up/thumbnails/eyes/eyes${choice}_$color.png';

  String get dominantStyleTag {
    final topTag = keriTopModels[topChoice - 1].styleTag;
    final bottomTag = keriBottomModels[bottomChoice - 1].styleTag;
    final hairTag = keriHairStyles[hairChoice - 1].styleTag;
    if (topTag == bottomTag) return topTag;
    if (topTag == hairTag) return topTag;
    if (bottomTag == hairTag) return bottomTag;
    return topTag;
  }

  KeriAvatarState copyWith({
    int? skin,
    int? hairChoice,
    int? hairColor,
    int? topChoice,
    int? topStyle,
    int? bottomChoice,
    int? bottomStyle,
    int? eyesChoice,
    int? eyesColor,
    int? mouth,
    int? blush,
  }) {
    return KeriAvatarState(
      skin: skin ?? this.skin,
      hairChoice: hairChoice ?? this.hairChoice,
      hairColor: hairColor ?? this.hairColor,
      topChoice: topChoice ?? this.topChoice,
      topStyle: topStyle ?? this.topStyle,
      bottomChoice: bottomChoice ?? this.bottomChoice,
      bottomStyle: bottomStyle ?? this.bottomStyle,
      eyesChoice: eyesChoice ?? this.eyesChoice,
      eyesColor: eyesColor ?? this.eyesColor,
      mouth: mouth ?? this.mouth,
      blush: blush ?? this.blush,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'skin': skin,
      'hairChoice': hairChoice,
      'hairColor': hairColor,
      'topChoice': topChoice,
      'topStyle': topStyle,
      'bottomChoice': bottomChoice,
      'bottomStyle': bottomStyle,
      'eyesChoice': eyesChoice,
      'eyesColor': eyesColor,
      'mouth': mouth,
      'blush': blush,
    };
  }

  factory KeriAvatarState.fromMap(Map<String, dynamic>? map) {
    if (map == null) return const KeriAvatarState();
    return KeriAvatarState(
      skin: (map['skin'] as num?)?.toInt().clamp(1, 5) ?? 1,
      hairChoice: (map['hairChoice'] as num?)?.toInt().clamp(1, 5) ?? 1,
      hairColor: (map['hairColor'] as num?)?.toInt().clamp(1, 15) ?? 1,
      topChoice: (map['topChoice'] as num?)?.toInt().clamp(1, 5) ?? 1,
      topStyle: (map['topStyle'] as num?)?.toInt().clamp(1, 6) ?? 1,
      bottomChoice: (map['bottomChoice'] as num?)?.toInt().clamp(1, 3) ?? 1,
      bottomStyle: (map['bottomStyle'] as num?)?.toInt().clamp(1, 6) ?? 1,
      eyesChoice: (map['eyesChoice'] as num?)?.toInt().clamp(1, 3) ?? 1,
      eyesColor: (map['eyesColor'] as num?)?.toInt().clamp(1, 10) ?? 1,
      mouth: (map['mouth'] as num?)?.toInt().clamp(1, 5) ?? 1,
      blush: (map['blush'] as num?)?.toInt().clamp(0, 2) ?? 1,
    );
  }

  static KeriAvatarState randomize([Random? rng]) {
    final r = rng ?? Random();
    return KeriAvatarState(
      skin: r.nextInt(5) + 1,
      hairChoice: r.nextInt(5) + 1,
      hairColor: r.nextInt(15) + 1,
      topChoice: r.nextInt(5) + 1,
      topStyle: r.nextInt(6) + 1,
      bottomChoice: r.nextInt(3) + 1,
      bottomStyle: r.nextInt(6) + 1,
      eyesChoice: r.nextInt(3) + 1,
      eyesColor: r.nextInt(10) + 1,
      mouth: r.nextInt(5) + 1,
      blush: r.nextInt(3),
    );
  }
}

/// Metadata Kategori Tab Lemari
enum KeriTab {
  presets,
  hair,
  tops,
  bottoms,
  face,
  skin,
}

extension KeriTabX on KeriTab {
  String get label => switch (this) {
    KeriTab.presets => 'Preset',
    KeriTab.hair => 'Rambut',
    KeriTab.tops => 'Atasan',
    KeriTab.bottoms => 'Bawahan',
    KeriTab.face => 'Wajah',
    KeriTab.skin => 'Kulit',
  };

  IconData get icon => switch (this) {
    KeriTab.presets => Icons.auto_awesome_motion_rounded,
    KeriTab.hair => Icons.face_retouching_natural_rounded,
    KeriTab.tops => Icons.checkroom_rounded,
    KeriTab.bottoms => Icons.dry_cleaning_rounded,
    KeriTab.face => Icons.face_rounded,
    KeriTab.skin => Icons.palette_outlined,
  };
}

/// Metadata Item Model
class KeriItemModel {
  const KeriItemModel({
    required this.index,
    required this.name,
    required this.styleTag,
    required this.previewAsset,
  });

  final int index;
  final String name;
  final String styleTag;
  final String previewAsset;
}

/// 5 Model Rambut Keri
const List<KeriItemModel> keriHairStyles = [
  KeriItemModel(
    index: 1,
    name: 'Long Flowing Waves',
    styleTag: 'VINTAGE',
    previewAsset: 'assets/images/dress_up/hair/hair1_1.png',
  ),
  KeriItemModel(
    index: 2,
    name: 'Textured Bob Cut',
    styleTag: 'Y2K',
    previewAsset: 'assets/images/dress_up/hair/hair2_1.png',
  ),
  KeriItemModel(
    index: 3,
    name: 'High Ponytail',
    styleTag: 'PREPPY',
    previewAsset: 'assets/images/dress_up/hair/hair3_1.png',
  ),
  KeriItemModel(
    index: 4,
    name: 'Straight Fringe Bangs',
    styleTag: 'ARCHIVE',
    previewAsset: 'assets/images/dress_up/hair/hair4_1.png',
  ),
  KeriItemModel(
    index: 5,
    name: 'Twin Accent Braids',
    styleTag: 'STREETWEAR',
    previewAsset: 'assets/images/dress_up/hair/hair5_1.png',
  ),
];

/// 15 Palet Warna Rambut Keri
class SwatchColor {
  const SwatchColor(this.index, this.name, this.color);
  final int index;
  final String name;
  final Color color;
}

const List<SwatchColor> keriHairColors = [
  SwatchColor(1, 'Platinum Blonde', Color(0xFFE7E1D5)),
  SwatchColor(2, 'Ash Blonde', Color(0xFFCDC1AE)),
  SwatchColor(3, 'Honey Blonde', Color(0xFFBEAE93)),
  SwatchColor(4, 'Chestnut Brown', Color(0xFFA98F79)),
  SwatchColor(5, 'Warm Brunette', Color(0xFF91745D)),
  SwatchColor(6, 'Dark Chocolate', Color(0xFF332411)),
  SwatchColor(7, 'Jet Black', Color(0xFF222222)),
  SwatchColor(8, 'Wine Red', Color(0xFF802B2B)),
  SwatchColor(9, 'Rose Coral', Color(0xFFD58080)),
  SwatchColor(10, 'Ginger Orange', Color(0xFFE19B73)),
  SwatchColor(11, 'Pastel Pink', Color(0xFFF9DCDC)),
  SwatchColor(12, 'Sapphire Blue', Color(0xFF4193C0)),
  SwatchColor(13, 'Sky Blue', Color(0xFFB3D4E6)),
  SwatchColor(14, 'Lavender Lilac', Color(0xFFB6ABCC)),
  SwatchColor(15, 'Mint Matcha', Color(0xFFA9D5BB)),
];

/// 5 Model Atasan Keri
const List<KeriItemModel> keriTopModels = [
  KeriItemModel(
    index: 1,
    name: 'Off-Shoulder Blouse',
    styleTag: 'Y2K',
    previewAsset: 'assets/images/dress_up/tops/top1_1.png',
  ),
  KeriItemModel(
    index: 2,
    name: 'Archive Buttoned Shirt',
    styleTag: 'PREPPY',
    previewAsset: 'assets/images/dress_up/tops/top2_1.png',
  ),
  KeriItemModel(
    index: 3,
    name: 'Loose Flannel Tunic',
    styleTag: 'GRUNGE',
    previewAsset: 'assets/images/dress_up/tops/top3_1.png',
  ),
  KeriItemModel(
    index: 4,
    name: 'Minimal Summer Tank',
    styleTag: 'CLEAN',
    previewAsset: 'assets/images/dress_up/tops/top4_1.png',
  ),
  KeriItemModel(
    index: 5,
    name: 'Layered Cardigan Vest',
    styleTag: 'VINTAGE',
    previewAsset: 'assets/images/dress_up/tops/top5_1.png',
  ),
];

/// 3 Model Bawahan Keri
const List<KeriItemModel> keriBottomModels = [
  KeriItemModel(
    index: 1,
    name: 'High-Rise Skinny Jeans',
    styleTag: 'ARCHIVE',
    previewAsset: 'assets/images/dress_up/bottoms/bottom1_1.png',
  ),
  KeriItemModel(
    index: 2,
    name: 'Cuffed Denim Shorts',
    styleTag: 'STREETWEAR',
    previewAsset: 'assets/images/dress_up/bottoms/bottom2_1.png',
  ),
  KeriItemModel(
    index: 3,
    name: 'Pleated Archive Skirt',
    styleTag: 'PREPPY',
    previewAsset: 'assets/images/dress_up/bottoms/bottom3_1.png',
  ),
];

/// 5 Warna Kulit Keri
const List<SwatchColor> keriSkinTones = [
  SwatchColor(1, 'Porcelain Ivory', Color(0xFFFDECD2)),
  SwatchColor(2, 'Fair Almond', Color(0xFFFFF5D4)),
  SwatchColor(3, 'Warm Honey', Color(0xFFD2AE8A)),
  SwatchColor(4, 'Golden Tan', Color(0xFFCA9969)),
  SwatchColor(5, 'Deep Bronze', Color(0xFFA6805A)),
];

/// 3 Bentuk Mata Keri
const List<KeriItemModel> keriEyesShapes = [
  KeriItemModel(
    index: 1,
    name: 'Almond Classic',
    styleTag: 'CLASSIC',
    previewAsset: 'assets/images/dress_up/eyes/eyes1_1.png',
  ),
  KeriItemModel(
    index: 2,
    name: 'Round Lively',
    styleTag: 'CHEERFUL',
    previewAsset: 'assets/images/dress_up/eyes/eyes2_1.png',
  ),
  KeriItemModel(
    index: 3,
    name: 'Gentle Droopy',
    styleTag: 'DREAMY',
    previewAsset: 'assets/images/dress_up/eyes/eyes3_1.png',
  ),
];

/// 10 Palet Warna Mata Keri
const List<SwatchColor> keriEyesColors = [
  SwatchColor(1, 'Hazel Amber', Color(0xFFA07557)),
  SwatchColor(2, 'Deep Chestnut', Color(0xFF8A5A44)),
  SwatchColor(3, 'Olive Green', Color(0xFFAAB473)),
  SwatchColor(4, 'Forest Green', Color(0xFF5B8A52)),
  SwatchColor(5, 'Ocean Cyan', Color(0xFF5394B8)),
  SwatchColor(6, 'Royal Blue', Color(0xFF406DA4)),
  SwatchColor(7, 'Amethyst Violet', Color(0xFF8863A6)),
  SwatchColor(8, 'Crimson Ruby', Color(0xFF9E4B56)),
  SwatchColor(9, 'Charcoal Gray', Color(0xFF5A5B60)),
  SwatchColor(10, 'Golden Topaz', Color(0xFFCCA24B)),
];

/// Preset kurasi tema pakaian
class KeriCuratedPreset {
  const KeriCuratedPreset({
    required this.name,
    required this.styleTag,
    required this.description,
    required this.state,
  });

  final String name;
  final String styleTag;
  final String description;
  final KeriAvatarState state;
}

const List<KeriCuratedPreset> keriCuratedPresets = [
  KeriCuratedPreset(
    name: 'Archive Vintage',
    styleTag: 'VINTAGE',
    description: 'Blus off-shoulder bergaris, rok lipit, dan rambut bergelombang honey.',
    state: KeriAvatarState(
      skin: 2,
      hairChoice: 1,
      hairColor: 3, // Honey Blonde
      topChoice: 1,
      topStyle: 1,
      bottomChoice: 3,
      bottomStyle: 1,
      eyesChoice: 3, // Gentle Droopy
      eyesColor: 1,  // Hazel Amber
      mouth: 1,
      blush: 1,
    ),
  ),
  KeriCuratedPreset(
    name: 'Y2K Streetwear',
    styleTag: 'Y2K',
    description: 'Vest rajut kontras dengan celana denim pendek & bob pink pastel.',
    state: KeriAvatarState(
      skin: 1,
      hairChoice: 2,
      hairColor: 11, // Pastel Pink
      topChoice: 5,
      topStyle: 3,
      bottomChoice: 2,
      bottomStyle: 2,
      eyesChoice: 2, // Round Lively
      eyesColor: 5,  // Ocean Cyan
      mouth: 2,
      blush: 2,
    ),
  ),
  KeriCuratedPreset(
    name: 'Preppy Campus',
    styleTag: 'PREPPY',
    description: 'Kemeja berkancing rapi, rok lipit klasik & kuncir kuda cokelat.',
    state: KeriAvatarState(
      skin: 2,
      hairChoice: 3,
      hairColor: 6, // Dark Chocolate
      topChoice: 2,
      topStyle: 1,
      bottomChoice: 3,
      bottomStyle: 2,
      eyesChoice: 1, // Almond Classic
      eyesColor: 6,  // Royal Blue
      mouth: 1,
      blush: 1,
    ),
  ),
  KeriCuratedPreset(
    name: '90s Grunge Chic',
    styleTag: 'GRUNGE',
    description: 'Flanel longgar santai dengan jeans gelap & poni lurus hitam legam.',
    state: KeriAvatarState(
      skin: 1,
      hairChoice: 4,
      hairColor: 7, // Jet Black
      topChoice: 3,
      topStyle: 4,
      bottomChoice: 1,
      bottomStyle: 1,
      eyesChoice: 1, // Almond
      eyesColor: 9,  // Charcoal Gray
      mouth: 3,
      blush: 0,
    ),
  ),
  KeriCuratedPreset(
    name: 'Clean Minimalist',
    styleTag: 'CLEAN',
    description: 'Tank top musim panas berpotongan bersih dengan celana pendek santai.',
    state: KeriAvatarState(
      skin: 3,
      hairChoice: 2,
      hairColor: 1, // Platinum Blonde
      topChoice: 4,
      topStyle: 2,
      bottomChoice: 2,
      bottomStyle: 3,
      eyesChoice: 2, // Round Lively
      eyesColor: 3,  // Olive Green
      mouth: 1,
      blush: 1,
    ),
  ),
];

/// Reusable Widget untuk me-render avatar Keri (Full Body atau Headshot).
class KeriAvatarWidget extends StatelessWidget {
  const KeriAvatarWidget({
    super.key,
    required this.state,
    this.isHeadshot = false,
  });

  final KeriAvatarState state;
  final bool isHeadshot;

  @override
  Widget build(BuildContext context) {
    final stack = AspectRatio(
      aspectRatio: 474 / 960,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(state.baseAsset, fit: BoxFit.contain),
          if (!isHeadshot) Image.asset(state.bottomAsset, fit: BoxFit.contain),
          Image.asset(state.topAsset, fit: BoxFit.contain),
          Image.asset(state.eyebrowsAsset, fit: BoxFit.contain),
          Image.asset(state.eyesAsset, fit: BoxFit.contain),
          Image.asset(state.mouthAsset, fit: BoxFit.contain),
          if (state.blushAsset != null)
            Image.asset(state.blushAsset!, fit: BoxFit.contain),
          Image.asset(state.hairAsset, fit: BoxFit.contain),
        ],
      ),
    );

    if (!isHeadshot) return stack;

    return ClipOval(
      child: FittedBox(
        fit: BoxFit.cover,
        alignment: const Alignment(0, -0.80),
        child: SizedBox(
          width: 230,
          height: 230,
          child: OverflowBox(
            maxWidth: 474,
            maxHeight: 960,
            alignment: const Alignment(0, -0.82),
            child: stack,
          ),
        ),
      ),
    );
  }
}
