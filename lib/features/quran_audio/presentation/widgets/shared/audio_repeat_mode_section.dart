import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../core/constants/quran_metadata.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../../l10n/app_localizations.dart';
import 'audio_selector_button.dart';
import 'audio_settings_logic_mixin.dart';

/// Seamless repeat-mode section for AudioSettingsSheet across all 4 platforms.
///
/// Clearly separates:
/// 1. Continuous reading mode (existing repeat-per-ayah + listen-once switch)
/// 2. Ayah range repeat mode (From Ayah -> To Ayah + range repeat count +
///    optional per-ayah repeat inside the range)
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

  String _continuousRepeatLabel(AppLocalizations l10n, int count) {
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

  String _rangeRepeatLabel(AppLocalizations l10n, int count) {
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

  String _rangePerAyahLabel(AppLocalizations l10n, int count) {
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
          _ModeSegmentBar(
            isRangeMode: effectiveRangeMode,
            continuousLabel: l10n.audioModeContinuous,
            rangeLabel: l10n.audioModeAyahRange,
            fontSize: valueFontSize * 0.9,
            iconSize: iconSize * 0.88,
            radius: cardRadius,
            onChanged: onModeChanged,
          ),
          SizedBox(height: spacing),
        ],
        if (!effectiveRangeMode) ...[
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
            onChanged: onContinuousRepeatChanged,
            labelBuilder: (item) => _continuousRepeatLabel(l10n, item),
          ),
          SizedBox(height: spacing),
          Container(
            padding: EdgeInsets.symmetric(
              horizontal: switchPaddingH,
              vertical: switchPaddingV,
            ),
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
                Switch(
                  value: playOnce,
                  activeTrackColor: AppColors.accentGold.withValues(alpha: 0.5),
                  activeThumbColor: AppColors.accentGold,
                  onChanged: onPlayOnceChanged,
                ),
              ],
            ),
          ),
        ] else ...[
          _buildRangePanel(context, l10n, langCode, isAr),
        ],
      ],
    );
  }

  Widget _buildRangePanel(
    BuildContext context,
    AppLocalizations l10n,
    String langCode,
    bool isAr,
  ) {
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

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Subtle Surah + count context bar
        Container(
          padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 6.h),
          decoration: BoxDecoration(
            color: AppColors.accentGold.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(cardRadius * 0.85),
            border: Border.all(
              color: AppColors.accentGold.withValues(alpha: 0.3),
            ),
          ),
          child: Row(
            children: [
              Icon(
                Icons.menu_book_rounded,
                color: AppColors.accentGold,
                size: iconSize * 0.82,
              ),
              SizedBox(width: 6.w),
              Expanded(
                child: Text(
                  l10n.audioRangeSummary(surahName, selectedCount),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: valueFontSize * 0.86,
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
        SizedBox(height: spacing * 0.8),

        // Side-by-side From Ayah -> To Ayah selectors
        Row(
          children: [
            Expanded(
              child: AudioSelectorButton<int>(
                icon: Icons.first_page_rounded,
                label: l10n.audioRangeFromAyah,
                value: rangeStartAyah,
                items: startOptions,
                height: selectorHeight,
                itemHeight: itemHeight,
                maxHeight: 200.h,
                labelFontSize: labelFontSize,
                valueFontSize: valueFontSize,
                itemFontSize: itemFontSize,
                iconSize: iconSize * 0.9,
                onChanged: onRangeStartAyahChanged,
                labelBuilder: (ayah) =>
                    '${l10n.ayahPrefix} ${_formatNumber(ayah, isAr)}',
              ),
            ),
            SizedBox(width: 8.w),
            Expanded(
              child: AudioSelectorButton<int>(
                icon: Icons.last_page_rounded,
                label: l10n.audioRangeToAyah,
                value: rangeEndAyah,
                items: endOptions,
                height: selectorHeight,
                itemHeight: itemHeight,
                maxHeight: 200.h,
                labelFontSize: labelFontSize,
                valueFontSize: valueFontSize,
                itemFontSize: itemFontSize,
                iconSize: iconSize * 0.9,
                onChanged: onRangeEndAyahChanged,
                labelBuilder: (ayah) =>
                    '${l10n.ayahPrefix} ${_formatNumber(ayah, isAr)}',
              ),
            ),
          ],
        ),
        SizedBox(height: spacing * 0.8),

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
          onChanged: onRangeRepeatCountChanged,
          labelBuilder: (count) => _rangeRepeatLabel(l10n, count),
        ),
        SizedBox(height: spacing * 0.8),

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
          onChanged: onRangePerAyahRepeatChanged,
          labelBuilder: (count) => _rangePerAyahLabel(l10n, count),
        ),
      ],
    );
  }
}

class _ModeSegmentBar extends StatelessWidget {
  final bool isRangeMode;
  final String continuousLabel;
  final String rangeLabel;
  final double fontSize;
  final double iconSize;
  final double radius;
  final ValueChanged<bool> onChanged;

  const _ModeSegmentBar({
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
    return Container(
      padding: EdgeInsets.all(3.r),
      decoration: BoxDecoration(
        color: AppColors.surfaceCream,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: AppColors.accentGold.withValues(alpha: 0.4)),
      ),
      child: Row(
        children: [
          Expanded(
            child: _SegmentOption(
              label: continuousLabel,
              icon: Icons.playlist_play_rounded,
              selected: !isRangeMode,
              fontSize: fontSize,
              iconSize: iconSize,
              radius: radius - 2,
              onTap: () => onChanged(false),
            ),
          ),
          SizedBox(width: 4.w),
          Expanded(
            child: _SegmentOption(
              label: rangeLabel,
              icon: Icons.repeat_on_rounded,
              selected: isRangeMode,
              fontSize: fontSize,
              iconSize: iconSize,
              radius: radius - 2,
              onTap: () => onChanged(true),
            ),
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
  final double radius;
  final VoidCallback onTap;

  const _SegmentOption({
    required this.label,
    required this.icon,
    required this.selected,
    required this.fontSize,
    required this.iconSize,
    required this.radius,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOutCubic,
        padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 7.h),
        decoration: BoxDecoration(
          color: selected ? AppColors.accentGold : Colors.transparent,
          borderRadius: BorderRadius.circular(radius),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: iconSize,
              color: selected ? Colors.white : AppColors.accentGold,
            ),
            SizedBox(width: 5.w),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: fontSize,
                  fontWeight: FontWeight.w600,
                  color: selected ? Colors.white : AppColors.textPrimary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
