import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../core/bloc/volume/app_volume_cubit.dart';
import '../../../../../core/constants/quran_metadata.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../../l10n/app_localizations.dart';
import '../../../../quran_audio/presentation/bloc/audio_bloc.dart';
import '../../../../quran_audio/presentation/bloc/audio_event.dart';
import '../../../../quran_reader/data/models/verse_model.dart';
import '../../../../quran_video_studio/data/repositories/video_studio_repository_impl.dart';
import '../../../../quran_video_studio/data/services/video_export_service.dart';
import '../../../../quran_video_studio/domain/entities/video_enums.dart';
import '../../../../quran_video_studio/domain/entities/video_project_config.dart';
import '../../../../quran_video_studio/presentation/bloc/video_studio_bloc.dart';
import '../../../../quran_video_studio/presentation/bloc/video_studio_event.dart';
import '../../../../quran_video_studio/presentation/bloc/video_studio_state.dart';
import '../../../../quran_video_studio/presentation/utils/video_studio_error_helper.dart';
import '../../../../quran_video_studio/presentation/widgets/mobile/video_aspect_ratio_bar_mobile.dart';
import '../../../../quran_video_studio/presentation/widgets/mobile/video_background_selector_mobile.dart';
import '../../../../quran_video_studio/presentation/widgets/mobile/video_options_selector_mobile.dart';
import '../../../../quran_video_studio/presentation/widgets/mobile/video_range_picker_mobile.dart';
import '../../../../quran_video_studio/presentation/widgets/mobile/video_reciter_selector_mobile.dart';
import '../../../../quran_video_studio/presentation/widgets/mobile/video_theme_selector_mobile.dart';
import '../../../../quran_video_studio/presentation/widgets/shared/video_fullscreen_preview_modal.dart';
import '../../../../quran_video_studio/presentation/widgets/shared/video_preview_viewport.dart';
import '../shared/mixins/verse_card_generator_logic_mixin.dart';
import '../shared/models/verse_card_theme.dart';
import '../shared/widgets/verse_card_action_buttons.dart';
import '../shared/widgets/verse_card_content_preview.dart';
import '../shared/widgets/verse_card_format_selector.dart';
import '../shared/widgets/verse_card_full_page_preview.dart';
import '../shared/widgets/verse_card_options_bar.dart';
import '../shared/widgets/verse_card_range_picker.dart';
import '../shared/widgets/verse_card_text_preview.dart';
import '../shared/widgets/verse_card_theme_selector.dart';

// Re-export models for external consumers
export '../shared/models/verse_card_theme.dart';

/// Shows the unified Verse Card & Video Generator modal (Mobile).
void showVerseCardGeneratorModalMobile(
  BuildContext context, {
  required VerseModel verse,
  String? tafsirText,
  String? translationText,
  GlobalKey? pageRepaintKey,
  int? pageNumber,
  ShareFormat initialFormat = ShareFormat.video,
  List<VerseModel>? initialVerses,
}) {
  try {
    context.read<AudioBloc>().add(const PauseAudio());
  } catch (_) {}

  final maxSheetHeight = MediaQuery.sizeOf(context).height * 0.90;
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.cardCream,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24.r)),
    ),
    builder: (ctx) => ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxSheetHeight),
      child: VerseCardGeneratorSheetMobile(
        verse: verse,
        tafsirText: tafsirText,
        translationText: translationText,
        pageRepaintKey: pageRepaintKey,
        pageNumber: pageNumber,
        initialFormat: initialFormat,
        initialVerses: initialVerses,
      ),
    ),
  );
}

class VerseCardGeneratorSheetMobile extends StatelessWidget {
  final VerseModel verse;
  final String? tafsirText;
  final String? translationText;
  final GlobalKey? pageRepaintKey;
  final int? pageNumber;
  final ShareFormat initialFormat;
  final List<VerseModel>? initialVerses;

