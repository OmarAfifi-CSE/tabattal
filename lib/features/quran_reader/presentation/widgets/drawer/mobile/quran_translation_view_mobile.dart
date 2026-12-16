import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:material_ui/material_ui.dart';
import 'package:scrollable_positioned_list/scrollable_positioned_list.dart';

import '../../../../../../core/constants/quran_constants.dart';
import '../../../../../../core/constants/quran_metadata.dart';
import '../../../../../../core/theme/app_colors.dart';
import '../../../../../../core/theme/app_text_styles.dart';
import '../../../../../../core/utils/arabic_text_utils.dart';
import '../../../../../../l10n/app_localizations.dart';
import '../../../../../quran_audio/presentation/bloc/audio_bloc.dart';
import '../../../../../quran_audio/presentation/bloc/audio_event.dart';
import '../../../../../quran_audio/presentation/bloc/audio_state.dart';
import '../../../../../quran_audio/presentation/widgets/shared/audio_settings_sheet.dart';
import '../shared/quran_translation_logic_mixin.dart';

class QuranTranslationViewMobile extends StatefulWidget {
  final int pageNumber;
  const QuranTranslationViewMobile({super.key, required this.pageNumber});

  @override
  State<QuranTranslationViewMobile> createState() =>
      _QuranTranslationViewMobileState();
}

