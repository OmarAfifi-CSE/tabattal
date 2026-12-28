import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../core/constants/quran_metadata.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../../l10n/app_localizations.dart';
import 'audio_selector_button.dart';
import 'audio_settings_logic_mixin.dart';

/// Seamless 120 FPS repeat-mode section for AudioSettingsSheet across all 4 platforms.
///
/// Clearly separates:
/// 1. Continuous reading mode (existing repeat-per-ayah + listen-once switch)
/// 2. Ayah range repeat mode (unified range card with From Ayah -> To Ayah,
///    range repeat count, and optional per-ayah repeat inside the range)
class AudioRepeatModeSection extends StatelessWidget {
  final bool supportsVerseTimings;
  final bool isRangeMode;
  final int surahNumber;
  final int totalAyahsInSurah;
  final int continuousRepeatCount;
  final bool playOnce;
  final int rangeStartAyah;
  final int rangeEndAyah;
  final int rangeRepeatCount;
  final int rangePerAyahRepeat;

  final ValueChanged<bool> onModeChanged;
  final ValueChanged<int> onContinuousRepeatChanged;
  final ValueChanged<bool> onPlayOnceChanged;
  final ValueChanged<int> onRangeStartAyahChanged;
  final ValueChanged<int> onRangeEndAyahChanged;
  final ValueChanged<int> onRangeRepeatCountChanged;
  final ValueChanged<int> onRangePerAyahRepeatChanged;

  final double selectorHeight;
  final double itemHeight;
  final double maxMenuHeight;
  final double labelFontSize;
  final double valueFontSize;
  final double itemFontSize;
  final double iconSize;
  final double switchTitleFontSize;
  final double switchIconSize;
  final double switchPaddingH;
  final double switchPaddingV;
  final double cardRadius;
  final double spacing;

  const AudioRepeatModeSection({
    super.key,
    required this.supportsVerseTimings,
    required this.isRangeMode,
    required this.surahNumber,
    required this.totalAyahsInSurah,
    required this.continuousRepeatCount,
    required this.playOnce,
    required this.rangeStartAyah,
    required this.rangeEndAyah,
    required this.rangeRepeatCount,
    required this.rangePerAyahRepeat,
    required this.onModeChanged,
    required this.onContinuousRepeatChanged,
    required this.onPlayOnceChanged,
    required this.onRangeStartAyahChanged,
    required this.onRangeEndAyahChanged,
    required this.onRangeRepeatCountChanged,
    required this.onRangePerAyahRepeatChanged,
    required this.selectorHeight,
    required this.itemHeight,
    required this.maxMenuHeight,
    required this.labelFontSize,
    required this.valueFontSize,
    required this.itemFontSize,
    required this.iconSize,
    required this.switchTitleFontSize,
    required this.switchIconSize,
    required this.switchPaddingH,
    required this.switchPaddingV,
    required this.cardRadius,
    required this.spacing,
  });