  const VerseCardGeneratorSheetMobile({
    super.key,
    required this.verse,
    this.tafsirText,
    this.translationText,
    this.pageRepaintKey,
    this.pageNumber,
    this.initialFormat = ShareFormat.video,
    this.initialVerses,
  });

  @override
  Widget build(BuildContext context) {
    final surahNum = int.tryParse(verse.verseKey.split(':')[0]) ?? 1;
    final langCode = Localizations.localeOf(context).languageCode;
    return BlocProvider(
      create: (context) {
        AppVolumeCubit? volumeCubit;
        try {
          volumeCubit = context.read<AppVolumeCubit>();
        } catch (_) {}
        return VideoStudioBloc(
          repository: VideoStudioRepositoryImpl(),
          initialConfig: VideoProjectConfig(
            surahNumber: surahNum,
            startAyah: verse.verseNumber,
            endAyah: verse.verseNumber,
            languageCode: langCode,
            isEnglish: langCode == 'en',
          ),
          appVolumeCubit: volumeCubit,
        )..add(
          VideoStudioInitRequested(
            surahNumber: surahNum,
            startAyah: verse.verseNumber,
            endAyah: verse.verseNumber,
            verses: initialVerses ?? [verse],
          ),
        );
      },
      child: _VerseCardGeneratorSheetContentMobile(
        verse: verse,
        tafsirText: tafsirText,
        translationText: translationText,
        pageRepaintKey: pageRepaintKey,
        pageNumber: pageNumber,
        initialFormat: initialFormat,
      ),
    );
  }
}

class _VerseCardGeneratorSheetContentMobile extends StatefulWidget {
  final VerseModel verse;
  final String? tafsirText;
  final String? translationText;
  final GlobalKey? pageRepaintKey;
  final int? pageNumber;
  final ShareFormat initialFormat;

  const _VerseCardGeneratorSheetContentMobile({
    required this.verse,
    this.tafsirText,
    this.translationText,
    this.pageRepaintKey,
    this.pageNumber,
    required this.initialFormat,
  });

  @override
  State<_VerseCardGeneratorSheetContentMobile> createState() =>
      _VerseCardGeneratorSheetContentMobileState();
}