class _QuranTranslationViewMobileState extends State<QuranTranslationViewMobile>
    with QuranTranslationLogicMixin<QuranTranslationViewMobile> {
  @override
  int get initialPageNumber => widget.pageNumber;
  Widget _buildLanguageSwitcher() {
    final currentId =
        translationResourceId ?? QuranConstants.defaultTranslationId;
    final isEn = currentId == QuranConstants.defaultTranslationId;
    final isId = currentId == QuranConstants.indonesianKemenagTranslationId;

    return Padding(
      padding: EdgeInsetsDirectional.only(end: 14.w),
      child: Center(
        child: Container(
          height: 32.h,
          padding: EdgeInsets.all(2.r),
          decoration: BoxDecoration(
            color: AppColors.surfaceCream,
            borderRadius: BorderRadius.circular(16.r),
            border: Border.all(
              color: AppColors.accentGold.withValues(alpha: 0.35),
              width: 1,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildLangPill(
                label: 'EN',
                isSelected: isEn,
                onTap: () =>
                    switchTranslation(QuranConstants.defaultTranslationId),
              ),
              SizedBox(width: 2.w),
              _buildLangPill(
                label: 'ID',
                isSelected: isId,
                onTap: () => switchTranslation(
                  QuranConstants.indonesianKemenagTranslationId,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLangPill({
    required String label,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeInOut,
        padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 3.h),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.accentGold : Colors.transparent,
          borderRadius: BorderRadius.circular(12.r),
        ),
        child: Center(
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12.sp,
              fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
              color: isSelected ? Colors.white : AppColors.textSecondary,
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return BlocListener<AudioBloc, AudioState>(
      listenWhen: (prev, curr) {
        if (curr is! AudioPlaying) return false;
        if (prev is! AudioPlaying) return true;
        return prev.currentVerseId != curr.currentVerseId;
      },
      listener: (context, state) {
        if (state is AudioPlaying) scrollToPlayingVerse(state.currentVerseId);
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
            if (minIndex >= 0 && minIndex < translationList.length) {
              final currentVerse = translationList[minIndex];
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
              l10n.translationTitle,
              style: TextStyle(
                color: AppColors.textPrimary,
                fontWeight: FontWeight.w600,
                fontSize: 22.sp,
              ),
            ),
            actions: [_buildLanguageSwitcher()],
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
                  if (minIndex >= 0 && minIndex < translationList.length) {
                    final currentVerse = translationList[minIndex];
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
          ),
          body: isLoadingInitial
              ? Center(
                  child: CupertinoActivityIndicator(
                    color: AppColors.accentGold,
                    radius: 14.r,
                  ),
                )
              : translationList.isEmpty
              ? Center(
                  child: Text(
                    l10n.noLocalTranslation,
                    style: TextStyle(
                      fontSize: 16.sp,
                      color: AppColors.textPrimary,
                    ),
                  ),
                )
              : ScrollablePositionedList.separated(
                  key: ValueKey('translation_list_$translationResourceId'),
                  itemScrollController: itemScrollController,
                  itemPositionsListener: itemPositionsListener,
                  initialScrollIndex: initialScrollIndex,
                  initialAlignment: 0.01,
                  padding: EdgeInsets.all(16.r),
                  itemCount: translationList.length + 1,
                  separatorBuilder: (context, index) => SizedBox(height: 20.h),
                  itemBuilder: (context, index) {
                    if (index == translationList.length) {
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

                    final item = translationList[index];

                    return Builder(
                      builder: (context) {
                        final audioStatus = context.select<AudioBloc, int>((
                          bloc,
                        ) {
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

                        return GestureDetector(
                          onTap: () => Navigator.pop(context, {
                            'page': item.page,
                            'verseKey': item.verseKey,
                          }),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 300),
                            padding: EdgeInsets.all(16.r),
                            decoration: BoxDecoration(
                              color: isPlaying
                                  ? AppColors.accentGold.withValues(alpha: 0.08)
                                  : AppColors.cardCream,
                              borderRadius: BorderRadius.circular(16.r),
                              border: Border.all(
                                color: isPlaying
                                    ? AppColors.accentGold
                                    : AppColors.borderLight,
                                width: isPlaying ? 2 : 1,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: AppColors.textPrimary.withValues(
                                    alpha: 0.04,
                                  ),
                                  blurRadius: 8,
                                  offset: const Offset(0, 3),
                                ),
                              ],
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Row(
                                  textDirection: TextDirection.rtl,
                                  children: [
                                    Container(
                                      padding: EdgeInsets.symmetric(
                                        horizontal: 10.w,
                                        vertical: 4.h,
                                      ),
                                      decoration: BoxDecoration(
                                        color: AppColors.accentGold.withValues(
                                          alpha: 0.12,
                                        ),
                                        borderRadius: BorderRadius.circular(
                                          8.r,
                                        ),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Text(
                                            Localizations.localeOf(context)
                                                        .languageCode !=
                                                    'ar'
                                                ? QuranMetadata.getSurahNameEnglish(
                                                    item.surah,
                                                  )
                                                : QuranMetadata.getSurahNameWithTashkeel(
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
                                            Localizations.localeOf(context)
                                                        .languageCode !=
                                                    'ar'
                                                ? '(${item.ayah})'
                                                : '﴿${item.ayah.toArabicDigits}﴾',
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
                                            ? Icons.pause_circle_filled_rounded
                                            : Icons.play_circle_fill_rounded,
                                        color: AppColors.accentGold,
                                        size: 32.r,
                                      ),
                                    ),
                                  ],
                                ),
                                SizedBox(height: 14.h),
                                Text.rich(
                                  TextSpan(
                                    children: [
                                      TextSpan(
                                        text:
                                            '${ArabicTextUtils.removeExtendedUthmaniChars(item.textUthmani)} ',
                                        style: AppTextStyles.quranText.copyWith(
                                          fontSize: 23.sp,
                                          height: 1.9,
                                          color: AppColors.textPrimary,
                                        ),
                                      ),
                                      TextSpan(
                                        text: '﴿${item.ayah.toArabicDigits}﴾',
                                        style: AppTextStyles.quranText.copyWith(
                                          fontFamily: 'Amiri',
                                          fontSize: 21.sp,
                                          height: 1.9,
                                          color: AppColors.textPrimary,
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
                                Text(
                                  item.translationText,
                                  textAlign: TextAlign.left,
                                  textDirection: TextDirection.ltr,
                                  style: TextStyle(
                                    fontSize: 17.sp,
                                    height: 1.7,
                                    color: AppColors.textPrimary.withValues(
                                      alpha: 0.82,
                                    ),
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
      ),
    );
  }
}
