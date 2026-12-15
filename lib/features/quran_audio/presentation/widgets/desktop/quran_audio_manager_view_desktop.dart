import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../core/constants/quran_metadata.dart';
import '../../../../../core/network/audio_download_manager.dart';
import '../../../../../core/services/audio_preferences_service.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/utils/reciter_localization.dart';
import '../../../../../l10n/app_localizations.dart';
import '../shared/audio_selector_button.dart';
import '../shared/quran_audio_manager_logic_mixin.dart';
import '../shared/reciter_picker_modal.dart';

class QuranAudioManagerViewDesktop extends StatefulWidget {
  const QuranAudioManagerViewDesktop({super.key});

  @override
  State<QuranAudioManagerViewDesktop> createState() =>
      _QuranAudioManagerViewDesktopState();
}

class _QuranAudioManagerViewDesktopState
    extends State<QuranAudioManagerViewDesktop>
    with QuranAudioManagerLogicMixin<QuranAudioManagerViewDesktop> {
  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final isAr = Localizations.localeOf(context).languageCode == 'ar';
    final categories = AudioDownloadManager.reciterCategories.keys.toList();
    final reciters = AudioDownloadManager.reciterCategories[selectedCategory]!;
    final isLandscape =
        MediaQuery.sizeOf(context).width > MediaQuery.sizeOf(context).height;

    return Scaffold(
      resizeToAvoidBottomInset: false,
      backgroundColor: AppColors.surfaceCream,
      appBar: AppBar(
        backgroundColor: AppColors.surfaceCream,
        elevation: 0,
        centerTitle: true,
        title: Text(
          l10n.audioManagerTitle,
          style: TextStyle(
            color: AppColors.textPrimary,
            fontWeight: FontWeight.w600,
            fontSize: 24.sp,
          ),
        ),
        leading: IconButton(
          icon: Icon(
            Icons.arrow_back_rounded,
            color: AppColors.textPrimary,
            size: 26.sp,
          ),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: Directionality(
        textDirection: isAr ? TextDirection.rtl : TextDirection.ltr,
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.fromLTRB(16.w, 8.h, 16.w, 16.h),
                child: Container(
                  padding: EdgeInsets.all(18.r),
                  decoration: BoxDecoration(
                    color: AppColors.cardCream,
                    borderRadius: BorderRadius.circular(16.r),
                    border: Border.all(
                      color: AppColors.accentGold.withValues(alpha: 0.2),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.textPrimary.withValues(alpha: 0.03),
                        blurRadius: 8.r,
                        offset: Offset(0, 2.h),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (isLandscape)
                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    l10n.audioTypeLabel,
                                    style: TextStyle(
                                      fontSize: 15.sp,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                  SizedBox(height: 6.h),
                                  AudioSelectorButton<String>(
                                    icon: Icons.category_rounded,
                                    label: l10n.audioTypeLabel,
                                    value: selectedCategory,
                                    items: categories,
                                    height: 56.h,
                                    labelFontSize: 14.sp,
                                    valueFontSize: 17.sp,
                                    itemFontSize: 17.sp,
                                    iconSize: 24.sp,
                                    labelBuilder: (c) =>
                                        ReciterLocalization.localize(
                                          context,
                                          c,
                                        ),
                                    onChanged: onCategoryChanged,
                                  ),
                                ],
                              ),
                            ),
                            SizedBox(width: 16.w),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    l10n.audioReciterLabel,
                                    style: TextStyle(
                                      fontSize: 15.sp,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                  SizedBox(height: 6.h),
                                  AudioSelectorButton<String>(
                                    icon: Icons.person_rounded,
                                    label: l10n.audioReciterLabel,
                                    value: selectedReciter,
                                    items: reciters.keys.toList(),
                                    height: 56.h,
                                    labelFontSize: 14.sp,
                                    valueFontSize: 17.sp,
                                    itemFontSize: 17.sp,
                                    iconSize: 24.sp,
                                    labelBuilder: (r) =>
                                        ReciterLocalization.localize(
                                          context,
                                          r,
                                        ),
                                    onTap: (selectedCategory == 'مرتل')
                                        ? () async {
                                            final audioPrefs = context
                                                .read<
                                                  AudioPreferencesService
                                                >();
                                            final chosen =
                                                await ReciterPickerModal.showAsDialog(
                                                  context: context,
                                                  selectedCategory:
                                                      selectedCategory,
                                                  selectedReciter:
                                                      selectedReciter,
                                                  reciters: reciters.keys
                                                      .toList(),
                                                  audioPrefs: audioPrefs,
                                                );
                                            if (!mounted) return;
                                            if (chosen != null) {
                                              onReciterChanged(chosen);
                                            }
                                          }
                                        : null,
                                    onChanged: onReciterChanged,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        )
                      else ...[
                        Text(
                          l10n.audioTypeLabel,
                          style: TextStyle(
                            fontSize: 15.sp,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textSecondary,
                          ),
                        ),
                        SizedBox(height: 6.h),
                        AudioSelectorButton<String>(
                          icon: Icons.category_rounded,
                          label: l10n.audioTypeLabel,
                          value: selectedCategory,
                          items: categories,
                          height: 56.h,
                          labelFontSize: 14.sp,
                          valueFontSize: 17.sp,
                          itemFontSize: 17.sp,
                          iconSize: 24.sp,
                          labelBuilder: (c) =>
                              ReciterLocalization.localize(context, c),
                          onChanged: onCategoryChanged,
                        ),
                        SizedBox(height: 12.h),
                        Text(
                          l10n.audioReciterLabel,
                          style: TextStyle(
                            fontSize: 15.sp,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textSecondary,
                          ),
                        ),
                        SizedBox(height: 6.h),
                        AudioSelectorButton<String>(
                          icon: Icons.person_rounded,
                          label: l10n.audioReciterLabel,
                          value: selectedReciter,
                          items: reciters.keys.toList(),
                          height: 56.h,
                          labelFontSize: 14.sp,
                          valueFontSize: 17.sp,
                          itemFontSize: 17.sp,
                          iconSize: 24.sp,
                          labelBuilder: (r) =>
                              ReciterLocalization.localize(context, r),
                          onTap: (selectedCategory == 'مرتل')
                              ? () async {
                                  final audioPrefs = context
                                      .read<AudioPreferencesService>();
                                  final chosen =
                                      await ReciterPickerModal.showAsDialog(
                                        context: context,
                                        selectedCategory: selectedCategory,
                                        selectedReciter: selectedReciter,
                                        reciters: reciters.keys.toList(),
                                        audioPrefs: audioPrefs,
                                      );
                                  if (!mounted) return;
                                  if (chosen != null) {
                                    onReciterChanged(chosen);
                                  }
                                }
                              : null,
                          onChanged: onReciterChanged,
                        ),
                      ],
                      SizedBox(height: 16.h),
                      SizedBox(
                        height: 56.h,
                        child: ValueListenableBuilder<bool>(
                          valueListenable: isAllDownloaded,
                          builder: (context, allDownloaded, _) {
                            final isCompleteState =
                                allDownloaded && !isDownloadingAll;
                            return ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: isDownloadingAll
                                    ? Colors.orangeAccent.shade700
                                    : AppColors.accentGold,
                                foregroundColor: Colors.white,
                                disabledBackgroundColor: isCompleteState
                                    ? AppColors.accentGold.withValues(
                                        alpha: 0.16,
                                      )
                                    : null,
                                disabledForegroundColor: isCompleteState
                                    ? AppColors.accentGold
                                    : null,
                                side: isCompleteState
                                    ? BorderSide(
                                        color: AppColors.accentGold.withValues(
                                          alpha: 0.55,
                                        ),
                                      )
                                    : null,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14.r),
                                ),
                                elevation: 0,
                              ),
                              icon: isDownloadingAll
                                  ? Icon(
                                      Icons.pause_circle_outline_rounded,
                                      color: Colors.white,
                                      size: 24.sp,
                                    )
                                  : isCompleteState
                                  ? Icon(
                                      Icons.verified_rounded,
                                      color: AppColors.accentGold,
                                      size: 24.sp,
                                    )
                                  : Icon(
                                      Icons.download_for_offline_rounded,
                                      color: Colors.white,
                                      size: 24.sp,
                                    ),
                              label: Text(
                                isDownloadingAll
                                    ? l10n.audioDownloadPause
                                    : isCompleteState
                                    ? l10n.audioAllDownloaded
                                    : l10n.audioDownloadAll,
                                style: TextStyle(
                                  fontSize: 18.5.sp,
                                  fontWeight: FontWeight.w600,
                                  color: isCompleteState
                                      ? AppColors.accentGold
                                      : Colors.white,
                                ),
                              ),
                              onPressed: (isLoadingStatus || isCompleteState)
                                  ? null
                                  : downloadAll,
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            if (isLoadingStatus)
              SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.all(32.r),
                  child: Center(
                    child: CupertinoActivityIndicator(
                      color: AppColors.accentGold,
                      radius: 16.r,
                    ),
                  ),
                ),
              )
            else if (isLandscape)
              SliverPadding(
                padding: EdgeInsets.fromLTRB(
                  16.w,
                  0,
                  16.w,
                  16.h + MediaQuery.paddingOf(context).bottom,
                ),
                sliver: SliverGrid.builder(
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    childAspectRatio: 4.8,
                    mainAxisSpacing: 8.h,
                    crossAxisSpacing: 16.w,
                  ),
                  itemCount: 114,
                  itemBuilder: (context, index) {
                    final surah = index + 1;
                    return _AudioManagerSurahItemDesktop(
                      surah: surah,
                      progressNotifier: surahProgress[surah]!,
                      isActivelyDownloading: activeDownloads.contains(surah),
                      onDownload: () => downloadSurah(surah),
                      onCancel: () => cancelSurahDownload(surah),
                      onDelete: () => deleteSurah(surah),
                    );
                  },
                ),
              )
            else
              SliverPadding(
                padding: EdgeInsets.fromLTRB(
                  16.w,
                  0,
                  16.w,
                  16.h + MediaQuery.paddingOf(context).bottom,
                ),
                sliver: SliverList.builder(
                  itemCount: 114,
                  itemBuilder: (context, index) {
                    final surah = index + 1;
                    return _AudioManagerSurahItemDesktop(
                      surah: surah,
                      progressNotifier: surahProgress[surah]!,
                      isActivelyDownloading: activeDownloads.contains(surah),
                      onDownload: () => downloadSurah(surah),
                      onCancel: () => cancelSurahDownload(surah),
                      onDelete: () => deleteSurah(surah),
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _AudioManagerSurahItemDesktop extends StatelessWidget {
  final int surah;
  final ValueNotifier<double> progressNotifier;
  final bool isActivelyDownloading;
  final VoidCallback onDownload;
  final VoidCallback onCancel;
  final VoidCallback onDelete;

  const _AudioManagerSurahItemDesktop({
    required this.surah,
    required this.progressNotifier,
    required this.isActivelyDownloading,
    required this.onDownload,
    required this.onCancel,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final langCode = Localizations.localeOf(context).languageCode;
    final surahName = QuranMetadata.getSurahNameForLocale(langCode, surah);

    return Container(
      margin: EdgeInsets.only(bottom: 8.h),
      decoration: BoxDecoration(
        color: AppColors.cardCream,
        borderRadius: BorderRadius.circular(12.r),
        border: Border.all(color: AppColors.accentGold.withValues(alpha: 0.15)),
        boxShadow: [
          BoxShadow(
            color: AppColors.textPrimary.withValues(alpha: 0.02),
            blurRadius: 4.r,
            offset: Offset(0, 1.h),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(12.r),
        clipBehavior: Clip.antiAlias,
        child: ValueListenableBuilder<double>(
          valueListenable: progressNotifier,
          builder: (context, progress, _) {
            final isDownloaded = progress >= 1.0;
            final isPartiallyDownloaded =
                progress > 0.0 && progress < 1.0 && !isActivelyDownloading;

            Widget trailingWidget;
            if (isDownloaded) {
              trailingWidget = SizedBox(
                width: 90.w,
                height: 42.h,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Icon(
                      Icons.check_circle_rounded,
                      color: Colors.green,
                      size: 28.sp,
                    ),
                    SizedBox(width: 8.w),
                    IconButton(
                      icon: Icon(
                        Icons.delete_outline_rounded,
                        size: 24.sp,
                        color: AppColors.textSecondary.withValues(alpha: 0.7),
                      ),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                      visualDensity: VisualDensity.compact,
                      splashRadius: 20.r,
                      onPressed: onDelete,
                    ),
                  ],
                ),
              );
            } else if (isActivelyDownloading) {
              trailingWidget = SizedBox(
                width: 68.w,
                height: 42.h,
                child: Center(
                  child: InkWell(
                    onTap: onCancel,
                    borderRadius: BorderRadius.circular(21.r),
                    child: SizedBox(
                      width: 42.r,
                      height: 42.r,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          CircularProgressIndicator(
                            value: progress <= 0.0 ? null : progress,
                            backgroundColor: AppColors.accentGold.withValues(
                              alpha: 0.15,
                            ),
                            color: AppColors.accentGold,
                            strokeWidth: 3.5.r,
                          ),
                          Icon(
                            Icons.pause_rounded,
                            size: 20.sp,
                            color: AppColors.accentGold,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            } else if (isPartiallyDownloaded) {
              trailingWidget = SizedBox(
                width: 68.w,
                height: 42.h,
                child: InkWell(
                  onTap: onDownload,
                  borderRadius: BorderRadius.circular(21.r),
                  child: Container(
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: AppColors.accentGold.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(21.r),
                      border: Border.all(
                        color: AppColors.accentGold.withValues(alpha: 0.4),
                        width: 1.0.r,
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '${(progress * 100).toInt()}%',
                          style: TextStyle(
                            fontSize: 13.sp,
                            fontWeight: FontWeight.w600,
                            color: AppColors.accentGold,
                          ),
                        ),
                        SizedBox(width: 3.w),
                        Icon(
                          Icons.download_rounded,
                          size: 18.sp,
                          color: AppColors.accentGold,
                        ),
                      ],
                    ),
                  ),
                ),
              );
            } else {
              trailingWidget = SizedBox(
                width: 68.w,
                height: 42.h,
                child: Center(
                  child: IconButton(
                    icon: Icon(Icons.download_rounded, size: 26.sp),
                    color: AppColors.accentGold,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                    onPressed: onDownload,
                  ),
                ),
              );
            }

            return ListTile(
              contentPadding: EdgeInsets.symmetric(
                horizontal: 14.w,
                vertical: 4.h,
              ),
              minLeadingWidth: 46.w,
              leading: Container(
                width: 46.r,
                height: 46.r,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: AppColors.accentGold.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12.r),
                ),
                child: Text(
                  '$surah',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: (surah >= 100 ? 15 : 18).sp,
                    fontWeight: FontWeight.w600,
                    color: AppColors.accentGold,
                  ),
                ),
              ),
              title: Text(
                AppLocalizations.of(context)!.surahListItem(surahName),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 19.sp,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
              trailing: trailingWidget,
            );
          },
        ),
      ),
    );
  }
}