class _VerseCardGeneratorSheetContentMobileState
    extends State<_VerseCardGeneratorSheetContentMobile>
    with VerseCardGeneratorLogicMixin<_VerseCardGeneratorSheetContentMobile> {
  @override
  VerseModel get initialVerse => widget.verse;

  @override
  String? get initialTranslationText => widget.translationText;

  @override
  GlobalKey? get initialPageRepaintKey => widget.pageRepaintKey;

  @override
  int? get initialPageNumber => widget.pageNumber;

  @override
  ShareFormat get initialShareFormat => widget.initialFormat;
  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final isAr = Localizations.localeOf(context).languageCode == 'ar';
    final bottomSafeArea = MediaQuery.paddingOf(context).bottom;
    final viewInsetsBottom = MediaQuery.viewInsetsOf(context).bottom;
    final maxSheetHeight = MediaQuery.sizeOf(context).height * 0.88;

    return PopScope(
      canPop: true,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) {
          context.read<VideoStudioBloc>().add(
            const VideoStudioPlaybackPaused(),
          );
        }
      },
      child: BlocConsumer<VideoStudioBloc, VideoStudioState>(
        listener: (context, videoState) async {
          if (videoState.errorMessage != null &&
              videoState.errorMessage!.isNotEmpty) {
            if (isExportDialogOpen) {
              dismissExportDialog();
            }
            if (mounted && selectedFormat == ShareFormat.video) {
              setState(() {
                statusMessage = VideoStudioErrorHelper.getLocalizedError(
                  context,
                  videoState.errorMessage,
                );
                isSuccessStatus = false;
              });
            }
          } else if (videoState.exportProgress.isRendering &&
              !isExportDialogOpen) {
            showExportDialog(context, context.read<VideoStudioBloc>());
          } else if (videoState.exportProgress.isCompleted &&
              isExportDialogOpen) {
            dismissExportDialog();

            final outputPath = videoState.exportProgress.outputPath;
            if (outputPath != null && outputPath.isNotEmpty) {
              if (videoState.pendingExportAction == VideoExportAction.share) {
                await VideoExportService.shareOutput(filePath: outputPath);
              } else {
                final surahName = QuranMetadata.getSurahName(
                  videoState.config.surahNumber,
                );
                final suggestedName =
                    'Tabattal_${surahName}_${videoState.config.startAyah}-${videoState.config.endAyah}.mp4';
                final saved = await VideoExportService.saveVideo(
                  filePath: outputPath,
                  suggestedName: suggestedName,
                );
                if (mounted && saved != null) {
                  final isDesktopOrWeb =
                      kIsWeb ||
                      (!kIsWeb &&
                          (Platform.isWindows ||
                              Platform.isLinux ||
                              Platform.isMacOS));
                  setState(() {
                    statusMessage = saved
                        ? (isDesktopOrWeb
                              ? l10n.videoStudioDownloadedSuccess
                              : l10n.videoStudioSavedSuccess)
                        : (isDesktopOrWeb
                              ? l10n.videoStudioDownloadedError
                              : l10n.videoStudioSavedError);
                    isSuccessStatus = saved;
                  });
                }
              }
            }
          }
        },
        builder: (context, videoState) {
          return Directionality(
            textDirection: isAr ? TextDirection.rtl : TextDirection.ltr,
            child: ConstrainedBox(
              constraints: BoxConstraints(maxHeight: maxSheetHeight),
              child: Container(
                decoration: BoxDecoration(
                  color: AppColors.cardCream,
                  borderRadius: BorderRadius.vertical(
                    top: Radius.circular(24.r),
                  ),
                ),
                padding: EdgeInsets.only(
                  left: 16.w,
                  right: 16.w,
                  top: 16.h,
                  bottom: bottomSafeArea + viewInsetsBottom,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: AnimatedSwitcher(
                            duration: const Duration(milliseconds: 220),
                            reverseDuration: const Duration(milliseconds: 140),
                            switchInCurve: Curves.easeOutCubic,
                            switchOutCurve: Curves.easeInCubic,
                            layoutBuilder: (currentChild, previousChildren) {
                              return Stack(
                                alignment: AlignmentDirectional.centerStart,
                                children: <Widget>[
                                  ...previousChildren,
                                  ?currentChild,
                                ],
                              );
                            },
                            transitionBuilder: (child, animation) =>
                                FadeTransition(
                                  opacity: animation,
                                  child: child,
                                ),
                            child: Align(
                              alignment: AlignmentDirectional.centerStart,
                              key: ValueKey(selectedFormat),
                              child: Text(
                                getDynamicSheetTitle(l10n),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 17.sp,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                            ),
                          ),
                        ),
                        IconButton(
                          onPressed: () {
                            context.read<VideoStudioBloc>().add(
                              const VideoStudioPlaybackPaused(),
                            );
                            Navigator.pop(context);
                          },
                          icon: const Icon(Icons.close_rounded),
                          splashRadius: 20,
                        ),
                      ],
                    ),
                    const Divider(height: 1),
                    SizedBox(height: 10.h),
                    Flexible(
                      child: SingleChildScrollView(
                        controller: scrollController,
                        physics: const ClampingScrollPhysics(
                          parent: AlwaysScrollableScrollPhysics(),
                        ),
                        child: Column(
                          children: [
                            // ---------------- PREVIEW AREA ----------------
                            AnimatedSize(
                              duration: const Duration(milliseconds: 280),
                              curve: Curves.easeInOutCubic,
                              alignment: Alignment.topCenter,
                              child: AnimatedSwitcher(
                                duration: const Duration(milliseconds: 240),
                                reverseDuration: const Duration(
                                  milliseconds: 160,
                                ),
                                switchInCurve: Curves.easeOutCubic,
                                switchOutCurve: Curves.easeInCubic,
                                layoutBuilder:
                                    (currentChild, previousChildren) {
                                      return Stack(
                                        alignment: Alignment.topCenter,
                                        children: <Widget>[
                                          ...previousChildren,
                                          ?currentChild,
                                        ],
                                      );
                                    },
                                transitionBuilder: (child, animation) {
                                  return FadeTransition(
                                    opacity: animation,
                                    child: child,
                                  );
                                },
                                child: _buildPreviewArea(videoState),
                              ),
                            ),
                            SizedBox(height: 14.h),

                            // ---------------- FORMAT SELECTOR ----------------
                            VerseCardFormatSelector(
                              selectedFormat: selectedFormat,
                              onFormatChanged: (newFormat) =>
                                  handleFormatChanged(newFormat, videoState),
                            ),

                            // ---------------- DYNAMIC OPTIONS PER FORMAT ----------------
                            AnimatedSize(
                              duration: const Duration(milliseconds: 280),
                              curve: Curves.easeInOutCubic,
                              alignment: Alignment.topCenter,
                              child: AnimatedSwitcher(
                                duration: const Duration(milliseconds: 240),
                                reverseDuration: const Duration(
                                  milliseconds: 160,
                                ),
                                switchInCurve: Curves.easeOutCubic,
                                switchOutCurve: Curves.easeInCubic,
                                layoutBuilder:
                                    (currentChild, previousChildren) {
                                      return Stack(
                                        alignment: Alignment.topCenter,
                                        children: <Widget>[
                                          ...previousChildren,
                                          ?currentChild,
                                        ],
                                      );
                                    },
                                transitionBuilder: (child, animation) {
                                  return FadeTransition(
                                    opacity: animation,
                                    child: child,
                                  );
                                },
                                child: _buildOptionsArea(videoState),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    SizedBox(height: 12.h),

                    // ---------------- ACTION BUTTONS ----------------
                    VerseCardActionButtons(
                      selectedFormat: selectedFormat,
                      isSharing: isSharing,
                      isSaving: isSaving,
                      isExportingVideo:
                          videoState.exportProgress.isRendering ||
                          videoState.isPreparingAudio,
                      isImageActionDisabled: isFullPageActionDisabled,
                      onShare: shareCard,
                      onSave: saveCardImage,
                      onCopyText: () => copyTextToClipboard(context),
                      onShareVideo: () {
                        final bloc = context.read<VideoStudioBloc>();
                        showExportDialog(context, bloc);
                        bloc.add(
                          const VideoStudioExportStarted(
                            action: VideoExportAction.share,
                          ),
                        );
                      },
                      onSaveVideo: () {
                        final bloc = context.read<VideoStudioBloc>();
                        showExportDialog(context, bloc);
                        bloc.add(
                          const VideoStudioExportStarted(
                            action: VideoExportAction.saveToGallery,
                          ),
                        );
                      },
                      statusMessage:
                          statusMessage ??
                          (selectedFormat == ShareFormat.video &&
                                  videoState.errorMessage != null &&
                                  videoState.errorMessage!.isNotEmpty
                              ? VideoStudioErrorHelper.getLocalizedError(
                                  context,
                                  videoState.errorMessage,
                                )
                              : null),
                      isSuccessStatus: statusMessage != null
                          ? isSuccessStatus
                          : false,
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildPreviewArea(VideoStudioState videoState) {
    switch (selectedFormat) {
      case ShareFormat.video:
        return KeyedSubtree(
          key: const ValueKey('video_studio_preview'),
          child: VideoPreviewViewport(
            state: videoState,
            onTogglePlay: () {
              context.read<VideoStudioBloc>().add(
                const VideoStudioPlaybackToggled(),
              );
            },
            onVerseIndexChanged: (index) {
              context.read<VideoStudioBloc>().add(
                VideoStudioActiveVerseIndexChanged(index),
              );
            },
            onOpenFullscreen: () {
              VideoFullscreenPreviewModal.show(context);
            },
          ),
        );

      case ShareFormat.image:
        return RepaintBoundary(
          key: repaintKey,
          child: Container(
            key: const ValueKey('image_card_preview'),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16.r),
            ),
            padding: EdgeInsets.symmetric(vertical: 4.h),
            child: VerseCardContentPreview(
              theme: activeTheme,
              surahNumber: surahNumber,
              startAyah: startAyah,
              endAyah: endAyah,
              verseTextUthmani: verseTextUthmani,
              qcfSpans: qcfSpans,
              isLoadingText: isLoadingText,
              includeTafsir: includeTafsir,
              tafsirText: tafsirText,
              isLoadingTafsir: isLoadingTafsir,
              includeTranslation: includeTranslation,
              translationText: translationText,
              isLoadingTranslation: isLoadingTranslation,
            ),
          ),
        );

      case ShareFormat.text:
        return KeyedSubtree(
          key: const ValueKey('text_preview'),
          child: Container(
            padding: EdgeInsets.symmetric(vertical: 4.h),
            child: VerseCardTextPreview(
              theme: activeTheme,
              surahNumber: surahNumber,
              startAyah: startAyah,
              endAyah: endAyah,
              verseTextUthmani: verseTextUthmani,
              qcfSpans: qcfSpans,
              isLoadingText: isLoadingText,
              includeTafsir: includeTafsir,
              tafsirText: tafsirText,
              isLoadingTafsir: isLoadingTafsir,
              includeTranslation: includeTranslation,
              translationText: translationText,
              isLoadingTranslation: isLoadingTranslation,
            ),
          ),
        );

      case ShareFormat.fullPage:
        return RepaintBoundary(
          key: repaintKey,
          child: Container(
            key: const ValueKey('full_page_preview'),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16.r),
            ),
            padding: EdgeInsets.symmetric(vertical: 4.h),
            child: VerseCardFullPagePreview(
              theme: activeTheme,
              isCapturingSnapshot: isCapturingSnapshot,
              pageSnapshot: pageSnapshot,
              onRetryCapture: () => loadFullPageData(forceRecapture: true),
            ),
          ),
        );
    }
  }

  Widget _buildOptionsArea(VideoStudioState videoState) {
    final config = videoState.config;

    switch (selectedFormat) {
      case ShareFormat.video:
        return Column(
          key: const ValueKey('video_options_group'),
          children: [
            VideoAspectRatioBarMobile(
              selectedRatio: config.aspectRatio,
              onRatioSelected: (ratio) {
                clearStatusBanner();
                context.read<VideoStudioBloc>().add(
                  VideoStudioAspectRatioChanged(ratio),
                );
              },
            ),
            VideoBackgroundSelectorMobile(
              config: config,
              onCustomImageChanged: (path) {
                clearStatusBanner();
                context.read<VideoStudioBloc>().add(
                  VideoStudioCustomImageSelected(path),
                );
              },
              onCustomVideoChanged: (path) {
                clearStatusBanner();
                context.read<VideoStudioBloc>().add(
                  VideoStudioCustomVideoSelected(path),
                );
              },
              onDimmingChanged: (val) {
                clearStatusBanner();
                context.read<VideoStudioBloc>().add(
                  VideoStudioDimmingChanged(val),
                );
              },
            ),
            SizedBox(height: 12.h),
            Builder(
              builder: (context) {
                final bool hasCustomMedia = config.hasCustomMedia;
                final bool showThemeSelector =
                    !hasCustomMedia || config.showCardFrame;

                return AnimatedSize(
                  duration: const Duration(milliseconds: 250),
                  curve: Curves.easeInOut,
                  child: showThemeSelector
                      ? Padding(
                          padding: EdgeInsets.only(bottom: 12.h),
                          child: VideoThemeSelectorMobile(
                            selectedPreset: config.themePreset,
                            onThemeSelected: (theme) {
                              clearStatusBanner();
                              context.read<VideoStudioBloc>().add(
                                VideoStudioThemeChanged(theme),
                              );
                            },
                          ),
                        )
                      : const SizedBox.shrink(),
                );
              },
            ),
            VideoRangePickerMobile(
              surahNumber: surahNumber,
              startAyah: startAyah,
              endAyah: endAyah,
              onSurahChanged: changeSurah,
              onStartAyahChanged: (start) {
                if (start == startAyah) return;
                markVerseSelectionChanged();
                clearStatusBanner();
                final maxEnd = (start + 9).clamp(1, totalAyahsInSurah);
                int newEnd = endAyah;
                if (newEnd < start) {
                  newEnd = start;
                } else if (newEnd > maxEnd) {
                  newEnd = maxEnd;
                }
                setState(() {
                  startAyah = start;
                  endAyah = newEnd;
                });
                context.read<VideoStudioBloc>().add(
                  VideoStudioVerseRangeChanged(
                    surahNumber: surahNumber,
                    startAyah: start,
                    endAyah: newEnd,
                  ),
                );
                if (selectedFormat != ShareFormat.video) {
                  loadAllVerseData();
                }
              },
              onEndAyahChanged: (end) {
                if (end == endAyah) return;
                clearStatusBanner();
                int newStart = startAyah;
                if (newStart > end) {
                  newStart = end;
                }
                setState(() {
                  startAyah = newStart;
                  endAyah = end;
                });
                context.read<VideoStudioBloc>().add(
                  VideoStudioVerseRangeChanged(
                    surahNumber: surahNumber,
                    startAyah: newStart,
                    endAyah: end,
                  ),
                );
                if (selectedFormat != ShareFormat.video) {
                  loadAllVerseData();
                }
              },
            ),
            SizedBox(height: 12.h),
            VideoReciterSelectorMobile(
              selectedReciter: config.reciterName,
              selectedCategory: config.reciterCategory,
              displayMode: config.textDisplayMode,
              surahNumber: config.surahNumber,
              onReciterSelected: (name, category, path) {
                clearStatusBanner();
                context.read<VideoStudioBloc>().add(
                  VideoStudioReciterChanged(
                    reciterName: name,
                    reciterCategory: category,
                    reciterPath: path,
                  ),
                );
              },
            ),
            SizedBox(height: 12.h),
            VideoOptionsSelectorMobile(
              config: config,
              onDisplayModeChanged: (mode) {
                clearStatusBanner();
                context.read<VideoStudioBloc>().add(
                  VideoStudioTextDisplayModeChanged(mode),
                );
              },
              onQualityChanged: (quality) {
                clearStatusBanner();
                context.read<VideoStudioBloc>().add(
                  VideoStudioQualityChanged(quality),
                );
              },
              onToggleOption:
                  ({
                    showSurahBadge,
                    showReciterName,
                    showCardFrame,
                    showTafsir,
                    showEnglishTranslation,
                    showAudioWaveform,
                  }) {
                    clearStatusBanner();
                    context.read<VideoStudioBloc>().add(
                      VideoStudioOptionToggled(
                        showSurahBadge: showSurahBadge,
                        showReciterName: showReciterName,
                        showCardFrame: showCardFrame,
                        showTafsir: showTafsir,
                        showEnglishTranslation: showEnglishTranslation,
                        showAudioWaveform: showAudioWaveform,
                      ),
                    );
                  },
            ),
          ],
        );

      case ShareFormat.image:
        return Column(
          key: const ValueKey('image_options_group'),
          children: [
            VerseCardThemeSelector(
              selectedThemeIndex: selectedThemeIndex,
              onThemeSelected: (index) =>
                  setState(() => selectedThemeIndex = index),
            ),
            SizedBox(height: 8.h),
            VerseCardRangePicker(
              surahNumber: surahNumber,
              startAyah: startAyah,
              endAyah: endAyah,
              totalAyahsInSurah: totalAyahsInSurah,
              onSurahChanged: changeSurah,
              onStartAyahChanged: (newStart) {
                if (newStart == startAyah) return;
                markVerseSelectionChanged();
                final maxEnd = (newStart + 24).clamp(1, totalAyahsInSurah);
                int newEnd = endAyah;
                if (newEnd < newStart) {
                  newEnd = newStart;
                } else if (newEnd > maxEnd) {
                  newEnd = maxEnd;
                }
                setState(() {
                  startAyah = newStart;
                  endAyah = newEnd;
                  tafsirText = '';
                  translationText = '';
                });
                loadAllVerseData();
              },
              onEndAyahChanged: (newEnd) {
                if (newEnd == endAyah) return;
                int newStart = startAyah;
                if (newStart > newEnd) {
                  newStart = newEnd;
                }
                setState(() {
                  startAyah = newStart;
                  endAyah = newEnd;
                  tafsirText = '';
                  translationText = '';
                });
                loadAllVerseData();
              },
            ),
            SizedBox(height: 6.h),
            VerseCardOptionsBar(
              includeTafsir: includeTafsir,
              onToggleTafsir: (val) {
                setState(() {
                  includeTafsir = val;
                  statusMessage = null;
                });
                if (val && tafsirText.isEmpty) {
                  loadAllVerseData();
                }
              },
              includeTranslation: includeTranslation,
              onToggleTranslation: (val) {
                setState(() {
                  includeTranslation = val;
                  statusMessage = null;
                });
                if (val && translationText.isEmpty) {
                  loadAllVerseData();
                }
              },
            ),
          ],
        );

      case ShareFormat.text:
        return Column(
          key: const ValueKey('text_options_group'),
          children: [
            VerseCardRangePicker(
              surahNumber: surahNumber,
              startAyah: startAyah,
              endAyah: endAyah,
              totalAyahsInSurah: totalAyahsInSurah,
              onSurahChanged: changeSurah,
              onStartAyahChanged: (newStart) {
                if (newStart == startAyah) return;
                markVerseSelectionChanged();
                final maxEnd = (newStart + 24).clamp(1, totalAyahsInSurah);
                int newEnd = endAyah;
                if (newEnd < newStart) {
                  newEnd = newStart;
                } else if (newEnd > maxEnd) {
                  newEnd = maxEnd;
                }
                setState(() {
                  startAyah = newStart;
                  endAyah = newEnd;
                  tafsirText = '';
                  translationText = '';
                });
                loadAllVerseData();
              },
              onEndAyahChanged: (newEnd) {
                if (newEnd == endAyah) return;
                int newStart = startAyah;
                if (newStart > newEnd) {
                  newStart = newEnd;
                }
                setState(() {
                  startAyah = newStart;
                  endAyah = newEnd;
                  tafsirText = '';
                  translationText = '';
                });
                loadAllVerseData();
              },
            ),
            SizedBox(height: 6.h),
            VerseCardOptionsBar(
              includeTafsir: includeTafsir,
              onToggleTafsir: (val) {
                setState(() {
                  includeTafsir = val;
                  statusMessage = null;
                });
                if (val && tafsirText.isEmpty) {
                  loadAllVerseData();
                }
              },
              includeTranslation: includeTranslation,
              onToggleTranslation: (val) {
                setState(() {
                  includeTranslation = val;
                  statusMessage = null;
                });
                if (val && translationText.isEmpty) {
                  loadAllVerseData();
                }
              },
            ),
          ],
        );

      case ShareFormat.fullPage:
        return Column(
          key: const ValueKey('full_page_options_group'),
          children: [
            VerseCardThemeSelector(
              selectedThemeIndex: selectedThemeIndex,
              onThemeSelected: (index) =>
                  setState(() => selectedThemeIndex = index),
            ),
          ],
        );
    }
  }
}
