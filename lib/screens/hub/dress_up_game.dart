import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/services/hive_service.dart';
import '../../core/theme/app_theme.dart';
import '../../providers/auth_provider.dart';
import 'dress_up_wardrobe.dart';

/// Halaman Hearts Dress-Up Studio interaktif menggunakan sprite pack Keri (CC-BY).
class DressUpGame extends StatefulWidget {
  const DressUpGame({super.key});

  @override
  State<DressUpGame> createState() => _DressUpGameState();
}

class _DressUpGameState extends State<DressUpGame> {
  KeriAvatarState _state = const KeriAvatarState();
  KeriTab _selectedTab = KeriTab.presets;
  String? _userId;

  @override
  void initState() {
    super.initState();
    final userId = context.read<AuthProvider>().currentUserId;
    if (userId != null) {
      _userId = userId;
      final stored = HiveService.getDressUpAvatar(userId);
      if (stored != null) {
        _state = KeriAvatarState.fromMap(stored);
      }
    }
  }

  void _updateState(KeriAvatarState newState) {
    HapticFeedback.selectionClick();
    setState(() => _state = newState);
    final userId = _userId;
    if (userId != null) {
      HiveService.saveDressUpAvatar(userId, newState.toMap());
    }
  }

  void _randomize() {
    HapticFeedback.mediumImpact();
    final newState = KeriAvatarState.randomize();
    _updateState(newState);
    _showFloatingSnack('✨ Look acak terpasang!');
  }

  void _reset() {
    HapticFeedback.lightImpact();
    _updateState(const KeriAvatarState());
    _showFloatingSnack('Look dikembalikan ke setelan awal.');
  }