  static String _formatNumber(int value, bool isAr) {
    final s = value.toString();
    if (!isAr) return s;
    const arabicDigits = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];
    final buffer = StringBuffer();
    for (int i = 0; i < s.length; i++) {
      final code = s.codeUnitAt(i);
      if (code >= 48 && code <= 57) {
        buffer.write(arabicDigits[code - 48]);
      } else {
        buffer.writeCharCode(code);
      }
    }
    return buffer.toString();
  }

  static String _continuousRepeatLabel(AppLocalizations l10n, int count) {
    switch (count) {
      case -1:
        return l10n.audioRepeatContinuous;
      case 0:
        return l10n.audioRepeatNone;
      case 2:
        return l10n.audioRepeatTwice;
      case 3:
        return l10n.audioRepeatThrice;
      default:
        return l10n.audioRepeatNone;
    }
  }

  static String _rangeRepeatLabel(AppLocalizations l10n, int count) {
    switch (count) {
      case -1:
        return l10n.audioRangeRepeatContinuous;
      case 1:
        return l10n.audioRangeRepeatOnce;
      case 2:
        return l10n.audioRepeatTwice;
      case 3:
        return l10n.audioRepeatThrice;
      default:
        return l10n.audioRangeRepeatTimes(count);
    }
  }

  static String _rangePerAyahLabel(AppLocalizations l10n, int count) {
    switch (count) {
      case 0:
        return l10n.audioRangePerAyahOnce;
      case 2:
        return l10n.audioRepeatTwice;
      case 3:
        return l10n.audioRepeatThrice;
      default:
        return l10n.audioRangeRepeatTimes(count);
    }
  }

  /// Top-anchored layoutBuilder so [AnimatedSize] immediately targets the
  /// incoming child's exact height on frame 0 without waiting for the taller
  /// outgoing panel to unmount, eliminating collapse stalls and center jumps.
  static Widget _topAlignedSwitcherLayout(
    Widget? currentChild,
    List<Widget> previousChildren,
  ) {
    return Stack(
      alignment: Alignment.topCenter,
      clipBehavior: Clip.none,
      children: [
        for (final prev in previousChildren)
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: IgnorePointer(child: prev),
          ),
        ?currentChild,
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final langCode = Localizations.localeOf(context).languageCode;
    final isAr = langCode == 'ar';
    final effectiveRangeMode = supportsVerseTimings && isRangeMode;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (supportsVerseTimings) ...[
          RepaintBoundary(
            child: _ModeSegmentBar(
              height: selectorHeight,
              isRangeMode: effectiveRangeMode,
              continuousLabel: l10n.audioModeContinuous,
              rangeLabel: l10n.audioModeAyahRange,
              fontSize: valueFontSize,
              iconSize: iconSize * 0.9,
              radius: cardRadius,
              onChanged: onModeChanged,
            ),
          ),
          SizedBox(height: spacing),
        ],
        AnimatedSize(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          clipBehavior: Clip.hardEdge,
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 180),
            reverseDuration: const Duration(milliseconds: 130),
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeInCubic,
            layoutBuilder: _topAlignedSwitcherLayout,
            transitionBuilder: (child, animation) =>
                FadeTransition(opacity: animation, child: child),
            child: !effectiveRangeMode
                ? RepaintBoundary(
                    key: const ValueKey('continuous_mode_panel'),
                    child: _ContinuousModePanel(
                      l10n: l10n,
                      continuousRepeatCount: continuousRepeatCount,
                      playOnce: playOnce,
                      selectorHeight: selectorHeight,
                      itemHeight: itemHeight,
                      maxMenuHeight: maxMenuHeight,
                      labelFontSize: labelFontSize,
                      valueFontSize: valueFontSize,
                      itemFontSize: itemFontSize,
                      iconSize: iconSize,
                      switchTitleFontSize: switchTitleFontSize,
                      switchIconSize: switchIconSize,
                      switchPaddingH: switchPaddingH,
                      cardRadius: cardRadius,
                      spacing: spacing,
                      onContinuousRepeatChanged: onContinuousRepeatChanged,
                      onPlayOnceChanged: onPlayOnceChanged,
                    ),
                  )
                : RepaintBoundary(
                    key: const ValueKey('range_mode_panel'),
                    child: _RangeModePanel(
                      l10n: l10n,
                      langCode: langCode,
                      isAr: isAr,
                      surahNumber: surahNumber,
                      totalAyahsInSurah: totalAyahsInSurah,
                      rangeStartAyah: rangeStartAyah,
                      rangeEndAyah: rangeEndAyah,
                      rangeRepeatCount: rangeRepeatCount,
                      rangePerAyahRepeat: rangePerAyahRepeat,
                      selectorHeight: selectorHeight,
                      itemHeight: itemHeight,
                      labelFontSize: labelFontSize,
                      valueFontSize: valueFontSize,
                      itemFontSize: itemFontSize,
                      iconSize: iconSize,
                      cardRadius: cardRadius,
                      spacing: spacing,
                      onRangeStartAyahChanged: onRangeStartAyahChanged,
                      onRangeEndAyahChanged: onRangeEndAyahChanged,
                      onRangeRepeatCountChanged: onRangeRepeatCountChanged,
                      onRangePerAyahRepeatChanged: onRangePerAyahRepeatChanged,
                    ),
                  ),
          ),
        ),
      ],
    );
  }
}

class _ContinuousModePanel extends StatelessWidget {
  final AppLocalizations l10n;
  final int continuousRepeatCount;
  final bool playOnce;
  final double selectorHeight;
  final double itemHeight;
  final double maxMenuHeight;
  final double labelFontSize;
  final double valueFontSize;
  final double itemFontSize;
  final double iconSize;
  final double switchTitleFontSize;
  final double switchIconSize;
  final double switchPaddingH;
  final double cardRadius;
  final double spacing;
  final ValueChanged<int> onContinuousRepeatChanged;
  final ValueChanged<bool> onPlayOnceChanged;

