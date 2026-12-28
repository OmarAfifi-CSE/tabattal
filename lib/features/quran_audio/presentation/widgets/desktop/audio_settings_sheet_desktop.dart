import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../core/bloc/volume/app_volume_cubit.dart';
import '../../../../../core/bloc/volume/app_volume_state.dart';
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

/// Shows the unified audio settings bottom sheet for desktop.
///
/// [verseId] – if provided, tapping "ابدأ الاستماع" will play that verse.
///              Pass null to only show reciter/repeat settings without triggering play.
void showAudioSettingsSheetDesktop(BuildContext context, {int? verseId}) {
  final audioBloc = context.read<AudioBloc>();
  final audioPrefs = context.read<AudioPreferencesService>();
  final appVolumeCubit = context.read<AppVolumeCubit>();
  final isAr = Localizations.localeOf(context).languageCode == 'ar';
  final isLandscape =
      MediaQuery.sizeOf(context).width > MediaQuery.sizeOf(context).height;

  if (isLandscape) {
    showDialog(
      context: context,
      builder: (_) => Dialog(
        backgroundColor: AppColors.cardCream,
        insetPadding: EdgeInsets.symmetric(horizontal: 24.w, vertical: 24.h),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20.r),
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: 480.w,
            maxHeight: math.min(
              760.h,
              MediaQuery.sizeOf(context).height * 0.92,
            ),
          ),
          child: Directionality(
            textDirection: isAr ? TextDirection.rtl : TextDirection.ltr,
            child: MultiBlocProvider(
              providers: [
                BlocProvider.value(value: audioBloc),
                BlocProvider.value(value: appVolumeCubit),
              ],
              child: _AudioSettingsSheetContent(
                verseId: verseId,
                audioPrefs: audioPrefs,
              ),
            ),
          ),
        ),
      ),
    );
  } else {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.cardCream,
      constraints: BoxConstraints(maxWidth: 480.w),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24.r)),
      ),
      isScrollControlled: true,
      builder: (_) => Directionality(
        textDirection: isAr ? TextDirection.rtl : TextDirection.ltr,
        child: MultiBlocProvider(
          providers: [
            BlocProvider.value(value: audioBloc),
            BlocProvider.value(value: appVolumeCubit),
          ],
          child: _AudioSettingsSheetContent(
            verseId: verseId,
            audioPrefs: audioPrefs,
          ),
        ),
      ),
    );
  }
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
    final isLandscape =
        MediaQuery.sizeOf(context).width > MediaQuery.sizeOf(context).height;
    final supportsTimings = selectedReciterSupportsTiming;
    final dividerColor = AppColors.accentGold.withValues(alpha: 0.16);
    final hPad = (isLandscape ? 16.0 : 20.0).w;

    return SafeArea(
      top: false,
      maintainBottomViewPadding: true,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: isLandscape
              ? math.min(740.h, MediaQuery.sizeOf(context).height * 0.90)
              : MediaQuery.sizeOf(context).height * 0.88,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // ── Pinned Header
            Padding(
              padding: EdgeInsets.fromLTRB(
                hPad,
                (isLandscape ? 12.0 : 8.0).h,
                hPad,
                (isLandscape ? 10.0 : 12.0).h,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (!isLandscape)
                    Center(
                      child: Container(
                        width: 48.w,
                        height: 4.h,
                        margin: EdgeInsets.only(bottom: 10.h),
                        decoration: BoxDecoration(
                          color: AppColors.accentGold,
                          borderRadius: BorderRadius.circular(2.r),
                        ),
                      ),
                    ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      if (isLandscape) SizedBox(width: 24.w),
                      Expanded(
                        child: Text(
                          AppLocalizations.of(context)!.audioSettingsTitle,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: (isLandscape ? 17.0 : 24.0).sp,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                      if (isLandscape)
                        GestureDetector(
                          onTap: () => Navigator.pop(context),
                          child: Container(
                            padding: EdgeInsets.all(4.r),
                            decoration: BoxDecoration(
                              color: AppColors.textPrimary.withValues(
                                alpha: 0.06,
                              ),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              Icons.close,
                              color: AppColors.inkBrown,
                              size: 16.sp,
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            Divider(height: 1, thickness: 1, color: dividerColor),

            // ── Scrollable Structured Settings Body
            Flexible(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                padding: EdgeInsets.fromLTRB(
                  hPad,
                  (isLandscape ? 12.0 : 14.0).h,
                  hPad,
                  (isLandscape ? 12.0 : 14.0).h,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // ── Group 1: Recitation Style & Reciter
                    AudioSelectorButton<String>(
                      icon: Icons.category_rounded,
                      label: AppLocalizations.of(context)!.audioTypeLabel,
                      value: selectedCategory,
                      items: categories,
                      height: (isLandscape ? 52.0 : 60.0).h,
                      itemHeight: (isLandscape ? 38.0 : 46.0).h,
                      maxHeight: 180.h,
                      labelFontSize: (isLandscape ? 12.0 : 15.0).sp,
                      valueFontSize: (isLandscape ? 14.5 : 18.0).sp,
                      itemFontSize: (isLandscape ? 15.0 : 18.5).sp,
                      iconSize: (isLandscape ? 20.0 : 26.0).sp,
                      borderRadius: 14.r,
                      onChanged: (val) => onCategoryChanged(val),
                      labelBuilder: (item) =>
                          ReciterLocalization.localize(context, item),
                    ),
                    SizedBox(height: (isLandscape ? 8.0 : 10.0).h),
                    AudioSelectorButton<String>(
                      icon: Icons.mic_rounded,
                      label: AppLocalizations.of(context)!.audioReciterLabel,
                      value: selectedReciter,
                      items: reciters,
                      height: (isLandscape ? 52.0 : 60.0).h,
                      itemHeight: (isLandscape ? 38.0 : 46.0).h,
                      maxHeight: 180.h,
                      labelFontSize: (isLandscape ? 12.0 : 15.0).sp,
                      valueFontSize: (isLandscape ? 14.5 : 18.0).sp,
                      itemFontSize: (isLandscape ? 15.0 : 18.5).sp,
                      iconSize: (isLandscape ? 20.0 : 26.0).sp,
                      borderRadius: 14.r,
                      onTap: (selectedCategory == 'مرتل')
                          ? () async {
                              final chosen =
                                  await ReciterPickerModal.showAsDialog(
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

                    Divider(
                      height: (isLandscape ? 22.0 : 26.0).h,
                      thickness: 1,
                      color: dividerColor,
                    ),

                    // ── Group 2: Playback & Repeat Mode (Continuous vs Ayah Range)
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
                      selectorHeight: (isLandscape ? 52.0 : 60.0).h,
                      itemHeight: (isLandscape ? 32.0 : 38.0).h,
                      maxMenuHeight: 140.h,
                      labelFontSize: (isLandscape ? 12.0 : 15.0).sp,
                      valueFontSize: (isLandscape ? 14.5 : 18.0).sp,
                      itemFontSize: (isLandscape ? 14.5 : 17.0).sp,
                      iconSize: (isLandscape ? 20.0 : 26.0).sp,
                      switchTitleFontSize: (isLandscape ? 15.0 : 19.0).sp,
                      switchIconSize: (isLandscape ? 22.0 : 28.0).sp,
                      switchPaddingH: (isLandscape ? 14.0 : 18.0).w,
                      switchPaddingV: (isLandscape ? 6.0 : 10.0).h,
                      cardRadius: 14.r,
                      spacing: (isLandscape ? 10.0 : 14.0).h,
                    ),

                    Divider(
                      height: (isLandscape ? 22.0 : 26.0).h,
                      thickness: 1,
                      color: dividerColor,
                    ),

                    // ── Group 3: App Volume & Offline Download Status
                    BlocBuilder<AppVolumeCubit, AppVolumeState>(
                      builder: (context, volumeState) {
                        final isMuted =
                            volumeState.isMuted || volumeState.volume == 0.0;
                        final percent = (volumeState.volume * 100).round();
                        return Container(
                          padding: EdgeInsets.symmetric(
                            horizontal: (isLandscape ? 14.0 : 18.0).w,
                            vertical: (isLandscape ? 6.0 : 10.0).h,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.surfaceCream,
                            borderRadius: BorderRadius.circular(14.r),
                            border: Border.all(
                              color: AppColors.accentGold.withValues(
                                alpha: 0.4,
                              ),
                            ),
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      GestureDetector(
                                        onTap: () => context
                                            .read<AppVolumeCubit>()
                                            .toggleMute(),
                                        child: Icon(
                                          isMuted
                                              ? Icons.volume_off_rounded
                                              : volumeState.volume < 0.5
                                              ? Icons.volume_down_rounded
                                              : Icons.volume_up_rounded,
                                          color: isMuted
                                              ? AppColors.inkBrown.withValues(
                                                  alpha: 0.5,
                                                )
                                              : AppColors.accentGold,
                                          size: (isLandscape ? 22.0 : 26.0).sp,
                                        ),
                                      ),
                                      SizedBox(
                                        width: (isLandscape ? 10.0 : 12.0).w,
                                      ),
                                      Text(
                                        AppLocalizations.of(context)!.appVolume,
                                        style: TextStyle(
                                          fontSize: (isLandscape ? 14.5 : 18.0)
                                              .sp,
                                          color: AppColors.textPrimary,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                  ),
                                  Text(
                                    isMuted
                                        ? AppLocalizations.of(context)!.mute
                                        : '$percent%',
                                    style: TextStyle(
                                      fontSize: (isLandscape ? 13.0 : 16.0).sp,
                                      fontWeight: FontWeight.bold,
                                      color: isMuted
                                          ? AppColors.inkBrown.withValues(
                                              alpha: 0.6,
                                            )
                                          : AppColors.accentGold,
                                    ),
                                  ),
                                ],
                              ),
                              SliderTheme(
                                data: SliderThemeData(
                                  trackHeight: 3.5,
                                  activeTrackColor: isMuted
                                      ? AppColors.inkBrown.withValues(
                                          alpha: 0.3,
                                        )
                                      : AppColors.accentGold,
                                  inactiveTrackColor: AppColors.accentGold
                                      .withValues(alpha: 0.15),
                                  thumbColor: isMuted
                                      ? AppColors.inkBrown.withValues(
                                          alpha: 0.6,
                                        )
                                      : AppColors.accentGold,
                                  thumbShape: const RoundSliderThumbShape(
                                    enabledThumbRadius: 6.0,
                                  ),
                                  overlayShape: const RoundSliderOverlayShape(
                                    overlayRadius: 14.0,
                                  ),
                                ),
                                child: Slider(
                                  value: volumeState.volume,
                                  min: 0.0,
                                  max: 1.0,
                                  onChanged: (val) {
                                    context.read<AppVolumeCubit>().setVolume(
                                      val,
                                    );
                                  },
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                    if (!kIsWeb) ...[
                      SizedBox(height: (isLandscape ? 10.0 : 12.0).h),
                      RepaintBoundary(
                        child: SurahDownloadStatusCard(
                          surahNumber: targetSurah,
                          category: selectedCategory,
                          reciterKey: selectedReciter,
                          margin: EdgeInsets.zero,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),

            // ── Pinned Primary Action Footer
            Container(
              padding: EdgeInsets.fromLTRB(
                hPad,
                (isLandscape ? 10.0 : 12.0).h,
                hPad,
                (isLandscape ? 14.0 : 16.0).h,
              ),
              decoration: BoxDecoration(
                color: AppColors.cardCream,
                borderRadius: isLandscape
                    ? BorderRadius.vertical(bottom: Radius.circular(20.r))
                    : null,
                border: Border(top: BorderSide(color: dividerColor)),
              ),
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.accentGold,
                  foregroundColor: Colors.white,
                  padding: EdgeInsets.symmetric(
                    vertical: (isLandscape ? 12.0 : 16.0).h,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14.r),
                  ),
                  elevation: 0,
                ),
                icon: Icon(
                  widget.verseId != null
                      ? Icons.play_arrow_rounded
                      : Icons.check_rounded,
                  size: (isLandscape ? 22.0 : 28.0).sp,
                ),
                label: Text(
                  widget.verseId != null
                      ? AppLocalizations.of(context)!.audioStartListening
                      : AppLocalizations.of(context)!.audioSaveSettings,
                  style: TextStyle(
                    fontSize: (isLandscape ? 16.0 : 20.0).sp,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                onPressed: applyAndPlay,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