  void _showFloatingSnack(String message) {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        duration: const Duration(milliseconds: 1000),
        behavior: SnackBarBehavior.floating,
        content: Text(message),
      ),
    );
  }

  // ---------------- OOTD CARD DIALOG ----------------
  void _openOotdCardDialog() {
    HapticFeedback.mediumImpact();
    final topName = keriTopModels[_state.topChoice - 1].name;
    final bottomName = keriBottomModels[_state.bottomChoice - 1].name;
    final hairName = keriHairStyles[_state.hairChoice - 1].name;
    final hairColorName = keriHairColors[_state.hairColor - 1].name;
    final styleTag = _state.dominantStyleTag;
    final dateStr = DateFormat('dd MMM yyyy, HH:mm').format(DateTime.now());

    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: AppColors.neutral,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.lg)),
        insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [\
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'HEARTS LOOKBOOK',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 2,
                          color: AppColors.secondary,
                        ),
                      ),
                      const Text(
                        'Look OOTD Terkurasi',
                        style: TextStyle(
                          fontFamily: 'PlayfairDisplay',
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: AppColors.primary,
                        ),
                      ),
                    ],
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppColors.primary,
                      borderRadius: BorderRadius.circular(AppRadius.sm),
                    ),
                    child: Text(
                      styleTag,
                      style: const TextStyle(
                        fontSize: 9,
                        fontWeight: FontWeight.w800,
                        color: AppColors.neutral,
                        letterSpacing: 1,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // Framed Avatar View
              Container(
                height: 260,
                width: 170,
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  border: Border.all(color: AppColors.border, width: 1.5),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  child: KeriAvatarWidget(state: _state),
                ),
              ),
              const SizedBox(height: 16),

              // Breakdown specs
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  border: Border.all(color: AppColors.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildSpecRow('Atasan', '$topName (Varian #${_state.topStyle})'),
                    const SizedBox(height: 4),
                    _buildSpecRow('Bawahan', '$bottomName (Varian #${_state.bottomStyle})'),
                    const SizedBox(height: 4),
                    _buildSpecRow('Rambut', '$hairName ($hairColorName)'),
                    const SizedBox(height: 4),
                    _buildSpecRow('Dibuat', dateStr),
                  ],
                ),
              ),
              const SizedBox(height: 18),

              // Action Buttons
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        side: const BorderSide(color: AppColors.border),
                      ),
                      icon: const Icon(Icons.bookmark_add_outlined, size: 16),
                      label: const Text('Simpan Look', style: TextStyle(fontSize: 11)),
                      onPressed: () {
                        Navigator.pop(ctx);
                        _saveCurrentLook();
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        backgroundColor: AppColors.primary,
                        foregroundColor: AppColors.neutral,
                      ),
                      icon: const Icon(Icons.account_circle_outlined, size: 16),
                      label: const Text('Jadikan Avatar', style: TextStyle(fontSize: 11)),
                      onPressed: () {
                        Navigator.pop(ctx);
                        _applyAsProfileAvatar();
                      },
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSpecRow(String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 60,
          child: Text(
            label,
            style: const TextStyle(fontSize: 10, color: AppColors.secondary, fontWeight: FontWeight.w600),
          ),
        ),
        const Text(': ', style: TextStyle(fontSize: 10, color: AppColors.secondary)),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: AppColors.primary),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }

  // ---------------- SAVE LOOK TO HIVE ----------------
  void _saveCurrentLook() async {
    final userId = _userId;
    if (userId == null) return;

    final lookId = 'look_${DateTime.now().millisecondsSinceEpoch}';
    final topName = keriTopModels[_state.topChoice - 1].name;
    final lookName = '$topName Look';

    final lookData = {
      'id': lookId,
      'name': lookName,
      'styleTag': _state.dominantStyleTag,
      'createdAt': DateTime.now().toIso8601String(),
      'state': _state.toMap(),
    };

    await HiveService.saveLook(userId, lookData);
    _showFloatingSnack('💾 Look berhasil disimpan ke Koleksi Anda!');
  }

  // ---------------- APPLY AS PROFILE AVATAR ----------------
  void _applyAsProfileAvatar() async {
    final userId = _userId;
    if (userId == null) return;

    await HiveService.setDressUpAvatarUsedForProfile(userId, true);
    await HiveService.saveDressUpAvatar(userId, _state.toMap());
    _showFloatingSnack('✨ Avatar profil Anda berhasil disinkronkan!');
  }

  // ---------------- SAVED LOOKS BOTTOM SHEET ----------------
  void _openSavedLooksSheet() {
    HapticFeedback.lightImpact();
    final userId = _userId;
    if (userId == null) return;
    final savedLooks = HiveService.getSavedLooks(userId);

    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.neutral,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.lg)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Koleksi Look Tersimpan',
                          style: TextStyle(
                            fontFamily: 'PlayfairDisplay',
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          '${savedLooks.length}/10 Slot',
                          style: const TextStyle(fontSize: 11, color: AppColors.secondary, fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    if (savedLooks.isEmpty)
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(24),
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: BorderRadius.circular(AppRadius.md),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: const Center(
                          child: Text(
                            'Belum ada look tersimpan.\nTekan tombol Kartu OOTD untuk menyimpan gaya favorit!',
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 11.5, color: AppColors.secondary, height: 1.4),
                          ),
                        ),
                      )
                    else
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxHeight: 280),
                        child: ListView.separated(
                          shrinkWrap: true,
                          itemCount: savedLooks.length,
                          separatorBuilder: (_, _) => const SizedBox(height: 8),
                          itemBuilder: (context, index) {
                            final look = savedLooks[index];
                            final stateMap = look['state'] as Map<String, dynamic>?;
                            final lookState = KeriAvatarState.fromMap(stateMap);
                            final lookName = look['name'] as String? ?? 'Custom Look';
                            final styleTag = look['styleTag'] as String? ?? 'STYLE';

                            return Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: AppColors.surface,
                                borderRadius: BorderRadius.circular(AppRadius.md),
                                border: Border.all(color: AppColors.border),
                              ),
                              child: Row(
                                children: [
                                  SizedBox(
                                    width: 44,
                                    height: 44,
                                    child: KeriAvatarWidget(state: lookState, isHeadshot: true),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          lookName,
                                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                                        ),
                                        const SizedBox(height: 2),
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                                          decoration: BoxDecoration(
                                            color: AppColors.muted,
                                            borderRadius: BorderRadius.circular(AppRadius.sm),
                                          ),
                                          child: Text(
                                            styleTag,
                                            style: const TextStyle(
                                              fontSize: 7.5,
                                              fontWeight: FontWeight.w700,
                                              color: AppColors.secondary,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  ElevatedButton(
                                    style: ElevatedButton.styleFrom(
                                      minimumSize: const Size(60, 32),
                                      padding: const EdgeInsets.symmetric(horizontal: 10),
                                      backgroundColor: AppColors.primary,
                                      foregroundColor: AppColors.neutral,
                                    ),
                                    onPressed: () {
                                      Navigator.pop(ctx);
                                      _updateState(lookState);
                                      _showFloatingSnack('Look "$lookName" diterapkan!');
                                    },
                                    child: const Text('Pakai', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700)),
                                  ),
                                  const SizedBox(width: 6),
                                  IconButton(
                                    icon: const Icon(Icons.delete_outline_rounded, size: 18, color: AppColors.error),
                                    onPressed: () async {
                                      await HiveService.deleteSavedLook(userId, look['id']);
                                      setSheetState(() {
                                        savedLooks.removeAt(index);
                                      });
                                    },
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                      ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        title: const Text('Hearts Dress-Up Studio'),
        actions: [
          IconButton(
            tooltip: 'Koleksi Tersimpan',
            icon: const Icon(Icons.bookmarks_outlined),
            onPressed: _openSavedLooksSheet,
          ),
          IconButton(
            tooltip: 'Acak Look',
            icon: const Icon(Icons.casino_outlined),
            onPressed: _randomize,
          ),
          IconButton(
            tooltip: 'Reset Look',
            icon: const Icon(Icons.restart_alt_rounded),
            onPressed: _reset,
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(child: _buildStage()),
          _buildWardrobeControlPanel(),
        ],
      ),
    );
  }

  // ---------------- STAGE ----------------
  Widget _buildStage() {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      decoration: BoxDecoration(
        color: AppColors.neutral,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppRadius.lg),
        child: Stack(
          alignment: Alignment.center,
          children: [
            Positioned.fill(
              child: Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Color(0xFFFAFAF7),
                      Color(0xFFEBEBE5),
                    ],
                  ),
                ),
              ),
            ),
            Center(
              child: AspectRatio(
                aspectRatio: 474 / 960,
                child: KeriAvatarWidget(state: _state),
              ),
            ),
            Positioned(
              top: 10,
              right: 10,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  minimumSize: const Size(0, 32),
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  backgroundColor: AppColors.primary.withValues(alpha: 0.88),
                  foregroundColor: AppColors.neutral,
                  elevation: 2,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.full)),
                ),
                icon: const Icon(Icons.style_outlined, size: 14),
                label: const Text('Kartu OOTD', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700)),
                onPressed: _openOotdCardDialog,
              ),
            ),
            Positioned(
              left: 10,
              bottom: 8,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.55),
                  borderRadius: BorderRadius.circular(AppRadius.full),
                ),
                child: const Text(
                  'Sprite: Keri by Konett (CC-BY)',
                  style: TextStyle(fontSize: 8.5, color: Colors.white, fontWeight: FontWeight.w500),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ---------------- CONTROL PANEL ----------------
  Widget _buildWardrobeControlPanel() {
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.neutral,
        border: Border(top: BorderSide(color: AppColors.border, width: 1)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildCategoryTabs(),
            const Divider(height: 1, color: AppColors.border),
            ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 200, maxHeight: 236),
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 200),
                child: switch (_selectedTab) {
                  KeriTab.presets => _buildPresetsSelector(),
                  KeriTab.hair => _buildHairSelector(),
                  KeriTab.tops => _buildTopsSelector(),
                  KeriTab.bottoms => _buildBottomsSelector(),
                  KeriTab.face => _buildFaceSelector(),
                  KeriTab.skin => _buildSkinSelector(),
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCategoryTabs() {
    return SizedBox(
      height: 48,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        itemCount: KeriTab.values.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final tab = KeriTab.values[index];
          final selected = _selectedTab == tab;
          return GestureDetector(
            onTap: () {
              HapticFeedback.selectionClick();
              setState(() => _selectedTab = tab);
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: selected ? AppColors.primary : AppColors.surface,
                borderRadius: BorderRadius.circular(AppRadius.full),
                border: Border.all(
                  color: selected ? AppColors.primary : AppColors.border,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    tab.icon,
                    size: 14,
                    color: selected ? AppColors.neutral : AppColors.primary,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    tab.label,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: selected ? AppColors.neutral : AppColors.primary,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  // ---------------- 0. PRESETS SELECTOR ----------------
  Widget _buildPresetsSelector() {
    return KeyedSubtree(
      key: const ValueKey('presets_selector'),
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
        itemCount: keriCuratedPresets.length,
        separatorBuilder: (_, _) => const SizedBox(width: 12),
        itemBuilder: (context, i) {
          final preset = keriCuratedPresets[i];
          return GestureDetector(
            onTap: () {
              _updateState(preset.state);
              _showFloatingSnack('Tema "${preset.name}" diterapkan!');
            },
            child: Container(
              width: 195,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(AppRadius.md),
                border: Border.all(color: AppColors.border),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.03),
                    blurRadius: 4,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: AppColors.neutral,
                          shape: BoxShape.circle,
                          border: Border.all(color: AppColors.border),
                        ),
                        child: KeriAvatarWidget(state: preset.state, isHeadshot: true),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              preset.name,
                              style: const TextStyle(
                                fontFamily: 'PlayfairDisplay',
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: AppColors.primary,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 2),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                              decoration: BoxDecoration(
                                color: AppColors.primary,
                                borderRadius: BorderRadius.circular(AppRadius.sm),
                              ),
                              child: Text(
                                preset.styleTag,
                                style: const TextStyle(
                                  fontSize: 8,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.neutral,
                                  letterSpacing: 0.5,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: Text(
                      preset.description,
                      style: const TextStyle(fontSize: 10, color: AppColors.secondary, height: 1.3),
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: AppColors.primary,
                      borderRadius: BorderRadius.circular(AppRadius.sm),
                    ),
                    child: const Text(
                      'Terapkan Look Ini',
                      style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: AppColors.neutral),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  // ---------------- 1. HAIR SELECTOR ----------------
  Widget _buildHairSelector() {
    return KeyedSubtree(
      key: const ValueKey('hair_selector'),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Row of 5 Hair Styles with Live Color Thumbnail
            SizedBox(
              height: 114,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: keriHairStyles.length,
                separatorBuilder: (_, _) => const SizedBox(width: 10),
                itemBuilder: (context, i) {
                  final item = keriHairStyles[i];
                  final isSelected = _state.hairChoice == item.index;
                  final thumbAsset = KeriAvatarState.hairThumbnail(item.index, _state.hairColor);

                  return GestureDetector(
                    onTap: () => _updateState(_state.copyWith(hairChoice: item.index)),
                    child: Container(
                      width: 92,
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: isSelected ? AppColors.surface : AppColors.neutral,
                        borderRadius: BorderRadius.circular(AppRadius.md),
                        border: Border.all(
                          color: isSelected ? AppColors.primary : AppColors.border,
                          width: isSelected ? 2 : 1,
                        ),
                        boxShadow: [
                          if (isSelected)
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.08),
                              blurRadius: 6,
                              offset: const Offset(0, 2),
                            ),
                        ],
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            width: 60,
                            height: 60,
                            decoration: BoxDecoration(
                              color: AppColors.surface,
                              borderRadius: BorderRadius.circular(AppRadius.sm),
                            ),
                            child: Image.asset(thumbAsset, fit: BoxFit.contain),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            item.name.split(' ').first,
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                              color: isSelected ? AppColors.primary : AppColors.secondary,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text(
                            item.styleTag,
                            style: TextStyle(
                              fontSize: 7.5,
                              fontWeight: FontWeight.w700,
                              color: isSelected ? AppColors.tertiary : AppColors.secondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 10),

            // Color Palette Selector
            Row(
              children: [
                const Text('Warna Rambut:', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: AppColors.secondary)),
                const SizedBox(width: 6),
                Text(
                  keriHairColors[_state.hairColor - 1].name,
                  style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: AppColors.primary),
                ),
              ],
            ),
            const SizedBox(height: 6),
            SizedBox(
              height: 38,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: keriHairColors.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (context, i) {
                  final swatch = keriHairColors[i];
                  final isSelected = _state.hairColor == swatch.index;
                  return _buildColorCircle(
                    color: swatch.color,
                    isSelected: isSelected,
                    onTap: () => _updateState(_state.copyWith(hairColor: swatch.index)),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ---------------- 2. TOPS SELECTOR ----------------
  Widget _buildTopsSelector() {
    return KeyedSubtree(
      key: const ValueKey('tops_selector'),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 5 Top Model Silhouettes (Chips with Mini Thumbnails)
            SizedBox(
              height: 40,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: keriTopModels.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (context, i) {
                  final item = keriTopModels[i];
                  final isSelected = _state.topChoice == item.index;
                  final thumb = KeriAvatarState.topThumbnail(item.index, 1);

                  return GestureDetector(
                    onTap: () => _updateState(_state.copyWith(topChoice: item.index)),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: isSelected ? AppColors.primary : AppColors.surface,
                        borderRadius: BorderRadius.circular(AppRadius.full),
                        border: Border.all(
                          color: isSelected ? AppColors.primary : AppColors.border,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Image.asset(thumb, width: 22, height: 22, fit: BoxFit.contain),
                          const SizedBox(width: 6),
                          Text(
                            item.name.split(' ').first,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: isSelected ? AppColors.neutral : AppColors.primary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 10),

            // 6 Visual Garment Cards with Real Fabric Thumbnails
            Row(
              children: [
                const Text('Pilihan Motif & Warna:', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: AppColors.secondary)),
                const SizedBox(width: 6),
                Text(
                  'Varian #${_state.topStyle}',
                  style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: AppColors.primary),
                ),
              ],
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: 100,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: 6,
                separatorBuilder: (_, _) => const SizedBox(width: 10),
                itemBuilder: (context, i) {
                  final styleIndex = i + 1;
                  final isSelected = _state.topStyle == styleIndex;
                  final thumbAsset = KeriAvatarState.topThumbnail(_state.topChoice, styleIndex);

                  return GestureDetector(
                    onTap: () => _updateState(_state.copyWith(topStyle: styleIndex)),
                    child: Container(
                      width: 82,
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: isSelected ? AppColors.surface : AppColors.neutral,
                        borderRadius: BorderRadius.circular(AppRadius.md),
                        border: Border.all(
                          color: isSelected ? AppColors.primary : AppColors.border,
                          width: isSelected ? 2 : 1,
                        ),
                        boxShadow: [
                          if (isSelected)
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.1),
                              blurRadius: 4,
                              offset: const Offset(0, 2),
                            ),
                        ],
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            width: 58,
                            height: 58,
                            decoration: BoxDecoration(
                              color: AppColors.surface,
                              borderRadius: BorderRadius.circular(AppRadius.sm),
                            ),
                            child: Image.asset(thumbAsset, fit: BoxFit.contain),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Motif #$styleIndex',
                            style: TextStyle(
                              fontSize: 9.5,
                              fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                              color: isSelected ? AppColors.primary : AppColors.secondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ---------------- 3. BOTTOMS SELECTOR ----------------
  Widget _buildBottomsSelector() {
    return KeyedSubtree(
      key: const ValueKey('bottoms_selector'),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 3 Bottom Model Silhouettes
            SizedBox(
              height: 40,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: keriBottomModels.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (context, i) {
                  final item = keriBottomModels[i];
                  final isSelected = _state.bottomChoice == item.index;
                  final thumb = KeriAvatarState.bottomThumbnail(item.index, 1);

                  return GestureDetector(
                    onTap: () => _updateState(_state.copyWith(bottomChoice: item.index)),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: isSelected ? AppColors.primary : AppColors.surface,
                        borderRadius: BorderRadius.circular(AppRadius.full),
                        border: Border.all(
                          color: isSelected ? AppColors.primary : AppColors.border,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Image.asset(thumb, width: 22, height: 22, fit: BoxFit.contain),
                          const SizedBox(width: 6),
                          Text(
                            item.name,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: isSelected ? AppColors.neutral : AppColors.primary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 10),

            // 6 Visual Garment Cards
            Row(
              children: [
                const Text('Pilihan Denim & Warna:', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: AppColors.secondary)),
                const SizedBox(width: 6),
                Text(
                  'Varian #${_state.bottomStyle}',
                  style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: AppColors.primary),
                ),
              ],
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: 100,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: 6,
                separatorBuilder: (_, _) => const SizedBox(width: 10),
                itemBuilder: (context, i) {
                  final styleIndex = i + 1;
                  final isSelected = _state.bottomStyle == styleIndex;
                  final thumbAsset = KeriAvatarState.bottomThumbnail(_state.bottomChoice, styleIndex);

                  return GestureDetector(
                    onTap: () => _updateState(_state.copyWith(bottomStyle: styleIndex)),
                    child: Container(
                      width: 82,
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: isSelected ? AppColors.surface : AppColors.neutral,
                        borderRadius: BorderRadius.circular(AppRadius.md),
                        border: Border.all(
                          color: isSelected ? AppColors.primary : AppColors.border,
                          width: isSelected ? 2 : 1,
                        ),
                        boxShadow: [
                          if (isSelected)
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.1),
                              blurRadius: 4,
                              offset: const Offset(0, 2),
                            ),
                        ],
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            width: 58,
                            height: 58,
                            decoration: BoxDecoration(
                              color: AppColors.surface,
                              borderRadius: BorderRadius.circular(AppRadius.sm),
                            ),
                            child: Image.asset(thumbAsset, fit: BoxFit.contain),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Varian #$styleIndex',
                            style: TextStyle(
                              fontSize: 9.5,
                              fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                              color: isSelected ? AppColors.primary : AppColors.secondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ---------------- 4. FACE & EYES SELECTOR ----------------
  Widget _buildFaceSelector() {
    return KeyedSubtree(
      key: const ValueKey('face_selector'),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 3 Eye Shapes with Real Eye Thumbnail
            Row(
              children: [
                for (final eye in keriEyesShapes) ...[
                  if (eye.index > 1) const SizedBox(width: 8),
                  Expanded(
                    child: GestureDetector(
                      onTap: () => _updateState(_state.copyWith(eyesChoice: eye.index)),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: _state.eyesChoice == eye.index ? AppColors.surface : AppColors.neutral,
                          borderRadius: BorderRadius.circular(AppRadius.md),
                          border: Border.all(
                            color: _state.eyesChoice == eye.index ? AppColors.primary : AppColors.border,
                            width: _state.eyesChoice == eye.index ? 2 : 1,
                          ),
                        ),
                        child: Column(
                          children: [
                            Image.asset(
                              KeriAvatarState.eyesThumbnail(eye.index, _state.eyesColor),
                              height: 28,
                              fit: BoxFit.contain,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              eye.name,
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: _state.eyesChoice == eye.index ? FontWeight.w700 : FontWeight.w500,
                                color: _state.eyesChoice == eye.index ? AppColors.primary : AppColors.secondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 10),

            // 10 Eye Colors
            Row(
              children: [
                const Text('Warna Iris Mata:', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: AppColors.secondary)),
                const SizedBox(width: 6),
                Text(
                  keriEyesColors[_state.eyesColor - 1].name,
                  style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: AppColors.primary),
                ),
              ],
            ),
            const SizedBox(height: 6),
            SizedBox(
              height: 34,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: keriEyesColors.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (context, i) {
                  final swatch = keriEyesColors[i];
                  final isSelected = _state.eyesColor == swatch.index;
                  return _buildColorCircle(
                    color: swatch.color,
                    isSelected: isSelected,
                    onTap: () => _updateState(_state.copyWith(eyesColor: swatch.index)),
                  );
                },
              ),
            ),
            const SizedBox(height: 10),

            // Blush Level Toggle (None, Soft, Radiant)
            Row(
              children: [
                const Text('Rona Pipi (Blush):', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: AppColors.secondary)),
                const SizedBox(width: 10),
                for (int b = 0; b <= 2; b++) ...[
                  if (b > 0) const SizedBox(width: 6),
                  GestureDetector(
                    onTap: () => _updateState(_state.copyWith(blush: b)),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: _state.blush == b ? AppColors.tertiary : AppColors.surface,
                        borderRadius: BorderRadius.circular(AppRadius.full),
                        border: Border.all(
                          color: _state.blush == b ? AppColors.tertiary : AppColors.border,
                        ),
                      ),
                      child: Text(
                        b == 0 ? 'Off' : (b == 1 ? 'Natural' : 'Rosy'),
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: _state.blush == b ? Colors.white : AppColors.primary,
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }

  // ---------------- 5. SKIN SELECTOR ----------------
  Widget _buildSkinSelector() {
    return KeyedSubtree(
      key: const ValueKey('skin_selector'),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Pilih Nada Warna Kulit Avatar:',
              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.secondary),
            ),
            const SizedBox(height: 14),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                for (final tone in keriSkinTones)
                  GestureDetector(
                    onTap: () => _updateState(_state.copyWith(skin: tone.index)),
                    child: Column(
                      children: [
                        Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            color: tone.color,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: _state.skin == tone.index ? AppColors.primary : AppColors.border,
                              width: _state.skin == tone.index ? 3 : 1.5,
                            ),
                            boxShadow: [
                              if (_state.skin == tone.index)
                                BoxShadow(
                                  color: AppColors.primary.withValues(alpha: 0.25),
                                  blurRadius: 6,
                                  offset: const Offset(0, 2),
                                ),
                            ],
                          ),
                          child: _state.skin == tone.index
                              ? const Icon(Icons.check, size: 22, color: AppColors.primary)
                              : null,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          tone.name.split(' ').first,
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: _state.skin == tone.index ? FontWeight.w700 : FontWeight.w500,
                            color: _state.skin == tone.index ? AppColors.primary : AppColors.secondary,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // ---------------- REUSABLE HELPERS ----------------
  Widget _buildColorCircle({
    required Color color,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 34,
        height: 34,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          border: Border.all(
            color: isSelected ? AppColors.primary : const Color(0xFFD0D0CA),
            width: isSelected ? 2.8 : 1,
          ),
          boxShadow: [
            if (isSelected)
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.2),
                blurRadius: 4,
                offset: const Offset(0, 1),
              ),
          ],
        ),
        child: isSelected
            ? Icon(
                Icons.check,
                size: 16,
                color: ThemeData.estimateBrightnessForColor(color) == Brightness.dark
                    ? Colors.white
                    : Colors.black,
              )
            : null,
      ),
    );
  }
}