  const _ContinuousModePanel({
    required this.l10n,
    required this.continuousRepeatCount,
    required this.playOnce,
    required this.selectorHeight,
    required this.itemHeight,
    required this.maxMenuHeight,
    required this.labelFontSize,
    required this.valueFontSize,
    required this.itemFontSize,
    required this.iconSize,
    required this.switchTitleFontSize,
    required this.switchIconSize,
    required this.switchPaddingH,
    required this.cardRadius,
    required this.spacing,
    required this.onContinuousRepeatChanged,
    required this.onPlayOnceChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AudioSelectorButton<int>(
          icon: Icons.repeat_rounded,
          label: l10n.audioRepeatLabel,
          value: continuousRepeatCount,
          items: AudioSettingsLogicMixin.continuousRepeatOptions,
          height: selectorHeight,
          itemHeight: itemHeight,
          maxHeight: maxMenuHeight,
          labelFontSize: labelFontSize,
          valueFontSize: valueFontSize,
          itemFontSize: itemFontSize,
          iconSize: iconSize,
          borderRadius: cardRadius,
          onChanged: onContinuousRepeatChanged,
          labelBuilder: (item) =>
              AudioRepeatModeSection._continuousRepeatLabel(l10n, item),
        ),
        SizedBox(height: spacing),
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => onPlayOnceChanged(!playOnce),
          child: Container(
            key: const ValueKey('audio_listen_once_card'),
            height: selectorHeight,
            padding: EdgeInsets.symmetric(horizontal: switchPaddingH),
            decoration: BoxDecoration(
              color: AppColors.surfaceCream,
              borderRadius: BorderRadius.circular(cardRadius),
              border: Border.all(
                color: AppColors.accentGold.withValues(alpha: 0.4),
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Row(
                    children: [
                      Icon(
                        Icons.play_circle_outline_rounded,
                        color: AppColors.accentGold,
                        size: switchIconSize,
                      ),
                      SizedBox(width: 8.w),
                      Flexible(
                        child: Text(
                          l10n.menuListenOnce,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: switchTitleFontSize,
                            color: AppColors.textPrimary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Transform.scale(
                  key: const ValueKey('audio_listen_once_switch_scale'),
                  scale: 0.80,
                  alignment: AlignmentDirectional.centerEnd,
                  child: Switch(
                    value: playOnce,
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    activeTrackColor: AppColors.accentGold.withValues(
                      alpha: 0.5,
                    ),
                    activeThumbColor: AppColors.accentGold,
                    onChanged: onPlayOnceChanged,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _RangeModePanel extends StatelessWidget {
  final AppLocalizations l10n;
  final String langCode;
  final bool isAr;
  final int surahNumber;
  final int totalAyahsInSurah;
  final int rangeStartAyah;
  final int rangeEndAyah;
  final int rangeRepeatCount;
  final int rangePerAyahRepeat;
  final double selectorHeight;
  final double itemHeight;
  final double labelFontSize;
  final double valueFontSize;
  final double itemFontSize;
  final double iconSize;
  final double cardRadius;
  final double spacing;
  final ValueChanged<int> onRangeStartAyahChanged;
  final ValueChanged<int> onRangeEndAyahChanged;
  final ValueChanged<int> onRangeRepeatCountChanged;
  final ValueChanged<int> onRangePerAyahRepeatChanged;

  const _RangeModePanel({
    required this.l10n,
    required this.langCode,
    required this.isAr,
    required this.surahNumber,
    required this.totalAyahsInSurah,
    required this.rangeStartAyah,
    required this.rangeEndAyah,
    required this.rangeRepeatCount,
    required this.rangePerAyahRepeat,
    required this.selectorHeight,
    required this.itemHeight,
    required this.labelFontSize,
    required this.valueFontSize,
    required this.itemFontSize,
    required this.iconSize,
    required this.cardRadius,
    required this.spacing,
    required this.onRangeStartAyahChanged,
    required this.onRangeEndAyahChanged,
    required this.onRangeRepeatCountChanged,
    required this.onRangePerAyahRepeatChanged,
  });

  @override
  Widget build(BuildContext context) {
    final surahName = QuranMetadata.getSurahNameForLocale(
      langCode,
      surahNumber,
    );
    final selectedCount = (rangeEndAyah - rangeStartAyah + 1).clamp(
      1,
      totalAyahsInSurah,
    );
    final startOptions = List<int>.generate(totalAyahsInSurah, (i) => i + 1);
    final endOptions = List<int>.generate(
      totalAyahsInSurah - rangeStartAyah + 1,
      (i) => rangeStartAyah + i,
    );
    final startStr = AudioRepeatModeSection._formatNumber(rangeStartAyah, isAr);
    final endStr = AudioRepeatModeSection._formatNumber(rangeEndAyah, isAr);
    final spanText = rangeStartAyah == rangeEndAyah
        ? startStr
        : '$startStr – $endStr';
    final innerSpacing = spacing * 0.8;

    return Container(
      padding: EdgeInsets.all(10.r),
      decoration: BoxDecoration(
        color: AppColors.accentGold.withValues(alpha: 0.055),
        borderRadius: BorderRadius.circular(cardRadius + 2),
        border: Border.all(
          color: AppColors.accentGold.withValues(alpha: 0.28),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Clean inline Surah + range badge header (anchors all range controls)
          Padding(
            padding: EdgeInsets.symmetric(horizontal: 2.w),
            child: Row(
              children: [
                Icon(
                  Icons.menu_book_rounded,
                  color: AppColors.accentGold,
                  size: iconSize * 0.85,
                ),
                SizedBox(width: 6.w),
                Expanded(
                  child: Text(
                    l10n.audioRangeSummary(surahName, selectedCount),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: valueFontSize * 0.88,
                      color: AppColors.textPrimary,
                      fontWeight: FontWeight.w700,
                      height: 1.25,
                    ),
                  ),
                ),
                SizedBox(width: 6.w),
                Container(
                  padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 2.h),
                  decoration: BoxDecoration(
                    color: AppColors.accentGold.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(20.r),
                    border: Border.all(
                      color: AppColors.accentGold.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Text(
                    spanText,
                    style: TextStyle(
                      fontSize: labelFontSize * 1.12,
                      color: AppColors.accentGold,
                      fontWeight: FontWeight.w700,
                      height: 1.25,
                    ),
                  ),
                ),
              ],
            ),
          ),
          SizedBox(height: innerSpacing),

          // Side-by-side From Ayah -> To Ayah selectors with unified directional icons
          Row(
            children: [
              Expanded(
                child: AudioSelectorButton<int>(
                  icon: Icons.start_rounded,
                  flipIconInRtl: true,
                  label: l10n.audioRangeFromAyah,
                  value: rangeStartAyah,
                  items: startOptions,
                  height: selectorHeight,
                  itemHeight: itemHeight,
                  maxHeight: 200.h,
                  labelFontSize: labelFontSize,
                  valueFontSize: valueFontSize * 0.93,
                  itemFontSize: itemFontSize,
                  iconSize: iconSize * 0.88,
                  borderRadius: cardRadius,
                  horizontalPadding: 10.w,
                  labelValueGap: 3.h,
                  onChanged: onRangeStartAyahChanged,
                  labelBuilder: (ayah) =>
                      '${l10n.ayahPrefix} ${AudioRepeatModeSection._formatNumber(ayah, isAr)}',
                ),
              ),
              Padding(
                padding: EdgeInsets.symmetric(horizontal: 5.w),
                child: Icon(
                  Icons.arrow_forward_rounded,
                  size: iconSize * 0.78,
                  color: AppColors.accentGold.withValues(alpha: 0.72),
                ),
              ),
              Expanded(
                child: AudioSelectorButton<int>(
                  icon: Icons.keyboard_tab_rounded,
                  label: l10n.audioRangeToAyah,
                  value: rangeEndAyah,
                  items: endOptions,
                  height: selectorHeight,
                  itemHeight: itemHeight,
                  maxHeight: 200.h,
                  labelFontSize: labelFontSize,
                  valueFontSize: valueFontSize * 0.93,
                  itemFontSize: itemFontSize,
                  iconSize: iconSize * 0.88,
                  borderRadius: cardRadius,
                  horizontalPadding: 10.w,
                  labelValueGap: 3.h,
                  onChanged: onRangeEndAyahChanged,
                  labelBuilder: (ayah) =>
                      '${l10n.ayahPrefix} ${AudioRepeatModeSection._formatNumber(ayah, isAr)}',
                ),
              ),
            ],
          ),
          SizedBox(height: innerSpacing),

          // Repeat entire range count
          AudioSelectorButton<int>(
            icon: Icons.repeat_rounded,
            label: l10n.audioRangeRepeatLabel,
            value: rangeRepeatCount,
            items: AudioSettingsLogicMixin.rangeRepeatOptions,
            height: selectorHeight,
            itemHeight: itemHeight,
            maxHeight: 190.h,
            labelFontSize: labelFontSize,
            valueFontSize: valueFontSize,
            itemFontSize: itemFontSize,
            iconSize: iconSize,
            borderRadius: cardRadius,
            onChanged: onRangeRepeatCountChanged,
            labelBuilder: (count) =>
                AudioRepeatModeSection._rangeRepeatLabel(l10n, count),
          ),
          SizedBox(height: innerSpacing),

          // Optional per-ayah repeat inside the range
          AudioSelectorButton<int>(
            icon: Icons.repeat_one_rounded,
            label: l10n.audioRangePerAyahRepeatLabel,
            value: rangePerAyahRepeat,
            items: AudioSettingsLogicMixin.rangePerAyahRepeatOptions,
            height: selectorHeight,
            itemHeight: itemHeight,
            maxHeight: 150.h,
            labelFontSize: labelFontSize,
            valueFontSize: valueFontSize,
            itemFontSize: itemFontSize,
            iconSize: iconSize,
            borderRadius: cardRadius,
            onChanged: onRangePerAyahRepeatChanged,
            labelBuilder: (count) =>
                AudioRepeatModeSection._rangePerAyahLabel(l10n, count),
          ),
        ],
      ),
    );
  }
}

/// GPU-composited sliding pill mode switcher (zero per-frame BoxShadow
/// interpolation; single static pill slides smoothly via [AnimatedAlign]).
class _ModeSegmentBar extends StatelessWidget {
  final double height;
  final bool isRangeMode;
  final String continuousLabel;
  final String rangeLabel;
  final double fontSize;
  final double iconSize;
  final double radius;
  final ValueChanged<bool> onChanged;

  const _ModeSegmentBar({
    required this.height,
    required this.isRangeMode,
    required this.continuousLabel,
    required this.rangeLabel,
    required this.fontSize,
    required this.iconSize,
    required this.radius,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final innerRadius = (radius - 2.5).clamp(4.0, 20.0);

    return Container(
      key: const ValueKey('audio_mode_segment_bar'),
      height: height,
      padding: EdgeInsets.all(3.r),
      decoration: BoxDecoration(
        color: AppColors.surfaceCream,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: AppColors.accentGold.withValues(alpha: 0.4)),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          // Layer 1: Single static GPU-cached active indicator pill gliding smoothly
          AnimatedAlign(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOutCubic,
            alignment: isRangeMode
                ? AlignmentDirectional.centerEnd
                : AlignmentDirectional.centerStart,
            child: FractionallySizedBox(
              widthFactor: 0.5,
              heightFactor: 1.0,
              child: RepaintBoundary(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: AppColors.accentGold,
                    borderRadius: BorderRadius.circular(innerRadius),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.accentGold.withValues(alpha: 0.2),
                        blurRadius: 6,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),

          // Layer 2: Interactive segment labels
          Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: _SegmentOption(
                  label: continuousLabel,
                  icon: Icons.playlist_play_rounded,
                  selected: !isRangeMode,
                  fontSize: fontSize,
                  // Optical compensation: playlist_play_rounded fills ~58% of
                  // its 24dp box vs ~83% for repeat_on_rounded.
                  iconSize: iconSize * 1.38,
                  onTap: () => onChanged(false),
                ),
              ),
              Expanded(
                child: _SegmentOption(
                  label: rangeLabel,
                  icon: Icons.repeat_on_rounded,
                  selected: isRangeMode,
                  fontSize: fontSize,
                  iconSize: iconSize,
                  onTap: () => onChanged(true),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SegmentOption extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final double fontSize;
  final double iconSize;
  final VoidCallback onTap;

  const _SegmentOption({
    required this.label,
    required this.icon,
    required this.selected,
    required this.fontSize,
    required this.iconSize,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final textColor = selected ? Colors.white : AppColors.textPrimary;
    final iconColor = selected ? Colors.white : AppColors.accentGold;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 6.w),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: iconSize, color: iconColor),
            SizedBox(width: 5.w),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: fontSize,
                  fontWeight: FontWeight.w600,
                  height: 1.2,
                  color: textColor,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
