import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../core/constants/reciter_catalog.dart';
import '../../../../../core/network/audio_download_manager.dart';
import '../../../../../core/services/audio_preferences_service.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/utils/reciter_localization.dart';
import '../../../../../l10n/app_localizations.dart';
import '../../bloc/audio_bloc.dart';
import '../shared/audio_repeat_mode_section.dart';
import '../shared/audio_selector_button.dart';
import '../shared/audio_settings_logic_mixin.dart';
import '../shared/listening_only_notice_banner.dart';
import '../shared/reciter_picker_modal.dart';
import '../shared/surah_download_status_card.dart';

// ─── Public API ─────────────────────────────────────────────────────────────

/// Shows the unified audio settings bottom sheet for mobile.
///
/// [verseId] – if provided, tapping "ابدأ الاستماع" will play that verse.
///              Pass null to only show reciter/repeat settings without triggering play.
void showAudioSettingsSheetMobile(BuildContext context, {int? verseId}) {
  final audioBloc = context.read<AudioBloc>();
  final audioPrefs = context.read<AudioPreferencesService>();
  final isAr = Localizations.localeOf(context).languageCode == 'ar';

  showModalBottomSheet(
    context: context,
    backgroundColor: AppColors.cardCream,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24.r)),
    ),
    isScrollControlled: true,
    builder: (_) => Directionality(
      textDirection: isAr ? TextDirection.rtl : TextDirection.ltr,
      child: MultiBlocProvider(
        providers: [BlocProvider.value(value: audioBloc)],
        child: _AudioSettingsSheetContent(
          verseId: verseId,
          audioPrefs: audioPrefs,
        ),
      ),
    ),
  );
}

// ─── Sheet Content ──────────────────────────────────────────────────────────

class _AudioSettingsSheetContent extends StatefulWidget {
  final int? verseId;
  final AudioPreferencesService audioPrefs;

  const _AudioSettingsSheetContent({
    required this.verseId,
    required this.audioPrefs,
  });

  @override
  State<_AudioSettingsSheetContent> createState() =>
      _AudioSettingsSheetContentState();
}

