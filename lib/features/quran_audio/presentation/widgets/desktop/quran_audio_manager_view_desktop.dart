import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../core/constants/quran_metadata.dart';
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
    final reciters = recitersForSelectedCategory;
    final isLandscape =
        MediaQuery.sizeOf(context).width > MediaQuery.sizeOf(context).height;

    return Scaffold(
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
          controller: scrollController,
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.fromLTRB(16.w, 8.h, 16.w, 8.h),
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
                              child: AudioSelectorButton<String>(
                                icon: Icons.category_rounded,
                                label: l10n.audioTypeLabel,
                                value: selectedCategory,
                                items: categories,
                                height: 58.h,
                                labelFontSize: 14.sp,
                                valueFontSize: 17.sp,
                                itemFontSize: 17.sp,
                                iconSize: 24.sp,
                                borderRadius: 14.r,
                                labelBuilder: (c) =>
                                    ReciterLocalization.localize(context, c),
                                onChanged: onCategoryChanged,
                              ),
                            ),
                            SizedBox(width: 16.w),
                            Expanded(
                              child: AudioSelectorButton<String>(
                                icon: Icons.person_rounded,
                                label: l10n.audioReciterLabel,
                                value: selectedReciter,
                                items: reciters,
                                height: 58.h,
                                labelFontSize: 14.sp,
                                valueFontSize: 17.sp,
                                itemFontSize: 17.sp,
                                iconSize: 24.sp,
                                borderRadius: 14.r,
                                labelBuilder: (r) =>
                                    ReciterLocalization.localize(context, r),
                                onTap: (selectedCategory == 'مرتل')
                                    ? () async {
                                        final audioPrefs = context
                                            .read<AudioPreferencesService>();
                                        final chosen =
                                            await ReciterPickerModal.showAsDialog(
                                              context: context,
                                              selectedCategory:
                                                  selectedCategory,
                                              selectedReciter: selectedReciter,
                                              reciters: reciters,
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
                            ),
                          ],
                        )
                      else ...[
                        AudioSelectorButton<String>(
                          icon: Icons.category_rounded,
                          label: l10n.audioTypeLabel,
                          value: selectedCategory,
                          items: categories,
                          height: 58.h,
                          labelFontSize: 14.sp,
                          valueFontSize: 17.sp,
                          itemFontSize: 17.sp,
                          iconSize: 24.sp,
                          borderRadius: 14.r,
                          labelBuilder: (c) =>
                              ReciterLocalization.localize(context, c),
                          onChanged: onCategoryChanged,
                        ),
                        SizedBox(height: 12.h),
                        AudioSelectorButton<String>(
                          icon: Icons.person_rounded,
                          label: l10n.audioReciterLabel,
                          value: selectedReciter,
                          items: reciters,
                          height: 58.h,
                          labelFontSize: 14.sp,
                          valueFontSize: 17.sp,
                          itemFontSize: 17.sp,
                          iconSize: 24.sp,
                          borderRadius: 14.r,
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
                                        reciters: reciters,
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
            SliverPersistentHeader(
              pinned: true,
              delegate: _AudioManagerSearchHeaderDesktop(
                extent: (isLandscape ? 58.0 : 64.0).h,
                isLandscape: isLandscape,
                controller: surahSearchController,
                focusNode: surahSearchFocusNode,
                hasQueryListenable: hasSearchQueryNotifier,
                hintText: l10n.verseCardSearchSurahHint,
                onChanged: onSurahSearchChanged,
                onClear: clearSurahSearch,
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
            else
              ValueListenableBuilder<List<int>>(
                valueListenable: filteredSurahsNotifier,
                builder: (context, surahs, _) {
                  if (surahs.isEmpty) {
                    return SliverToBoxAdapter(
                      child: Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: 24.w,
                          vertical: 48.h,
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.search_off_rounded,
                              size: 46.sp,
                              color: AppColors.accentGold.withValues(
                                alpha: 0.55,
                              ),
                            ),
                            SizedBox(height: 12.h),
                            Text(
                              l10n.verseCardNoSurahResults,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 17.sp,
                                fontWeight: FontWeight.w600,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }
                  if (isLandscape) {
                    return SliverPadding(
                      padding: EdgeInsets.fromLTRB(
                        16.w,
                        0,
                        16.w,
                        16.h + MediaQuery.paddingOf(context).bottom,
                      ),
                      sliver: SliverGrid.builder(
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                          mainAxisExtent: 60.h,
                          mainAxisSpacing: 8.h,
                          crossAxisSpacing: 16.w,
                        ),
                        itemCount: surahs.length,
                        itemBuilder: (context, index) {
                          final surah = surahs[index];
                          return _AudioManagerSurahItemDesktop(
                            key: ValueKey('audio_manager_surah_$surah'),
                            surah: surah,
                            minHeight: 60.h,
                            bottomMargin: 0,
                            progressNotifier: surahProgress[surah]!,
                            isActivelyDownloading: activeDownloads.contains(
                              surah,
                            ),
                            onDownload: () => downloadSurah(surah),
                            onCancel: () => cancelSurahDownload(surah),
                            onDelete: () => deleteSurah(surah),
                          );
                        },
                      ),
                    );
                  }
                  return SliverPadding(
                    padding: EdgeInsets.fromLTRB(
                      16.w,
                      0,
                      16.w,
                      16.h + MediaQuery.paddingOf(context).bottom,
                    ),
                    sliver: SliverList.builder(
                      itemCount: surahs.length,
                      itemBuilder: (context, index) {
                        final surah = surahs[index];
                        return _AudioManagerSurahItemDesktop(
                          key: ValueKey('audio_manager_surah_$surah'),
                          surah: surah,
                          minHeight: 66.h,
                          bottomMargin: 8.h,
                          progressNotifier: surahProgress[surah]!,
                          isActivelyDownloading: activeDownloads.contains(
                            surah,
                          ),
                          onDownload: () => downloadSurah(surah),
                          onCancel: () => cancelSurahDownload(surah),
                          onDelete: () => deleteSurah(surah),
                        );
                      },
                    ),
                  );
                },
              ),
          ],
        ),
      ),
    );
  }
}

