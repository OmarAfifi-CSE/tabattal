import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:material_ui/material_ui.dart';
import 'package:scrollable_positioned_list/scrollable_positioned_list.dart';

import '../../../../../../core/constants/quran_metadata.dart';
import '../../../../../../core/theme/app_colors.dart';
import '../../../../../../core/theme/app_text_styles.dart';
import '../../../../../../core/utils/arabic_text_utils.dart';
import '../../../../../../core/widgets/mixed_direction_text.dart';
import '../../../../../../l10n/app_localizations.dart';
import '../../../../../quran_audio/presentation/bloc/audio_bloc.dart';
import '../../../../../quran_audio/presentation/bloc/audio_event.dart';
import '../../../../../quran_audio/presentation/bloc/audio_state.dart';
import '../../../../../quran_audio/presentation/widgets/desktop/audio_settings_sheet_desktop.dart';
import '../../shared/tafsir_selector_menu.dart';
import '../shared/quran_full_tafsir_logic_mixin.dart';

class QuranFullTafsirViewDesktop extends StatefulWidget {
  final int pageNumber;
  const QuranFullTafsirViewDesktop({super.key, required this.pageNumber});

  @override
  State<QuranFullTafsirViewDesktop> createState() =>
      _QuranFullTafsirViewDesktopState();
}

