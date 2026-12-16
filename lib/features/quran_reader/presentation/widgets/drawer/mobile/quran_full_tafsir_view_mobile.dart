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
import '../../../../../quran_audio/presentation/widgets/shared/audio_settings_sheet.dart';
import '../../shared/tafsir_selector_menu.dart';
import '../shared/quran_full_tafsir_logic_mixin.dart';

class QuranFullTafsirViewMobile extends StatefulWidget {
  final int pageNumber;
  const QuranFullTafsirViewMobile({super.key, required this.pageNumber});

  @override
  State<QuranFullTafsirViewMobile> createState() =>
      _QuranFullTafsirViewMobileState();
}

class _QuranFullTafsirViewMobileState extends State<QuranFullTafsirViewMobile>
    with QuranFullTafsirLogicMixin<QuranFullTafsirViewMobile> {
  @override
  int get initialPageNumber => widget.pageNumber;
  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final isAr = Localizations.localeOf(context).languageCode == 'ar';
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
                fontSize: 22.sp,
              ),
            ),
            leading: IconButton(
              icon: Icon(
                Icons.arrow_back_rounded,
                color: AppColors.textPrimary,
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
                itemHeight: 38,
                itemFontSize: 14.sp,
              ),
            ],
          ),
          body: Column(
            children: [
              if ((isDownloading || downloadError != null) &&
                  tafsirList.isNotEmpty)
                Container(
                  margin: EdgeInsets.all(16.r),
                  padding: EdgeInsets.all(12.r),
                  decoration: BoxDecoration(
                    color: downloadError != null
                        ? Colors.red.withValues(alpha: 0.1)
                        : AppColors.accentGold.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12.r),
                  ),
                  child: Row(
                    children: [
                      if (isDownloading)
                        CupertinoActivityIndicator(
                          radius: 8.r,
                          color: AppColors.accentGold,
                        )
                      else
                        Icon(
                          Icons.error_outline,
                          size: 16.r,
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
                            fontSize: 12.sp,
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
                          radius: 14.r,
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
                                    radius: 16.r,
                                  ),
                                  SizedBox(height: 16.h),
                                  Text(
                                    l10n.downloadingTafsir(
                                      (downloadProgress * 100).toInt(),
                                    ),
                                    style: AppTextStyles.menuItemText.copyWith(
                                      color: AppColors.textPrimary,
                                      fontSize: 14.sp,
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
                                            size: 36.r,
                                            color: Colors.red,
                                          ),
                                          SizedBox(height: 12.h),
                                          Text(
                                            downloadError!,
                                            textAlign: TextAlign.center,
                                            style: TextStyle(
                                              fontSize: 14.sp,
                                              color: Colors.red,
                                            ),
                                          ),
                                          SizedBox(height: 16.h),
                                          ElevatedButton(
                                            onPressed: () => startDownload(
                                              downloadingResourceId ??
                                                  tafsirResourceId,
                                            ),
                                            style: ElevatedButton.styleFrom(
                                              backgroundColor:
                                                  AppColors.accentGold,
                                              foregroundColor: Colors.white,
                                            ),
                                            child: Text(l10n.retry),
                                          ),
                                        ],
                                      ),
                                    )
                                  : Text(
                                      l10n.noLocalData,
                                      style: TextStyle(
                                        fontSize: 16.sp,
                                        color: AppColors.textPrimary,
                                      ),
                                    )),
                      )
                    : ScrollablePositionedList.separated(
                        itemScrollController: itemScrollController,
                        itemPositionsListener: itemPositionsListener,
                        initialScrollIndex: initialScrollIndex,
                        initialAlignment: 0.01,
                        padding: EdgeInsets.all(16.r),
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
                                        radius: 12.r,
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
                                  padding: EdgeInsets.all(16.r),
                                  decoration: BoxDecoration(
                                    color: isActive
                                        ? AppColors.accentGold.withValues(
                                            alpha: 0.08,
                                          )
                                        : AppColors.cardCream,
                                    borderRadius: BorderRadius.circular(16.r),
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
                                        offset: const Offset(0, 3),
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
                                              horizontal: 10.w,
                                              vertical: 4.h,
                                            ),
                                            decoration: BoxDecoration(
                                              color: AppColors.accentGold
                                                  .withValues(alpha: 0.12),
                                              borderRadius:
                                                  BorderRadius.circular(8.r),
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
                                                    fontSize: 16.sp,
                                                  ),
                                                ),
                                                SizedBox(width: 6.w),
                                                Text(
                                                  isAr
                                                      ? '﴿${item.ayah.toArabicDigits}﴾'
                                                      : '(${item.ayah})',
                                                  style: TextStyle(
                                                    fontWeight: FontWeight.w600,
                                                    color: AppColors.accentGold,
                                                    fontSize: 14.sp,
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
                                                showAudioSettingsSheet(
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
                                              size: 32.r,
                                            ),
                                          ),
                                        ],
                                      ),
                                      SizedBox(height: 14.h),
                                      // Quranic text
                                      Text.rich(
                                        TextSpan(
                                          children: [
                                            TextSpan(
                                              text:
                                                  '${ArabicTextUtils.removeExtendedUthmaniChars(item.textUthmani)} ',
                                              style: AppTextStyles.quranText
                                                  .copyWith(
                                                    fontSize: 23.sp,
                                                    height: 1.9,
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
                                                    fontSize: 21.sp,
                                                    height: 1.9,
                                                    color:
                                                        AppColors.textPrimary,
                                                  ),
                                            ),
                                          ],
                                        ),
                                        textAlign: TextAlign.right,
                                        textDirection: TextDirection.rtl,
                                      ),
                                      SizedBox(height: 12.h),
                                      Divider(color: AppColors.divider),
                                      SizedBox(height: 10.h),
                                      if (item.groupVerseRange != null) ...[
                                        Align(
                                          alignment: isAr
                                              ? Alignment.centerRight
                                              : Alignment.centerLeft,
                                          child: Container(
                                            margin: EdgeInsets.only(
                                              bottom: 10.h,
                                            ),
                                            padding: EdgeInsets.symmetric(
                                              horizontal: 10.w,
                                              vertical: 5.h,
                                            ),
                                            decoration: BoxDecoration(
                                              color: AppColors.accentGold
                                                  .withValues(alpha: 0.12),
                                              borderRadius:
                                                  BorderRadius.circular(20.r),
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
                                                  size: 14.r,
                                                  color: AppColors.accentGold,
                                                ),
                                                SizedBox(width: 6.w),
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
                                                    fontSize: 12.sp,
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
                                          fontSize: 17.sp,
                                          height: 1.7,
                                          color: AppColors.textPrimary
                                              .withValues(alpha: 0.82),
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