class _AudioManagerSearchHeaderDesktop extends SliverPersistentHeaderDelegate {
  final double extent;
  final bool isLandscape;
  final TextEditingController controller;
  final FocusNode focusNode;
  final ValueNotifier<bool> hasQueryListenable;
  final String hintText;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;

  const _AudioManagerSearchHeaderDesktop({
    required this.extent,
    required this.isLandscape,
    required this.controller,
    required this.focusNode,
    required this.hasQueryListenable,
    required this.hintText,
    required this.onChanged,
    required this.onClear,
  });

  @override
  double get minExtent => extent;

  @override
  double get maxExtent => extent;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    final textField = Expanded(
      child: TextField(
        key: const ValueKey('audio_manager_surah_search_field'),
        controller: controller,
        focusNode: focusNode,
        onChanged: onChanged,
        onTapOutside: (_) => FocusManager.instance.primaryFocus?.unfocus(),
        style: TextStyle(
          fontSize: (isLandscape ? 15.0 : 17.0).sp,
          color: AppColors.textPrimary,
          fontWeight: FontWeight.w500,
        ),
        decoration: InputDecoration(
          hintText: hintText,
          hintStyle: TextStyle(
            fontSize: (isLandscape ? 14.0 : 16.0).sp,
            color: AppColors.textSecondary.withValues(alpha: 0.65),
          ),
          border: InputBorder.none,
          isDense: true,
          contentPadding: EdgeInsets.zero,
        ),
      ),
    );