class _QuranFullTafsirViewDesktopState extends State<QuranFullTafsirViewDesktop>
    with QuranFullTafsirLogicMixin<QuranFullTafsirViewDesktop> {
  @override
  int get initialPageNumber => widget.pageNumber;
  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final isAr = Localizations.localeOf(context).languageCode == 'ar';
    final isLandscape =
        MediaQuery.sizeOf(context).width > MediaQuery.sizeOf(context).height;
    final horizontalPadding = isLandscape
        ? ((MediaQuery.sizeOf(context).width - 920) / 2).clamp(24.0, 400.0)
        : 18.w;

    return BlocListener<AudioBloc, AudioState>(
      listenWhen: (prev, curr) {
        if (curr is! AudioPlaying) return false;
        if (prev is! AudioPlaying) return true;
        return prev.currentVerseId != curr.currentVerseId;
      },
      listener: (context, state) {
        if (state is AudioPlaying) {
          scrollToPlayingVerse(state.currentVerseId);
        }
      },
      child: PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, dynamic result) {
          if (didPop) return;
          int pageToReturn = widget.pageNumber;
          String? verseKeyToReturn;
          final positions = itemPositionsListener.itemPositions.value;
          if (positions.isNotEmpty) {
            final minIndex = positions
                .map((p) => p.index)
                .reduce((a, b) => a < b ? a : b);
            if (minIndex >= 0 && minIndex < tafsirList.length) {
              final currentVerse = tafsirList[minIndex];
              pageToReturn = currentVerse.page;
              verseKeyToReturn = currentVerse.verseKey;
            }
          }
          Navigator.pop(context, {
            'page': pageToReturn,
            'verseKey': verseKeyToReturn,
          });
        },
        child: Scaffold(
          backgroundColor: AppColors.surfaceCream,
          appBar: AppBar(
            backgroundColor: AppColors.surfaceCream,
            elevation: 0,
            centerTitle: true,
            title: Text(
              l10n.fullTafsirTitle,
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
              onPressed: () {
                int pageToReturn = widget.pageNumber;
                String? verseKeyToReturn;
                final positions = itemPositionsListener.itemPositions.value;
                if (positions.isNotEmpty) {
                  final minIndex = positions
                      .map((p) => p.index)
                      .reduce((a, b) => a < b ? a : b);
                  if (minIndex >= 0 && minIndex < tafsirList.length) {
                    final currentVerse = tafsirList[minIndex];
                    pageToReturn = currentVerse.page;
                    verseKeyToReturn = currentVerse.verseKey;
                  }
                }
                Navigator.pop(context, {
                  'page': pageToReturn,
                  'verseKey': verseKeyToReturn,
                });
              },
            ),
            actions: [
              TafsirSelectorMenu(
                selectedId: tafsirResourceId,
                options: TafsirOption.getLocalizedOptions(
                  context,
                  downloadedIds: downloadedTafsirs,
                  activeDownloadingId: isDownloading
                      ? downloadingResourceId
                      : null,
                  activeDownloadProgress: downloadProgress,
                ),
                onSelected: changeTafsir,
                itemHeight: 46.h,
                itemFontSize: 17.sp,
              ),
              SizedBox(width: 8.w),
            ],
          ),
          body: Column(
            children: [
              if ((isDownloading || downloadError != null) &&
                  tafsirList.isNotEmpty)
                Container(
                  margin: EdgeInsets.all(16.r),
                  padding: EdgeInsets.all(14.r),
                  decoration: BoxDecoration(
                    color: downloadError != null
                        ? Colors.red.withValues(alpha: 0.1)
                        : AppColors.accentGold.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(14.r),
                  ),
                  child: Row(
                    children: [
                      if (isDownloading)
                        CupertinoActivityIndicator(
                          radius: 10.r,
                          color: AppColors.accentGold,
                        )
                      else
                        Icon(
                          Icons.error_outline,
                          size: 20.sp,
                          color: Colors.red,
                        ),
                      SizedBox(width: 12.w),
                      Expanded(
                        child: Text(
                          isDownloading
                              ? l10n.downloadingTafsir(
                                  (downloadProgress * 100).toInt(),
                                )
                              : downloadError!,
                          style: AppTextStyles.menuItemText.copyWith(
                            fontSize: 15.sp,
                            color: downloadError != null
                                ? Colors.red
                                : AppColors.accentGold,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              Expanded(
                child: isLoadingInitial
                    ? Center(
                        child: CupertinoActivityIndicator(
                          color: AppColors.accentGold,
                          radius: 18.r,
                        ),
                      )
                    : tafsirList.isEmpty
                    ? Center(
                        child: isDownloading
                            ? Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  CupertinoActivityIndicator(
                                    color: AppColors.accentGold,
                                    radius: 20.r,
                                  ),
                                  SizedBox(height: 16.h),
                                  Text(
                                    l10n.downloadingTafsir(
                                      (downloadProgress * 100).toInt(),
                                    ),
                                    style: AppTextStyles.menuItemText.copyWith(
                                      color: AppColors.textPrimary,
                                      fontSize: 18.sp,
                                    ),
                                  ),
                                ],
                              )
                            : (downloadError != null
                                  ? Padding(
                                      padding: EdgeInsets.all(24.r),
                                      child: Column(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: [
                                          Icon(
                                            Icons.error_outline,
                                            size: 44.sp,
                                            color: Colors.red,
                                          ),
                                          SizedBox(height: 14.h),
                                          Text(
                                            downloadError!,
                                            textAlign: TextAlign.center,
                                            style: TextStyle(
                                              fontSize: 17.sp,
                                              color: Colors.red,
                                            ),
                                          ),
                                          SizedBox(height: 20.h),
                                          ElevatedButton(
                                            onPressed: () => startDownload(
                                              downloadingResourceId ??
                                                  tafsirResourceId,
                                            ),
                                            style: ElevatedButton.styleFrom(
                                              backgroundColor:
                                                  AppColors.accentGold,
                                              foregroundColor: Colors.white,
                                              padding: EdgeInsets.symmetric(
                                                horizontal: 24.w,
                                                vertical: 12.h,
                                              ),
                                            ),
                                            child: Text(
                                              l10n.retry,
                                              style: TextStyle(fontSize: 16.sp),
                                            ),
                                          ),
                                        ],
                                      ),
                                    )
                                  : Text(
                                      l10n.noLocalData,
                                      style: TextStyle(
                                        fontSize: 18.sp,
                                        color: AppColors.textPrimary,
                                      ),
                                    )),
                      )
                    : ScrollablePositionedList.separated(
                        itemScrollController: itemScrollController,
                        itemPositionsListener: itemPositionsListener,
                        initialScrollIndex: initialScrollIndex,
                        initialAlignment: 0.01,
                        padding: EdgeInsets.symmetric(
                          horizontal: horizontalPadding,
                          vertical: 18.h,
                        ),
                        itemCount: tafsirList.length + 1,
                        separatorBuilder: (context, index) =>
                            SizedBox(height: 20.h),
                        itemBuilder: (context, index) {
                          if (index == tafsirList.length) {
                            return isLoadingMore
                                ? Padding(
                                    padding: EdgeInsets.all(16.r),
                                    child: Center(
                                      child: CupertinoActivityIndicator(
                                        color: AppColors.accentGold,
                                        radius: 14.r,
                                      ),
                                    ),
                                  )
                                : const SizedBox.shrink();
                          }

                          final item = tafsirList[index];

                          return Builder(
                            builder: (context) {
                              final audioStatus = context
                                  .select<AudioBloc, int>((bloc) {
                                    final state = bloc.state;
                                    if (state is AudioPlaying &&
                                        state.currentVerseId == item.verseId) {
                                      return 1;
                                    }
                                    if (state is AudioPaused &&
                                        state.currentVerseId == item.verseId) {
                                      return 2;
                                    }
                                    return 0;
                                  });
                              final isPlaying = audioStatus != 0;
                              final isActive = isPlaying;

                              return GestureDetector(
                                onTap: () {
                                  // Navigate back to this verse in the Quran
                                  Navigator.pop(context, {
                                    'page': item.page,
                                    'verseKey': item.verseKey,
                                  });
                                },
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 300),
                                  padding: EdgeInsets.all(18.r),
                                  decoration: BoxDecoration(
                                    color: isActive
                                        ? AppColors.accentGold.withValues(
                                            alpha: 0.08,
                                          )
                                        : AppColors.cardCream,
                                    borderRadius: BorderRadius.circular(18.r),
                                    border: Border.all(
                                      color: isActive
                                          ? AppColors.accentGold
                                          : AppColors.borderLight,
                                      width: isActive ? 2.w : 1.w,
                                    ),
                                    boxShadow: [
                                      BoxShadow(
                                        color: AppColors.textPrimary.withValues(
                                          alpha: 0.04,
                                        ),
                                        blurRadius: 8.r,
                                        offset: Offset(0, 3.h),
                                      ),
                                    ],
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      // Header row: surah name, ayah number, play button
                                      Row(
                                        textDirection: TextDirection.rtl,
                                        children: [
                                          Container(
                                            padding: EdgeInsets.symmetric(
                                              horizontal: 14.w,
                                              vertical: 6.h,
                                            ),
                                            decoration: BoxDecoration(
                                              color: AppColors.accentGold
                                                  .withValues(alpha: 0.12),
                                              borderRadius:
                                                  BorderRadius.circular(10.r),
                                            ),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Text(
                                                  isAr
                                                      ? QuranMetadata.getSurahNameWithTashkeel(
                                                          item.surah,
                                                        )
                                                      : QuranMetadata.getSurahNameEnglish(
                                                          item.surah,
                                                        ),
                                                  style: TextStyle(
                                                    fontWeight: FontWeight.w600,
                                                    color: AppColors.accentGold,
                                                    fontSize: 20.sp,
                                                  ),
                                                ),
                                                SizedBox(width: 8.w),
                                                Text(
                                                  isAr
                                                      ? '﴿${item.ayah.toArabicDigits}﴾'
                                                      : '(${item.ayah})',
                                                  style: TextStyle(
                                                    fontWeight: FontWeight.w600,
                                                    color: AppColors.accentGold,
                                                    fontSize: 18.sp,
                                                    fontFamily: 'Amiri',
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          const Spacer(),
                                          GestureDetector(
                                            onTap: () {
                                              if (audioStatus == 1) {
                                                context.read<AudioBloc>().add(
                                                  const PauseAudio(),
                                                );
                                              } else if (audioStatus == 2) {
                                                context.read<AudioBloc>().add(
                                                  const ResumeAudio(),
                                                );
                                              } else {
                                                showAudioSettingsSheetDesktop(
                                                  context,
                                                  verseId: item.verseId,
                                                );
                                              }
                                            },
                                            child: Icon(
                                              audioStatus == 1
                                                  ? Icons
                                                        .pause_circle_filled_rounded
                                                  : Icons
                                                        .play_circle_fill_rounded,
                                              color: AppColors.accentGold,
                                              size: 36.sp,
                                            ),
                                          ),
                                        ],
                                      ),
                                      SizedBox(height: 16.h),
                                      // Quranic text
                                      Text.rich(
                                        TextSpan(
                                          children: [
                                            TextSpan(
                                              text:
                                                  '${ArabicTextUtils.removeExtendedUthmaniChars(item.textUthmani)} ',
                                              style: AppTextStyles.quranText
                                                  .copyWith(
                                                    fontSize: 28.sp,
                                                    height: 1.95,
                                                    color:
                                                        AppColors.textPrimary,
                                                  ),
                                            ),
                                            TextSpan(
                                              text:
                                                  '﴿${item.ayah.toArabicDigits}﴾',
                                              style: AppTextStyles.quranText
                                                  .copyWith(
                                                    fontFamily: 'Amiri',
                                                    fontSize: 26.sp,
                                                    height: 1.95,
                                                    color:
                                                        AppColors.textPrimary,
                                                  ),
                                            ),
                                          ],
                                        ),
                                        textAlign: TextAlign.right,
                                        textDirection: TextDirection.rtl,
                                      ),
                                      SizedBox(height: 14.h),
                                      Divider(color: AppColors.divider),
                                      SizedBox(height: 12.h),
                                      if (item.groupVerseRange != null) ...[
                                        Align(
                                          alignment: isAr
                                              ? Alignment.centerRight
                                              : Alignment.centerLeft,
                                          child: Container(
                                            margin: EdgeInsets.only(
                                              bottom: 12.h,
                                            ),
                                            padding: EdgeInsets.symmetric(
                                              horizontal: 12.w,
                                              vertical: 6.h,
                                            ),
                                            decoration: BoxDecoration(
                                              color: AppColors.accentGold
                                                  .withValues(alpha: 0.12),
                                              borderRadius:
                                                  BorderRadius.circular(22.r),
                                              border: Border.all(
                                                color: AppColors.accentGold
                                                    .withValues(alpha: 0.3),
                                                width: 1.w,
                                              ),
                                            ),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Icon(
                                                  item.isGroupContinuation
                                                      ? Icons.link_rounded
                                                      : Icons
                                                            .collections_bookmark_rounded,
                                                  size: 17.sp,
                                                  color: AppColors.accentGold,
                                                ),
                                                SizedBox(width: 8.w),
                                                Text(
                                                  item.isGroupContinuation
                                                      ? l10n.tafsirGroupContinuation(
                                                          isAr
                                                              ? ArabicTextUtils.convertEnglishToArabicDigits(
                                                                  item.groupVerseRange!,
                                                                )
                                                              : item.groupVerseRange!,
                                                        )
                                                      : l10n.tafsirGroupRange(
                                                          isAr
                                                              ? ArabicTextUtils.convertEnglishToArabicDigits(
                                                                  item.groupVerseRange!,
                                                                )
                                                              : item.groupVerseRange!,
                                                        ),
                                                  style: TextStyle(
                                                    fontSize: 15.sp,
                                                    fontWeight: FontWeight.w600,
                                                    color: AppColors.accentGold,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ],
                                      // Tafsir text
                                      MixedDirectionText(
                                        text: item.tafsirText,
                                        style: TextStyle(
                                          fontSize: 21.sp,
                                          height: 1.85,
                                          color: AppColors.textPrimary
                                              .withValues(alpha: 0.88),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
