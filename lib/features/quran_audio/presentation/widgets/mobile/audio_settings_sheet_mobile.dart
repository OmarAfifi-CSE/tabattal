import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:material_ui/material_ui.dart';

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
    final audioBloc = context.read<AudioBloc>();
    final targetSurah = widget.verseId != null
        ? VerseRef.fromId(widget.verseId!).surah
        : (audioBloc.currentPlayingSurah ?? 1);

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
                value: _selectedCategory,
                items: categories,
                height: 48.h,
                itemHeight: 42.h,
                maxHeight: 210.h,
                labelFontSize: 10.sp,
                valueFontSize: 14.sp,
                itemFontSize: 14.5.sp,
                iconSize: 18.sp,
                onChanged: (val) => _onCategoryChanged(val),
                labelBuilder: (item) =>
                    ReciterLocalization.localize(context, item),
              ),
              SizedBox(height: 10.h),

              // ── Reciter Selector
              AudioSelectorButton<String>(
                icon: Icons.mic_rounded,
                label: AppLocalizations.of(context)!.audioReciterLabel,
                value: _selectedReciter,
                items: reciters,
                height: 48.h,
                itemHeight: 42.h,
                maxHeight: 190.h,
                labelFontSize: 10.sp,
                valueFontSize: 14.sp,
                itemFontSize: 14.5.sp,
                iconSize: 18.sp,
                onTap: (_selectedCategory == 'مرتل')
                    ? () async {
                        final chosen = await ReciterPickerModal.show(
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
              SizedBox(height: 10.h),

              // ── Repeat Selector
              AudioSelectorButton<int>(
                icon: Icons.repeat_rounded,
                label: AppLocalizations.of(context)!.audioRepeatLabel,
                value: _selectedRepeatCount,
                items: _repeatOptions,
                height: 48.h,
                itemHeight: 34.h,
                maxHeight: 132.h,
                labelFontSize: 10.sp,
                valueFontSize: 14.sp,
                itemFontSize: 14.5.sp,
                iconSize: 18.sp,
                onChanged: _onRepeatChanged,
                labelBuilder: (item) => _getRepeatLabel(context, item),
              ),
              SizedBox(height: 12.h),
              Container(
                padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 2.h),
                decoration: BoxDecoration(
                  color: AppColors.surfaceCream,
                  borderRadius: BorderRadius.circular(10.r),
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
                            size: 20.sp,
                          ),
                          SizedBox(width: 8.w),
                          Flexible(
                            child: Text(
                              AppLocalizations.of(context)!.menuListenOnce,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 14.sp,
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
              if (!kIsWeb) ...[
                SizedBox(height: 10.h),
                // ── Download Status & 1-Tap Offline Download
                SurahDownloadStatusCard(
                  surahNumber: targetSurah,
                  category: _selectedCategory,
                  reciterKey: _selectedReciter,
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
                onPressed: _applyAndPlay,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