class _AudioSettingsSheetContentState extends State<_AudioSettingsSheetContent>
    with AudioSettingsLogicMixin<_AudioSettingsSheetContent> {
  @override
  int? get initialVerseId => widget.verseId;

  @override
  void initState() {
    super.initState();
    initAudioSettingsState();
  }

  @override
  Widget build(BuildContext context) {
    final categories = AudioDownloadManager.reciterCategories.keys.toList();
    final reciters = recitersForCategory;
    final supportsTimings = selectedReciterSupportsTiming;

    return SafeArea(
      top: false,
      maintainBottomViewPadding: true,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.85,
        ),
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(20.w, 8.h, 20.w, 16.h),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // ── Drag handle
              Center(
                child: Container(
                  width: 48.w,
                  height: 4.h,
                  margin: EdgeInsets.only(bottom: 12.h),
                  decoration: BoxDecoration(
                    color: AppColors.accentGold,
                    borderRadius: BorderRadius.circular(2.r),
                  ),
                ),
              ),
              // ── Title
              Center(
                child: Text(
                  AppLocalizations.of(context)!.audioSettingsTitle,
                  style: TextStyle(
                    fontSize: 19.sp,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              SizedBox(height: 14.h),

              // ── Category Selector
              AudioSelectorButton<String>(
                icon: Icons.category_rounded,
                label: AppLocalizations.of(context)!.audioTypeLabel,
                value: selectedCategory,
                items: categories,
                height: 48.h,
                itemHeight: 42.h,
                maxHeight: 210.h,
                labelFontSize: 10.sp,
                valueFontSize: 14.sp,
                itemFontSize: 14.5.sp,
                iconSize: 18.sp,
                onChanged: (val) => onCategoryChanged(val),
                labelBuilder: (item) =>
                    ReciterLocalization.localize(context, item),
              ),
              SizedBox(height: 10.h),

              // ── Reciter Selector
              AudioSelectorButton<String>(
                icon: Icons.mic_rounded,
                label: AppLocalizations.of(context)!.audioReciterLabel,
                value: selectedReciter,
                items: reciters,
                height: 48.h,
                itemHeight: 42.h,
                maxHeight: 190.h,
                labelFontSize: 10.sp,
                valueFontSize: 14.sp,
                itemFontSize: 14.5.sp,
                iconSize: 18.sp,
                onTap: (selectedCategory == 'مرتل')
                    ? () async {
                        final chosen = await ReciterPickerModal.show(
                          context: context,
                          selectedCategory: selectedCategory,
                          selectedReciter: selectedReciter,
                          reciters: reciters,
                          audioPrefs: widget.audioPrefs,
                        );
                        if (chosen != null) {
                          onReciterChanged(chosen);
                        }
                      }
                    : null,
                onChanged: (val) => onReciterChanged(val),
                labelBuilder: (item) =>
                    ReciterLocalization.localize(context, item),
              ),
              if (!supportsTimings) ...[
                SizedBox(height: 8.h),
                ListeningOnlyNoticeBanner(
                  margin: EdgeInsets.zero,
                  compact: true,
                  reciterName: selectedReciter,
                  reciterPath: ReciterCatalog.getReciterPath(
                    selectedCategory,
                    selectedReciter,
                  ),
                  surahNumber: targetSurah,
                ),
              ],
              SizedBox(height: 10.h),

              // ── Repeat Mode Section (Continuous vs Ayah Range)
              AudioRepeatModeSection(
                supportsVerseTimings: supportsTimings,
                isRangeMode: isRangeMode,
                surahNumber: targetSurah,
                totalAyahsInSurah: totalAyahsInSurah,
                continuousRepeatCount: selectedRepeatCount,
                playOnce: playOnce,
                rangeStartAyah: rangeStartAyah,
                rangeEndAyah: rangeEndAyah,
                rangeRepeatCount: rangeRepeatCount,
                rangePerAyahRepeat: rangePerAyahRepeat,
                onModeChanged: onRepeatModeChanged,
                onContinuousRepeatChanged: onContinuousRepeatChanged,
                onPlayOnceChanged: onPlayOnceChanged,
                onRangeStartAyahChanged: onRangeStartAyahChanged,
                onRangeEndAyahChanged: onRangeEndAyahChanged,
                onRangeRepeatCountChanged: onRangeRepeatCountChanged,
                onRangePerAyahRepeatChanged: onRangePerAyahRepeatChanged,
                selectorHeight: 48.h,
                itemHeight: 34.h,
                maxMenuHeight: 132.h,
                labelFontSize: 10.sp,
                valueFontSize: 14.sp,
                itemFontSize: 14.5.sp,
                iconSize: 18.sp,
                switchTitleFontSize: 14.sp,
                switchIconSize: 20.sp,
                switchPaddingH: 12.w,
                switchPaddingV: 2.h,
                cardRadius: 10.r,
                spacing: 10.h,
              ),
              if (!kIsWeb) ...[
                SizedBox(height: 10.h),
                // ── Download Status & 1-Tap Offline Download
                SurahDownloadStatusCard(
                  surahNumber: targetSurah,
                  category: selectedCategory,
                  reciterKey: selectedReciter,
                ),
              ],
              SizedBox(height: 12.h),

              // ── Play / Apply button
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.accentGold,
                  foregroundColor: Colors.white,
                  padding: EdgeInsets.symmetric(vertical: 13.h),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12.r),
                  ),
                  elevation: 0,
                ),
                icon: Icon(
                  widget.verseId != null
                      ? Icons.play_arrow_rounded
                      : Icons.check_rounded,
                  size: 22.sp,
                ),
                label: Text(
                  widget.verseId != null
                      ? AppLocalizations.of(context)!.audioStartListening
                      : AppLocalizations.of(context)!.audioSaveSettings,
                  style: TextStyle(
                    fontSize: 16.sp,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                onPressed: applyAndPlay,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
