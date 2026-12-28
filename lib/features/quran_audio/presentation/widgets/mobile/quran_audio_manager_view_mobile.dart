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

class QuranAudioManagerViewMobile extends StatefulWidget {
  const QuranAudioManagerViewMobile({super.key});

  @override
  State<QuranAudioManagerViewMobile> createState() =>
      _QuranAudioManagerViewMobileState();
}

class _QuranAudioManagerViewMobileState
    extends State<QuranAudioManagerViewMobile>
    with QuranAudioManagerLogicMixin<QuranAudioManagerViewMobile> {
  @override
  SnackBar buildBackgroundDownloadSuccessSnackBar(String message) {
    return SnackBar(
      content: Row(
        children: [
          Icon(
            Icons.check_circle_outline_rounded,
            color: AppColors.accentGold,
            size: 20.sp,
          ),
          SizedBox(width: 10.w),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                fontSize: 13.5.sp,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
          ),
        ],
      ),
      backgroundColor: AppColors.cardCream,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12.r),
        side: BorderSide(
          color: AppColors.accentGold.withValues(alpha: 0.5),
          width: 1.2,
        ),
      ),
      margin: EdgeInsets.all(16.r),
      duration: const Duration(seconds: 3),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final isAr = Localizations.localeOf(context).languageCode == 'ar';
    final reciters = recitersForSelectedCategory;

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
            fontSize: 20.sp,
          ),
        ),
        leading: IconButton(
          icon: Icon(
            Icons.arrow_back_rounded,
            color: AppColors.textPrimary,
            size: 24.r,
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
                  padding: EdgeInsets.all(16.r),
                  decoration: BoxDecoration(
                    color: AppColors.cardCream,
                    borderRadius: BorderRadius.circular(16.r),
                    border: Border.all(color: AppColors.borderLight),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.textPrimary.withValues(alpha: 0.03),
                        blurRadius: 8.r,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      AudioSelectorButton<String>(
                        icon: Icons.category_rounded,
                        label: l10n.audioTypeLabel,
                        value: selectedCategory,
                        items: categories,
                        height: 50.h,
                        labelFontSize: 10.sp,
                        valueFontSize: 14.sp,
                        itemFontSize: 14.5.sp,
                        iconSize: 18.sp,
                        borderRadius: 12.r,
                        labelBuilder: (c) =>
                            ReciterLocalization.localize(context, c),
                        onChanged: onCategoryChanged,
                      ),
                      SizedBox(height: 10.h),
                      AudioSelectorButton<String>(
                        icon: Icons.person_rounded,
                        label: l10n.audioReciterLabel,
                        value: selectedReciter,
                        items: reciters,
                        height: 50.h,
                        labelFontSize: 10.sp,
                        valueFontSize: 14.sp,
                        itemFontSize: 14.5.sp,
                        iconSize: 18.sp,
                        borderRadius: 12.r,
                        labelBuilder: (r) =>
                            ReciterLocalization.localize(context, r),
                        onTap: (selectedCategory == 'مرتل')
                            ? () async {
                                final audioPrefs = context
                                    .read<AudioPreferencesService>();
                                final chosen = await ReciterPickerModal.show(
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
                      SizedBox(height: 14.h),
                      SizedBox(
                        height: 46.h,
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
                                  borderRadius: BorderRadius.circular(12.r),
                                ),
                                elevation: 0,
                              ),
                              icon: isDownloadingAll
                                  ? const Icon(
                                      Icons.pause_circle_outline_rounded,
                                      color: Colors.white,
                                    )
                                  : isCompleteState
                                  ? Icon(
                                      Icons.verified_rounded,
                                      color: AppColors.accentGold,
                                    )
                                  : const Icon(
                                      Icons.download_for_offline_rounded,
                                      color: Colors.white,
                                    ),
                              label: Text(
                                isDownloadingAll
                                    ? l10n.audioDownloadPause
                                    : isCompleteState
                                    ? l10n.audioAllDownloaded
                                    : l10n.audioDownloadAll,
                                style: TextStyle(
                                  fontSize: 16.sp,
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
              delegate: _AudioManagerSearchHeaderMobile(
                extent: 56.h,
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
                      radius: 14.r,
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
                          vertical: 40.h,
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.search_off_rounded,
                              size: 40.sp,
                              color: AppColors.accentGold.withValues(
                                alpha: 0.55,
                              ),
                            ),
                            SizedBox(height: 10.h),
                            Text(
                              l10n.verseCardNoSurahResults,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 15.sp,
                                fontWeight: FontWeight.w600,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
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
                        return _AudioManagerSurahItemMobile(
                          key: ValueKey('audio_manager_surah_$surah'),
                          surah: surah,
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

class _AudioManagerSearchHeaderMobile extends SliverPersistentHeaderDelegate {
  final double extent;
  final TextEditingController controller;
  final FocusNode focusNode;
  final ValueNotifier<bool> hasQueryListenable;
  final String hintText;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;

  const _AudioManagerSearchHeaderMobile({
    required this.extent,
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
          fontSize: 14.sp,
          color: AppColors.textPrimary,
          fontWeight: FontWeight.w500,
        ),
        decoration: InputDecoration(
          hintText: hintText,
          hintStyle: TextStyle(
            fontSize: 13.sp,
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
                  bottom: BorderSide(color: AppColors.borderLight, width: 1),
                )
              : null,
        ),
        child: Padding(
          padding: EdgeInsets.fromLTRB(16.w, 4.h, 16.w, 8.h),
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
                    borderRadius: BorderRadius.circular(12.r),
                    border: Border.all(
                      color: hasQuery
                          ? AppColors.accentGold
                          : AppColors.accentGold.withValues(alpha: 0.28),
                      width: 1.2,
                    ),
                  ),
                  padding: EdgeInsets.symmetric(horizontal: 12.w),
                  child: Row(
                    children: [
                      Icon(
                        Icons.search_rounded,
                        color: AppColors.accentGold,
                        size: 20.sp,
                      ),
                      SizedBox(width: 8.w),
                      fieldChild!,
                      if (hasQuery)
                        GestureDetector(
                          onTap: onClear,
                          child: Padding(
                            padding: EdgeInsets.all(4.r),
                            child: Icon(
                              Icons.cancel_rounded,
                              color: AppColors.accentGold,
                              size: 18.sp,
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
  bool shouldRebuild(covariant _AudioManagerSearchHeaderMobile oldDelegate) {
    return extent != oldDelegate.extent ||
        hintText != oldDelegate.hintText ||
        controller != oldDelegate.controller ||
        focusNode != oldDelegate.focusNode ||
        hasQueryListenable != oldDelegate.hasQueryListenable;
  }
}

class _AudioManagerSurahItemMobile extends StatelessWidget {
  final int surah;
  final ValueNotifier<double> progressNotifier;
  final bool isActivelyDownloading;
  final VoidCallback onDownload;
  final VoidCallback onCancel;
  final VoidCallback onDelete;

  const _AudioManagerSurahItemMobile({
    super.key,
    required this.surah,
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
      margin: EdgeInsets.only(bottom: 8.h),
      constraints: BoxConstraints(minHeight: 58.h),
      decoration: BoxDecoration(
        color: AppColors.cardCream,
        borderRadius: BorderRadius.circular(12.r),
        border: Border.all(color: AppColors.borderLight),
        boxShadow: [
          BoxShadow(
            color: AppColors.textPrimary.withValues(alpha: 0.02),
            blurRadius: 4.r,
            offset: const Offset(0, 1),
          ),
        ],
      ),
      child: Material(
        type: MaterialType.transparency,
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 6.h),
          child: Row(
            children: [
              Container(
                width: 40.r,
                height: 40.r,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: AppColors.accentGold.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10.r),
                ),
                child: Text(
                  '$surah',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: (surah >= 100 ? 12.5 : 14).sp,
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
                    fontSize: 17.sp,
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
                          size: 21.r,
                        ),
                        SizedBox(width: 6.w),
                        IconButton(
                          icon: Icon(
                            Icons.delete_outline_rounded,
                            size: 20.r,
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
                      borderRadius: BorderRadius.circular(15.r),
                      child: SizedBox(
                        width: 30.r,
                        height: 30.r,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            CircularProgressIndicator(
                              value: progress <= 0.0 ? null : progress,
                              backgroundColor: AppColors.accentGold.withValues(
                                alpha: 0.15,
                              ),
                              color: AppColors.accentGold,
                              strokeWidth: 2.8.r,
                            ),
                            Icon(
                              Icons.pause_rounded,
                              size: 14.r,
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
                      borderRadius: BorderRadius.circular(14.r),
                      child: Container(
                        constraints: BoxConstraints(
                          minWidth: 54.w,
                          minHeight: 28.h,
                        ),
                        padding: EdgeInsets.symmetric(
                          horizontal: 8.w,
                          vertical: 3.h,
                        ),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: AppColors.accentGold.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(14.r),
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
                                fontSize: 10.5.sp,
                                fontWeight: FontWeight.w600,
                                color: AppColors.accentGold,
                              ),
                            ),
                            SizedBox(width: 3.w),
                            Icon(
                              Icons.download_rounded,
                              size: 13.r,
                              color: AppColors.accentGold,
                            ),
                          ],
                        ),
                      ),
                    );
                  }
                  return IconButton(
                    icon: Icon(Icons.download_rounded, size: 22.r),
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
