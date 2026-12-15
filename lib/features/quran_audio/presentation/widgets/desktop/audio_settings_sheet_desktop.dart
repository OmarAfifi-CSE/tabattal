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
import '../../../../../core/utils/verse_ref.dart';
import '../../../../../l10n/app_localizations.dart';
import '../../bloc/audio_bloc.dart';
import '../../bloc/audio_event.dart';
import '../shared/audio_selector_button.dart';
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

class _AudioSettingsSheetContentState
    extends State<_AudioSettingsSheetContent> {
  late String _selectedCategory;
  late String _selectedReciter;
  late int _selectedRepeatCount;
  late bool _playOnce;

  static const List<int> _repeatOptions = [0, 2, 3, -1];

  String _getRepeatLabel(BuildContext context, int count) {
    final l10n = AppLocalizations.of(context)!;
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

  @override
  void initState() {
    super.initState();
    final bloc = context.read<AudioBloc>();
    _selectedRepeatCount = bloc.currentRepeatCount;
    _playOnce = bloc.playOnce;
    if (!_repeatOptions.contains(_selectedRepeatCount)) {
      _selectedRepeatCount = 0;
    }

    _selectedCategory = bloc.currentCategory;
    _selectedReciter = bloc.currentReciter;
  }

  List<String> get _recitersForCategory =>
      AudioDownloadManager.reciterCategories[_selectedCategory]!.keys.toList();

  void _onCategoryChanged(String newCat) {
    setState(() {
      _selectedCategory = newCat;
      final reciters = AudioDownloadManager.reciterCategories[newCat]!.keys
          .toList();
      _selectedReciter = reciters.first;
    });
  }

  void _onReciterChanged(String newReciter) {
    setState(() => _selectedReciter = newReciter);
  }

  void _onRepeatChanged(int repeatCount) {
    setState(() => _selectedRepeatCount = repeatCount);
    context.read<AudioBloc>().add(ChangeRepeatCount(repeatCount));
  }

  void _onPlayOnceChanged(bool value) {
    setState(() => _playOnce = value);
    context.read<AudioBloc>().add(ChangePlayOnce(value));
  }

  void _applyAndPlay() {
    final bloc = context.read<AudioBloc>();
    if (widget.verseId != null) {
      bloc.add(
        ChangeReciter(
          _selectedCategory,
          _selectedReciter,
          restartPlayback: false,
        ),
      );
      bloc.add(PlayVerse('', widget.verseId!));
    } else {
      bloc.add(
        ChangeReciter(
          _selectedCategory,
          _selectedReciter,
          restartPlayback: true,
        ),
      );
    }
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final categories = AudioDownloadManager.reciterCategories.keys.toList();
    final reciters = _recitersForCategory;
    final isLandscape =
        MediaQuery.sizeOf(context).width > MediaQuery.sizeOf(context).height;
    final audioBloc = context.read<AudioBloc>();
    final targetSurah = widget.verseId != null
        ? VerseRef.fromId(widget.verseId!).surah
        : (audioBloc.currentPlayingSurah ?? 1);

    return SafeArea(
      top: false,
      maintainBottomViewPadding: true,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: isLandscape
              ? math.min(740.h, MediaQuery.sizeOf(context).height * 0.90)
              : MediaQuery.sizeOf(context).height * 0.88,
        ),
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          child: Container(
            padding: EdgeInsets.fromLTRB(
              (isLandscape ? 16.0 : 20.0).w,
              (isLandscape ? 12.0 : 8.0).h,
              (isLandscape ? 16.0 : 20.0).w,
              (isLandscape ? 14.0 : 16.0).h,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // ── Drag handle or Dialog Header ──
                if (!isLandscape)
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
                SizedBox(height: (isLandscape ? 10.0 : 16.0).h),

                // ── Category Selector
                AudioSelectorButton<String>(
                  icon: Icons.category_rounded,
                  label: AppLocalizations.of(context)!.audioTypeLabel,
                  value: _selectedCategory,
                  items: categories,
                  height: (isLandscape ? 50.0 : 58.0).h,
                  itemHeight: (isLandscape ? 38.0 : 46.0).h,
                  maxHeight: 180.h,
                  labelFontSize: (isLandscape ? 12.0 : 15.0).sp,
                  valueFontSize: (isLandscape ? 14.5 : 18.0).sp,
                  itemFontSize: (isLandscape ? 15.0 : 18.5).sp,
                  iconSize: (isLandscape ? 20.0 : 26.0).sp,
                  onChanged: (val) => _onCategoryChanged(val),
                  labelBuilder: (item) =>
                      ReciterLocalization.localize(context, item),
                ),
                SizedBox(height: (isLandscape ? 10.0 : 14.0).h),

                // ── Reciter Selector
                AudioSelectorButton<String>(
                  icon: Icons.mic_rounded,
                  label: AppLocalizations.of(context)!.audioReciterLabel,
                  value: _selectedReciter,
                  items: reciters,
                  height: (isLandscape ? 50.0 : 58.0).h,
                  itemHeight: (isLandscape ? 38.0 : 46.0).h,
                  maxHeight: 180.h,
                  labelFontSize: (isLandscape ? 12.0 : 15.0).sp,
                  valueFontSize: (isLandscape ? 14.5 : 18.0).sp,
                  itemFontSize: (isLandscape ? 15.0 : 18.5).sp,
                  iconSize: (isLandscape ? 20.0 : 26.0).sp,
                  onTap: (_selectedCategory == 'مرتل')
                      ? () async {
                          final chosen = await ReciterPickerModal.showAsDialog(
                            context: context,
                            selectedCategory: _selectedCategory,
                            selectedReciter: _selectedReciter,
                            reciters: reciters,
                            audioPrefs: widget.audioPrefs,
                          );
                          if (chosen != null) {
                            _onReciterChanged(chosen);
                          }
                        }
                      : null,
                  onChanged: (val) => _onReciterChanged(val),
                  labelBuilder: (item) =>
                      ReciterLocalization.localize(context, item),
                ),
                Builder(
                  builder: (context) {
                    final reciterPath = ReciterCatalog.getReciterPath(
                      _selectedCategory,
                      _selectedReciter,
                    );
                    if (!ReciterCatalog.hasTimingForSurah(
                      reciterPath,
                      targetSurah,
                    )) {
                      return Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SizedBox(height: 8.h),
                          ListeningOnlyNoticeBanner(
                            margin: EdgeInsets.zero,
                            compact: true,
                            reciterName: _selectedReciter,
                            reciterPath: reciterPath,
                            surahNumber: targetSurah,
                          ),
                        ],
                      );
                    }
                    return const SizedBox.shrink();
                  },
                ),
                SizedBox(height: (isLandscape ? 10.0 : 14.0).h),

                // ── Repeat Selector
                AudioSelectorButton<int>(
                  icon: Icons.repeat_rounded,
                  label: AppLocalizations.of(context)!.audioRepeatLabel,
                  value: _selectedRepeatCount,
                  items: _repeatOptions,
                  height: (isLandscape ? 50.0 : 58.0).h,
                  itemHeight: (isLandscape ? 32.0 : 38.0).h,
                  maxHeight: 140.h,
                  labelFontSize: (isLandscape ? 12.0 : 15.0).sp,
                  valueFontSize: (isLandscape ? 14.5 : 18.0).sp,
                  itemFontSize: (isLandscape ? 14.5 : 17.0).sp,
                  iconSize: (isLandscape ? 20.0 : 26.0).sp,
                  onChanged: _onRepeatChanged,
                  labelBuilder: (item) => _getRepeatLabel(context, item),
                ),
                SizedBox(height: (isLandscape ? 10.0 : 16.0).h),
                Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: (isLandscape ? 14.0 : 18.0).w,
                    vertical: (isLandscape ? 6.0 : 10.0).h,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceCream,
                    borderRadius: BorderRadius.circular(14.r),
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
                              size: (isLandscape ? 22.0 : 28.0).sp,
                            ),
                            SizedBox(width: (isLandscape ? 10.0 : 12.0).w),
                            Flexible(
                              child: Text(
                                AppLocalizations.of(context)!.menuListenOnce,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: (isLandscape ? 15.0 : 19.0).sp,
                                  color: AppColors.textPrimary,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Switch(
                        value: _playOnce,
                        activeTrackColor: AppColors.accentGold.withValues(
                          alpha: 0.5,
                        ),
                        activeThumbColor: AppColors.accentGold,
                        onChanged: _onPlayOnceChanged,
                      ),
                    ],
                  ),
                ),
                SizedBox(height: (isLandscape ? 10.0 : 14.0).h),

                // ── App Volume Slider ──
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
                          color: AppColors.accentGold.withValues(alpha: 0.4),
                        ),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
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
                                      fontSize: (isLandscape ? 14.5 : 18.0).sp,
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
                                  ? AppColors.inkBrown.withValues(alpha: 0.3)
                                  : AppColors.accentGold,
                              inactiveTrackColor: AppColors.accentGold
                                  .withValues(alpha: 0.15),
                              thumbColor: isMuted
                                  ? AppColors.inkBrown.withValues(alpha: 0.6)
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
                                context.read<AppVolumeCubit>().setVolume(val);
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
                  // ── Download Status & 1-Tap Offline Download
                  SurahDownloadStatusCard(
                    surahNumber: targetSurah,
                    category: _selectedCategory,
                    reciterKey: _selectedReciter,
                  ),
                ],
                SizedBox(height: (isLandscape ? 12.0 : 16.0).h),

                // ── Play / Apply button
                ElevatedButton.icon(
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
                  onPressed: _applyAndPlay,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