    return SizedBox(
      height: extent,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: AppColors.surfaceCream,
          border: overlapsContent
              ? Border(
                  bottom: BorderSide(
                    color: AppColors.accentGold.withValues(alpha: 0.15),
                    width: 1,
                  ),
                )
              : null,
        ),
        child: Padding(
          padding: EdgeInsets.fromLTRB(16.w, 4.h, 16.w, 10.h),
          child: TapRegion(
            groupId: EditableText,
            child: ValueListenableBuilder<bool>(
              valueListenable: hasQueryListenable,
              child: textField,
              builder: (context, hasQuery, fieldChild) {
                return Container(
                  key: const ValueKey('audio_manager_surah_search_box'),
                  decoration: BoxDecoration(
                    color: AppColors.cardCream,
                    borderRadius: BorderRadius.circular(14.r),
                    border: Border.all(
                      color: hasQuery
                          ? AppColors.accentGold
                          : AppColors.accentGold.withValues(alpha: 0.28),
                      width: 1.2,
                    ),
                  ),
                  padding: EdgeInsets.symmetric(horizontal: 14.w),
                  child: Row(
                    children: [
                      Icon(
                        Icons.search_rounded,
                        color: AppColors.accentGold,
                        size: (isLandscape ? 20.0 : 22.0).sp,
                      ),
                      SizedBox(width: 10.w),
                      fieldChild!,
                      if (hasQuery)
                        MouseRegion(
                          cursor: SystemMouseCursors.click,
                          child: GestureDetector(
                            onTap: onClear,
                            child: Padding(
                              padding: EdgeInsets.all(4.r),
                              child: Icon(
                                Icons.cancel_rounded,
                                color: AppColors.accentGold,
                                size: (isLandscape ? 19.0 : 21.0).sp,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  @override
  bool shouldRebuild(covariant _AudioManagerSearchHeaderDesktop oldDelegate) {
    return extent != oldDelegate.extent ||
        isLandscape != oldDelegate.isLandscape ||
        hintText != oldDelegate.hintText ||
        controller != oldDelegate.controller ||
        focusNode != oldDelegate.focusNode ||
        hasQueryListenable != oldDelegate.hasQueryListenable;
  }
}

class _AudioManagerSurahItemDesktop extends StatelessWidget {
  final int surah;
  final double minHeight;
  final double bottomMargin;
  final ValueNotifier<double> progressNotifier;
  final bool isActivelyDownloading;
  final VoidCallback onDownload;
  final VoidCallback onCancel;
  final VoidCallback onDelete;

  const _AudioManagerSurahItemDesktop({
    super.key,
    required this.surah,
    required this.minHeight,
    required this.bottomMargin,
    required this.progressNotifier,
    required this.isActivelyDownloading,
    required this.onDownload,
    required this.onCancel,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final langCode = Localizations.localeOf(context).languageCode;
    final surahName = QuranMetadata.getSurahNameForLocale(langCode, surah);

    return Container(
      margin: EdgeInsets.only(bottom: bottomMargin),
      constraints: BoxConstraints(minHeight: minHeight),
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
        type: MaterialType.transparency,
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 6.h),
          child: Row(
            children: [
              Container(
                width: 38.r,
                height: 38.r,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: AppColors.accentGold.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10.r),
                ),
                child: Text(
                  '$surah',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: (surah >= 100 ? 13.5 : 16).sp,
                    fontWeight: FontWeight.w600,
                    color: AppColors.accentGold,
                  ),
                ),
              ),
              SizedBox(width: 12.w),
              Expanded(
                child: Text(
                  l10n.surahListItem(surahName),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 17.5.sp,
                    fontWeight: FontWeight.w600,
                    height: 1.25,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              SizedBox(width: 8.w),
              ValueListenableBuilder<double>(
                valueListenable: progressNotifier,
                builder: (context, progress, _) {
                  final isDownloaded = progress >= 1.0;
                  final isPartiallyDownloaded =
                      progress > 0.0 && progress < 1.0 && !isActivelyDownloading;

                  if (isDownloaded) {
                    return Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.check_circle_rounded,
                          color: Colors.green,
                          size: 24.sp,
                        ),
                        SizedBox(width: 8.w),
                        IconButton(
                          icon: Icon(
                            Icons.delete_outline_rounded,
                            size: 22.sp,
                            color: AppColors.textSecondary.withValues(
                              alpha: 0.7,
                            ),
                          ),
                          padding: EdgeInsets.all(4.r),
                          constraints: const BoxConstraints(),
                          style: const ButtonStyle(
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          splashRadius: 18.r,
                          onPressed: onDelete,
                        ),
                      ],
                    );
                  }
                  if (isActivelyDownloading) {
                    return InkWell(
                      onTap: onCancel,
                      borderRadius: BorderRadius.circular(18.r),
                      child: SizedBox(
                        width: 34.r,
                        height: 34.r,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            CircularProgressIndicator(
                              value: progress <= 0.0 ? null : progress,
                              backgroundColor: AppColors.accentGold.withValues(
                                alpha: 0.15,
                              ),
                              color: AppColors.accentGold,
                              strokeWidth: 3.0.r,
                            ),
                            Icon(
                              Icons.pause_rounded,
                              size: 16.sp,
                              color: AppColors.accentGold,
                            ),
                          ],
                        ),
                      ),
                    );
                  }
                  if (isPartiallyDownloaded) {
                    return InkWell(
                      onTap: onDownload,
                      borderRadius: BorderRadius.circular(16.r),
                      child: Container(
                        constraints: BoxConstraints(
                          minWidth: 60.w,
                          minHeight: 32.h,
                        ),
                        padding: EdgeInsets.symmetric(
                          horizontal: 9.w,
                          vertical: 3.h,
                        ),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: AppColors.accentGold.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(16.r),
                          border: Border.all(
                            color: AppColors.accentGold.withValues(alpha: 0.4),
                            width: 1.0,
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              '${(progress * 100).toInt()}%',
                              style: TextStyle(
                                fontSize: 12.sp,
                                fontWeight: FontWeight.w600,
                                color: AppColors.accentGold,
                              ),
                            ),
                            SizedBox(width: 3.w),
                            Icon(
                              Icons.download_rounded,
                              size: 16.sp,
                              color: AppColors.accentGold,
                            ),
                          ],
                        ),
                      ),
                    );
                  }
                  return IconButton(
                    icon: Icon(Icons.download_rounded, size: 24.sp),
                    color: AppColors.accentGold,
                    padding: EdgeInsets.all(4.r),
                    constraints: const BoxConstraints(),
                    style: const ButtonStyle(
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    onPressed: onDownload,
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
