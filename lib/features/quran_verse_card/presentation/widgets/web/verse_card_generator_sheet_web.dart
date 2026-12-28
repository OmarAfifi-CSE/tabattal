import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../core/bloc/volume/app_volume_cubit.dart';
import '../../../../../core/constants/quran_metadata.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/utils/responsive_layout.dart';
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
import '../../../../quran_video_studio/presentation/widgets/shared/video_background_player_view.dart';
import '../../../../quran_video_studio/presentation/widgets/shared/video_frame_painter.dart';
import '../../../../quran_video_studio/presentation/widgets/shared/video_fullscreen_preview_modal.dart';
import '../../../../quran_video_studio/presentation/widgets/shared/video_timeline_scrubber.dart';
import '../../../../quran_video_studio/presentation/widgets/web/video_aspect_ratio_bar_web.dart';
import '../../../../quran_video_studio/presentation/widgets/web/video_background_selector_web.dart';
import '../../../../quran_video_studio/presentation/widgets/web/video_options_selector_web.dart';
import '../../../../quran_video_studio/presentation/widgets/web/video_range_picker_web.dart';
import '../../../../quran_video_studio/presentation/widgets/web/video_reciter_selector_web.dart';
import '../../../../quran_video_studio/presentation/widgets/web/video_theme_selector_web.dart';
import '../mobile/verse_card_generator_sheet_mobile.dart';
import '../shared/helpers/verse_card_text_utils.dart';
import '../shared/mixins/verse_card_generator_logic_mixin.dart';
import '../shared/widgets/surah_picker_modal.dart';
import '../shared/widgets/verse_card_content_preview.dart';
import '../shared/widgets/verse_card_full_page_preview.dart';
import '../shared/widgets/verse_card_text_preview.dart';

// Re-export models for external consumers
export '../shared/models/verse_card_theme.dart';

/// Shows the dedicated Verse Card & Video Studio modal dialog for web.
void showVerseCardGeneratorModalWeb(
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

  final screenW = MediaQuery.sizeOf(context).width;
  if (screenW < ResponsiveLayout.webAndDesktopMobileBreakpoint) {
    showVerseCardGeneratorModalMobile(
      context,
      verse: verse,
      tafsirText: tafsirText,
      translationText: translationText,
      pageRepaintKey: pageRepaintKey,
      pageNumber: pageNumber,
      initialFormat: initialFormat,
      initialVerses: initialVerses,
    );
    return;
  }
  final screenH = MediaQuery.sizeOf(context).height;
  final isLandscape = screenW > screenH;
  final maxDialogW = isLandscape
      ? (screenW * 0.96).clamp(880.0, 1180.0)
      : (screenW * 0.88).clamp(600.0, 720.0);
  final maxDialogH = isLandscape
      ? (screenH * 0.95).clamp(600.0, 820.0)
      : (screenH * 0.92).clamp(720.0, 940.0);

  showDialog(
    context: context,
    builder: (ctx) => Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: EdgeInsets.symmetric(
        horizontal: (isLandscape ? 12.0 : 20.0).w,
        vertical: (isLandscape ? 10.0 : 18.0).h,
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: maxDialogW,
          maxHeight: maxDialogH,
        ),
        child: VerseCardGeneratorSheetWeb(
          verse: verse,
          tafsirText: tafsirText,
          translationText: translationText,
          pageRepaintKey: pageRepaintKey,
          pageNumber: pageNumber,
          initialFormat: initialFormat,
          initialVerses: initialVerses,
        ),
      ),
    ),
  );
}

class VerseCardGeneratorSheetWeb extends StatelessWidget {
  final VerseModel verse;
  final String? tafsirText;
  final String? translationText;
  final GlobalKey? pageRepaintKey;
  final int? pageNumber;
  final ShareFormat initialFormat;
  final List<VerseModel>? initialVerses;

  const VerseCardGeneratorSheetWeb({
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
      child: _VerseCardGeneratorSheetWebContent(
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

class _VerseCardGeneratorSheetWebContent extends StatefulWidget {
  final VerseModel verse;
  final String? tafsirText;
  final String? translationText;
  final GlobalKey? pageRepaintKey;
  final int? pageNumber;
  final ShareFormat initialFormat;

  const _VerseCardGeneratorSheetWebContent({
    required this.verse,
    this.tafsirText,
    this.translationText,
    this.pageRepaintKey,
    this.pageNumber,
    required this.initialFormat,
  });

  @override
  State<_VerseCardGeneratorSheetWebContent> createState() =>
      _VerseCardGeneratorSheetWebContentState();
}

class _VerseCardGeneratorSheetWebContentState
    extends State<_VerseCardGeneratorSheetWebContent>
    with VerseCardGeneratorLogicMixin<_VerseCardGeneratorSheetWebContent> {
  String? _lastCompletedOutputPath;

  @override
  bool get showLoadingWhilePreloadingWebFonts => false;

  @override
  bool get useDownloadStatusMessages => true;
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
    final size = MediaQuery.sizeOf(context);
    final screenW = size.width;
    final screenH = size.height;
    final maxSheetHeight = screenH * 0.92;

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
              videoState.exportProgress.outputPath != null &&
              videoState.exportProgress.outputPath!.isNotEmpty) {
            final outputPath = videoState.exportProgress.outputPath!;
            if (isExportDialogOpen) {
              dismissExportDialog();
            }

            if (_lastCompletedOutputPath != outputPath) {
              _lastCompletedOutputPath = outputPath;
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
                  setState(() {
                    statusMessage = saved
                        ? l10n.videoStudioDownloadedSuccess
                        : l10n.videoStudioDownloadedError;
                    isSuccessStatus = saved;
                  });
                }
              }
            }
          }
        },
        builder: (context, videoState) {
          final isLandscape = screenW > screenH;

          return Directionality(
            textDirection: isAr ? TextDirection.rtl : TextDirection.ltr,
            child: ConstrainedBox(
              constraints: BoxConstraints(maxHeight: maxSheetHeight),
              child: Container(
                decoration: BoxDecoration(
                  color: AppColors.cardCream,
                  borderRadius: BorderRadius.circular(
                    isLandscape ? 16.0 : 20.r,
                  ),
                ),
                padding: EdgeInsets.fromLTRB(
                  isLandscape ? 18.0 : 22.w,
                  isLandscape ? 12.0 : 14.h,
                  isLandscape ? 18.0 : 22.w,
                  isLandscape ? 16.0 : 22.h,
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
                                  fontSize: isLandscape ? 18.0 : 22.sp,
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
                          icon: Icon(
                            Icons.close_rounded,
                            size: isLandscape ? 22.0 : 26.sp,
                          ),
                          splashRadius: 20,
                        ),
                      ],
                    ),
                    const Divider(height: 1),
                    SizedBox(height: isLandscape ? 8.0 : 12.h),

                    if (isLandscape)
                      Expanded(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // Left Column: Preview area + Video Player Controls
                            Expanded(
                              flex: 6,
                              child: Center(
                                child: SingleChildScrollView(
                                  physics: const BouncingScrollPhysics(),
                                  child: _buildPreviewArea(
                                    videoState,
                                    isLandscape: true,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 14.0),
                            Container(
                              width: 1,
                              color: AppColors.divider,
                              margin: const EdgeInsets.symmetric(vertical: 4),
                            ),
                            const SizedBox(width: 14.0),
                            // Right Column: Format Selector + Dynamic Options + Action Buttons
                            Expanded(
                              flex: 5,
                              child: Column(
                                children: [
                                  Expanded(
                                    child: SingleChildScrollView(
                                      controller: scrollController,
                                      physics: const BouncingScrollPhysics(),
                                      child: Column(
                                        children: [
                                          _VerseCardFormatSelectorWeb(
                                            selectedFormat: selectedFormat,
                                            onFormatChanged: (newFormat) =>
                                                handleFormatChanged(
                                                  newFormat,
                                                  videoState,
                                                ),
                                          ),
                                          AnimatedSize(
                                            duration: const Duration(
                                              milliseconds: 280,
                                            ),
                                            curve: Curves.easeInOutCubic,
                                            alignment: Alignment.topCenter,
                                            child: AnimatedSwitcher(
                                              duration: const Duration(
                                                milliseconds: 240,
                                              ),
                                              reverseDuration: const Duration(
                                                milliseconds: 160,
                                              ),
                                              switchInCurve:
                                                  Curves.easeOutCubic,
                                              switchOutCurve:
                                                  Curves.easeInCubic,
                                              child: _buildOptionsArea(
                                                videoState,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                  SizedBox(height: isLandscape ? 16.0 : 20.0),
                                  _VerseCardActionButtonsWeb(
                                    selectedFormat: selectedFormat,
                                    isSharing: isSharing,
                                    isSaving: isSaving,
                                    isExportingVideo:
                                        videoState.exportProgress.isRendering ||
                                        videoState.isPreparingAudio,
                                    isImageActionDisabled:
                                        isFullPageActionDisabled,
                                    onShare: shareCard,
                                    onSave: saveCardImage,
                                    onCopyText: () =>
                                        copyTextToClipboard(context),
                                    onShareVideo: () {
                                      _lastCompletedOutputPath = null;
                                      final bloc = context
                                          .read<VideoStudioBloc>();
                                      showExportDialog(context, bloc);
                                      bloc.add(
                                        const VideoStudioExportStarted(
                                          action: VideoExportAction.share,
                                        ),
                                      );
                                    },
                                    onSaveVideo: () {
                                      _lastCompletedOutputPath = null;
                                      final bloc = context
                                          .read<VideoStudioBloc>();
                                      showExportDialog(context, bloc);
                                      bloc.add(
                                        const VideoStudioExportStarted(
                                          action:
                                              VideoExportAction.saveToGallery,
                                        ),
                                      );
                                    },
                                    statusMessage:
                                        statusMessage ??
                                        (selectedFormat == ShareFormat.video &&
                                                videoState.errorMessage !=
                                                    null &&
                                                videoState
                                                    .errorMessage!
                                                    .isNotEmpty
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
                          ],
                        ),
                      )
                    else ...[
                      Flexible(
                        child: SingleChildScrollView(
                          controller: scrollController,
                          physics: const BouncingScrollPhysics(),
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
                                  child: _buildPreviewArea(
                                    videoState,
                                    isLandscape: false,
                                  ),
                                ),
                              ),
                              SizedBox(height: 16.h),

                              // ---------------- FORMAT SELECTOR TABLET ----------------
                              _VerseCardFormatSelectorWeb(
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
                      const SizedBox(height: 20.0),

                      // ---------------- ACTION BUTTONS TABLET ----------------
                      _VerseCardActionButtonsWeb(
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
                          _lastCompletedOutputPath = null;
                          final bloc = context.read<VideoStudioBloc>();
                          showExportDialog(context, bloc);
                          bloc.add(
                            const VideoStudioExportStarted(
                              action: VideoExportAction.share,
                            ),
                          );
                        },
                        onSaveVideo: () {
                          _lastCompletedOutputPath = null;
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
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildPreviewArea(
    VideoStudioState videoState, {
    bool isLandscape = false,
  }) {
    switch (selectedFormat) {
      case ShareFormat.video:
        return KeyedSubtree(
          key: const ValueKey('video_studio_preview_web'),
          child: _VideoPreviewViewportWeb(
            state: videoState,
            isLandscape: isLandscape,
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
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: isLandscape ? 12.0 : 16.0,
              vertical: isLandscape ? 8.0 : 12.0,
            ),
            child: Container(
              key: const ValueKey('image_card_preview_web'),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16.r),
              ),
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
          ),
        );

      case ShareFormat.text:
        return KeyedSubtree(
          key: const ValueKey('text_preview_web'),
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: isLandscape ? 12.0 : 16.0,
              vertical: isLandscape ? 8.0 : 12.0,
            ),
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
            key: const ValueKey('full_page_preview_web'),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16.0),
            ),
            padding: EdgeInsets.symmetric(
              horizontal: isLandscape ? 12.0 : 16.0,
              vertical: isLandscape ? 8.0 : 12.0,
            ),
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
    final isLandscape =
        MediaQuery.sizeOf(context).width > MediaQuery.sizeOf(context).height;

    switch (selectedFormat) {
      case ShareFormat.video:
        return Column(
          key: const ValueKey('video_options_group_web'),
          children: [
            VideoAspectRatioBarWeb(
              selectedRatio: config.aspectRatio,
              onRatioSelected: (ratio) {
                clearStatusBanner();
                context.read<VideoStudioBloc>().add(
                  VideoStudioAspectRatioChanged(ratio),
                );
              },
            ),
            VideoBackgroundSelectorWeb(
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
            SizedBox(height: isLandscape ? 12.0 : 14.0),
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
                          padding: EdgeInsets.only(
                            bottom: isLandscape ? 12.0 : 14.0,
                          ),
                          child: VideoThemeSelectorWeb(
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
            VideoRangePickerWeb(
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
            SizedBox(height: isLandscape ? 12.0 : 14.0),
            VideoReciterSelectorWeb(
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
            SizedBox(height: isLandscape ? 12.0 : 14.0),
            VideoOptionsSelectorWeb(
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
          key: const ValueKey('image_options_group_web'),
          children: [
            _VerseCardThemeSelectorWeb(
              selectedThemeIndex: selectedThemeIndex,
              onThemeSelected: (index) {
                setState(() => selectedThemeIndex = index);
              },
            ),
            SizedBox(height: isLandscape ? 14.0 : 16.0),
            _VerseCardRangePickerWeb(
              surahNumber: surahNumber,
              startAyah: startAyah,
              endAyah: endAyah,
              totalAyahsInSurah: totalAyahsInSurah,
              onSurahChanged: changeSurah,
              onStartAyahChanged: (start) {
                if (start == startAyah) return;
                markVerseSelectionChanged();
                final maxEnd = (start + 24).clamp(1, totalAyahsInSurah);
                int newEnd = endAyah;
                if (newEnd < start) {
                  newEnd = start;
                } else if (newEnd > maxEnd) {
                  newEnd = maxEnd;
                }
                setState(() {
                  startAyah = start;
                  endAyah = newEnd;
                  tafsirText = '';
                  translationText = '';
                });
                loadAllVerseData();
              },
              onEndAyahChanged: (end) {
                if (end == endAyah) return;
                int newStart = startAyah;
                if (newStart > end) {
                  newStart = end;
                }
                setState(() {
                  startAyah = newStart;
                  endAyah = end;
                  tafsirText = '';
                  translationText = '';
                });
                loadAllVerseData();
              },
            ),
            SizedBox(height: isLandscape ? 14.0 : 16.0),
            _VerseCardOptionsBarWeb(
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
          key: const ValueKey('text_options_group_web'),
          children: [
            _VerseCardRangePickerWeb(
              surahNumber: surahNumber,
              startAyah: startAyah,
              endAyah: endAyah,
              totalAyahsInSurah: totalAyahsInSurah,
              onSurahChanged: changeSurah,
              onStartAyahChanged: (start) {
                if (start == startAyah) return;
                markVerseSelectionChanged();
                final maxEnd = (start + 24).clamp(1, totalAyahsInSurah);
                int newEnd = endAyah;
                if (newEnd < start) {
                  newEnd = start;
                } else if (newEnd > maxEnd) {
                  newEnd = maxEnd;
                }
                setState(() {
                  startAyah = start;
                  endAyah = newEnd;
                  tafsirText = '';
                  translationText = '';
                });
                loadAllVerseData();
              },
              onEndAyahChanged: (end) {
                if (end == endAyah) return;
                int newStart = startAyah;
                if (newStart > end) {
                  newStart = end;
                }
                setState(() {
                  startAyah = newStart;
                  endAyah = end;
                  tafsirText = '';
                  translationText = '';
                });
                loadAllVerseData();
              },
            ),
            SizedBox(height: isLandscape ? 14.0 : 16.0),
            _VerseCardOptionsBarWeb(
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
        return Padding(
          padding: EdgeInsets.symmetric(vertical: isLandscape ? 8.0 : 12.0),
          child: _VerseCardThemeSelectorWeb(
            selectedThemeIndex: selectedThemeIndex,
            onThemeSelected: (index) {
              setState(() => selectedThemeIndex = index);
            },
          ),
        );
    }
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// 📱 TABLET-SPECIFIC SUBWIDGETS WITH PROPER PADDING & TYPOGRAPHY
// ─────────────────────────────────────────────────────────────────────────────

class _VerseCardFormatSelectorWeb extends StatelessWidget {
  final ShareFormat selectedFormat;
  final ValueChanged<ShareFormat> onFormatChanged;

  const _VerseCardFormatSelectorWeb({
    required this.selectedFormat,
    required this.onFormatChanged,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final isLandscape =
        MediaQuery.sizeOf(context).width > MediaQuery.sizeOf(context).height;

    return Padding(
      padding: EdgeInsets.only(bottom: isLandscape ? 14.0 : 16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.verseCardFormatLabel,
            style: TextStyle(
              fontSize: isLandscape ? 15.0.sp : 17.5.sp,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
          SizedBox(height: isLandscape ? 8.0 : 10.0),
          Container(
            width: MediaQuery.sizeOf(context).width,
            decoration: BoxDecoration(
              color: AppColors.surfaceCream,
              borderRadius: BorderRadius.circular(isLandscape ? 12.0 : 16.0),
              border: Border.all(
                color: AppColors.accentGold.withValues(alpha: 0.4),
                width: 1,
              ),
            ),
            padding: EdgeInsets.all(isLandscape ? 5.0 : 6.0),
            child: Row(
              children: [
                Expanded(
                  child: _FormatTileWeb(
                    label: l10n.verseCardFormatVideo,
                    icon: Icons.videocam_rounded,
                    isSelected: selectedFormat == ShareFormat.video,
                    onTap: () => onFormatChanged(ShareFormat.video),
                  ),
                ),
                SizedBox(width: isLandscape ? 6.0 : 6.0),
                Expanded(
                  child: _FormatTileWeb(
                    label: l10n.verseCardFormatImage,
                    icon: Icons.image_rounded,
                    isSelected: selectedFormat == ShareFormat.image,
                    onTap: () => onFormatChanged(ShareFormat.image),
                  ),
                ),
                SizedBox(width: isLandscape ? 6.0 : 6.0),
                Expanded(
                  child: _FormatTileWeb(
                    label: l10n.verseCardFormatText,
                    icon: Icons.text_snippet_rounded,
                    isSelected: selectedFormat == ShareFormat.text,
                    onTap: () => onFormatChanged(ShareFormat.text),
                  ),
                ),
                SizedBox(width: isLandscape ? 6.0 : 6.0),
                Expanded(
                  child: _FormatTileWeb(
                    label: l10n.verseCardFormatFullPage,
                    icon: Icons.menu_book_rounded,
                    isSelected: selectedFormat == ShareFormat.fullPage,
                    onTap: () => onFormatChanged(ShareFormat.fullPage),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _FormatTileWeb extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool isSelected;
  final VoidCallback onTap;

  const _FormatTileWeb({
    required this.label,
    required this.icon,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isLandscape =
        MediaQuery.sizeOf(context).width > MediaQuery.sizeOf(context).height;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: EdgeInsets.symmetric(
          horizontal: isLandscape ? 8.0 : 10.0,
          vertical: isLandscape ? 10.0 : 12.0,
        ),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.accentGold : Colors.transparent,
          borderRadius: BorderRadius.circular(isLandscape ? 10.0 : 12.0),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: AppColors.accentGold.withValues(alpha: 0.3),
                    blurRadius: 4,
                  ),
                ]
              : null,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: isLandscape ? 20.0 : 22.0,
              color: isSelected ? Colors.white : AppColors.textSecondary,
            ),
            SizedBox(width: isLandscape ? 6.0 : 8.0),
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label,
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: isLandscape ? 14.5 : 16.0,
                    fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                    color: isSelected ? Colors.white : AppColors.textPrimary,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _VerseCardThemeSelectorWeb extends StatelessWidget {
  final int selectedThemeIndex;
  final ValueChanged<int> onThemeSelected;

  const _VerseCardThemeSelectorWeb({
    required this.selectedThemeIndex,
    required this.onThemeSelected,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final isLandscape =
        MediaQuery.sizeOf(context).width > MediaQuery.sizeOf(context).height;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          l10n.videoStudioThemeAndColors,
          style: TextStyle(
            fontSize: isLandscape ? 15.0.sp : 16.0.sp,
            fontWeight: FontWeight.w600,
            color: AppColors.textPrimary,
          ),
        ),
        SizedBox(height: isLandscape ? 6.0 : 8.0),
        SizedBox(
          height: isLandscape ? 44.0 : 46.0,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            itemCount: VerseCardTheme.themes.length,
            separatorBuilder: (_, _) =>
                SizedBox(width: isLandscape ? 8.0 : 10.0),
            itemBuilder: (context, index) {
              final t = VerseCardTheme.themes[index];
              final isSelected = index == selectedThemeIndex;

              return MouseRegion(
                cursor: SystemMouseCursors.click,
                child: GestureDetector(
                  onTap: () => onThemeSelected(index),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    padding: EdgeInsets.symmetric(
                      horizontal: isLandscape ? 14.0 : 16.0,
                      vertical: isLandscape ? 6.0 : 8.0,
                    ),
                    decoration: BoxDecoration(
                      color: t.backgroundColor,
                      borderRadius: BorderRadius.circular(12.0),
                      border: Border.all(
                        color: isSelected
                            ? AppColors.accentGold
                            : t.borderColor,
                        width: isSelected ? 2.0 : 1.0,
                      ),
                      boxShadow: isSelected
                          ? [
                              BoxShadow(
                                color: AppColors.accentGold.withValues(
                                  alpha: 0.3,
                                ),
                                blurRadius: 6,
                              ),
                            ]
                          : null,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 14.0,
                          height: 14.0,
                          decoration: BoxDecoration(
                            color: t.accentColor,
                            shape: BoxShape.circle,
                          ),
                        ),
                        SizedBox(width: isLandscape ? 8.0 : 10.0),
                        Text(
                          t.getLocalizedName(context),
                          style: TextStyle(
                            fontSize: isLandscape ? 14.0.sp : 15.0.sp,
                            fontWeight: isSelected
                                ? FontWeight.w600
                                : FontWeight.w500,
                            color: t.primaryTextColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _VerseCardRangePickerWeb extends StatelessWidget {
  final int? surahNumber;
  final int startAyah;
  final int endAyah;
  final int totalAyahsInSurah;
  final ValueChanged<int>? onSurahChanged;
  final ValueChanged<int> onStartAyahChanged;
  final ValueChanged<int> onEndAyahChanged;

  const _VerseCardRangePickerWeb({
    this.surahNumber,
    required this.startAyah,
    required this.endAyah,
    required this.totalAyahsInSurah,
    this.onSurahChanged,
    required this.onStartAyahChanged,
    required this.onEndAyahChanged,
  });

  int _getMaxEndAyah(int start) {
    return (start + 24).clamp(1, totalAyahsInSurah);
  }

  void _showAyahPickerDialog({
    required BuildContext context,
    required String title,
    required int currentValue,
    required List<int> options,
    required ValueChanged<int> onSelected,
  }) {
    final isAr = Localizations.localeOf(context).languageCode == 'ar';
    showDialog(
      context: context,
      builder: (ctx) {
        return Dialog(
          backgroundColor: AppColors.cardCream,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20.0),
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: 420.0,
              maxHeight: 480.0,
            ),
            child: Directionality(
              textDirection: isAr ? TextDirection.rtl : TextDirection.ltr,
              child: Padding(
                padding: const EdgeInsets.all(20.0),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          title,
                          style: TextStyle(
                            fontSize: 17.0.sp,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        IconButton(
                          onPressed: () => Navigator.pop(ctx),
                          icon: Icon(Icons.close_rounded, size: 24.sp),
                        ),
                      ],
                    ),
                    const Divider(height: 1),
                    const SizedBox(height: 10.0),
                    Expanded(
                      child: GridView.builder(
                        padding: const EdgeInsets.symmetric(vertical: 8.0),
                        physics: const BouncingScrollPhysics(),
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 5,
                              childAspectRatio: 1.3,
                              crossAxisSpacing: 10.0,
                              mainAxisSpacing: 10.0,
                            ),
                        itemCount: options.length,
                        itemBuilder: (context, index) {
                          final ayah = options[index];
                          final isSelected = ayah == currentValue;

                          return InkWell(
                            onTap: () {
                              onSelected(ayah);
                              Navigator.pop(ctx);
                            },
                            borderRadius: BorderRadius.circular(12.0),
                            child: Container(
                              decoration: BoxDecoration(
                                color: isSelected
                                    ? AppColors.accentGold
                                    : AppColors.accentGold.withValues(
                                        alpha: 0.08,
                                      ),
                                borderRadius: BorderRadius.circular(12.0),
                                border: Border.all(
                                  color: isSelected
                                      ? AppColors.accentGold
                                      : AppColors.accentGold.withValues(
                                          alpha: 0.25,
                                        ),
                                  width: 1,
                                ),
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                !isAr
                                    ? '$ayah'
                                    : VerseCardTextUtils.toArabicDigits(ayah),
                                style: TextStyle(
                                  fontSize: 15.0.sp,
                                  fontWeight: isSelected
                                      ? FontWeight.w600
                                      : FontWeight.w500,
                                  color: isSelected
                                      ? Colors.white
                                      : AppColors.textPrimary,
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final langCode = Localizations.localeOf(context).languageCode;
    final isAr = langCode == 'ar';
    final isLandscape =
        MediaQuery.sizeOf(context).width > MediaQuery.sizeOf(context).height;

    final startOptions = List.generate(totalAyahsInSurah, (i) => i + 1);
    final maxEnd = _getMaxEndAyah(startAyah);
    final endOptions = List.generate(
      maxEnd - startAyah + 1,
      (i) => startAyah + i,
    );

    final canChangeSurah = surahNumber != null && onSurahChanged != null;
    final surahDisplayName = surahNumber != null
        ? QuranMetadata.getSurahNameForLocale(langCode, surahNumber!)
        : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              l10n.videoStudioVerseRange,
              style: TextStyle(
                fontSize: isLandscape ? 15.0.sp : 16.0.sp,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
            if (surahDisplayName != null && !canChangeSurah) ...[
              SizedBox(width: isLandscape ? 8.0 : 10.0),
              Container(
                padding: EdgeInsets.symmetric(
                  horizontal: isLandscape ? 10.0 : 12.0,
                  vertical: isLandscape ? 3.0 : 4.0,
                ),
                decoration: BoxDecoration(
                  color: AppColors.accentGold.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(20.0),
                  border: Border.all(
                    color: AppColors.accentGold.withValues(alpha: 0.28),
                    width: 1,
                  ),
                ),
                child: Text(
                  l10n.verseCardSurah(surahDisplayName),
                  style: TextStyle(
                    fontSize: isLandscape ? 13.0.sp : 14.0.sp,
                    fontWeight: FontWeight.w600,
                    color: AppColors.accentGold,
                  ),
                ),
              ),
            ],
          ],
        ),
        SizedBox(height: isLandscape ? 6.0 : 8.0),
        if (canChangeSurah && surahDisplayName != null) ...[
          MouseRegion(
            cursor: SystemMouseCursors.click,
            child: InkWell(
              onTap: () => SurahPickerModal.show(
                context: context,
                currentSurahNumber: surahNumber!,
                onSurahSelected: onSurahChanged!,
                useDialog: true,
              ),
              borderRadius: BorderRadius.circular(12.0),
              child: Container(
                padding: EdgeInsets.symmetric(
                  horizontal: 12.0,
                  vertical: isLandscape ? 10.0 : 12.0,
                ),
                decoration: BoxDecoration(
                  color: AppColors.accentGold.withValues(alpha: 0.06),
                  borderRadius: BorderRadius.circular(12.0),
                  border: Border.all(
                    color: AppColors.accentGold.withValues(alpha: 0.2),
                    width: 1,
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.menu_book_rounded,
                      size: isLandscape ? 18.0 : 20.0,
                      color: AppColors.accentGold,
                    ),
                    const SizedBox(width: 8.0),
                    Expanded(
                      child: Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(
                              text: '${l10n.verseCardSurahLabel}: ',
                              style: TextStyle(
                                fontSize: isLandscape ? 14.0 : 15.0,
                                fontWeight: FontWeight.w500,
                                color: AppColors.textSecondary,
                              ),
                            ),
                            TextSpan(
                              text: surahDisplayName,
                              style: TextStyle(
                                fontSize: isLandscape ? 14.5 : 15.5,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textPrimary,
                              ),
                            ),
                          ],
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 6.0),
                    Icon(
                      Icons.keyboard_arrow_down_rounded,
                      size: isLandscape ? 20.0 : 22.0,
                      color: AppColors.accentGold,
                    ),
                  ],
                ),
              ),
            ),
          ),
          SizedBox(height: isLandscape ? 8.0 : 10.0),
        ],
        Row(
          children: [
            Expanded(
              child: InkWell(
                onTap: () {
                  _showAyahPickerDialog(
                    context: context,
                    title: l10n.verseCardStartAyah,
                    currentValue: startAyah,
                    options: startOptions,
                    onSelected: onStartAyahChanged,
                  );
                },
                borderRadius: BorderRadius.circular(12.0),
                child: Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: 12.0,
                    vertical: isLandscape ? 10.0 : 12.0,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.accentGold.withValues(alpha: 0.06),
                    borderRadius: BorderRadius.circular(12.0),
                    border: Border.all(
                      color: AppColors.accentGold.withValues(alpha: 0.2),
                      width: 1,
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(
                        child: Text(
                          l10n.verseCardFromAyah(
                            !isAr
                                ? '$startAyah'
                                : VerseCardTextUtils.toArabicDigits(startAyah),
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: isLandscape ? 14.5 : 15.5,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                      Icon(
                        Icons.keyboard_arrow_down_rounded,
                        size: isLandscape ? 20.0 : 22.0,
                        color: AppColors.accentGold,
                      ),
                    ],
                  ),
                ),
              ),
            ),
            SizedBox(width: isLandscape ? 8.0 : 10.0),
            Expanded(
              child: InkWell(
                onTap: () {
                  _showAyahPickerDialog(
                    context: context,
                    title: l10n.verseCardEndAyah,
                    currentValue: endAyah,
                    options: endOptions,
                    onSelected: onEndAyahChanged,
                  );
                },
                borderRadius: BorderRadius.circular(12.0),
                child: Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: 12.0,
                    vertical: isLandscape ? 10.0 : 12.0,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.accentGold.withValues(alpha: 0.06),
                    borderRadius: BorderRadius.circular(12.0),
                    border: Border.all(
                      color: AppColors.accentGold.withValues(alpha: 0.2),
                      width: 1,
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(
                        child: Text(
                          l10n.verseCardToAyah(
                            !isAr
                                ? '$endAyah'
                                : VerseCardTextUtils.toArabicDigits(endAyah),
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: isLandscape ? 14.5 : 15.5,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                      Icon(
                        Icons.keyboard_arrow_down_rounded,
                        size: isLandscape ? 20.0 : 22.0,
                        color: AppColors.accentGold,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _VerseCardOptionsBarWeb extends StatelessWidget {
  final bool includeTafsir;
  final ValueChanged<bool> onToggleTafsir;
  final bool includeTranslation;
  final ValueChanged<bool> onToggleTranslation;

  const _VerseCardOptionsBarWeb({
    required this.includeTafsir,
    required this.onToggleTafsir,
    required this.includeTranslation,
    required this.onToggleTranslation,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final isLandscape =
        MediaQuery.sizeOf(context).width > MediaQuery.sizeOf(context).height;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          l10n.videoStudioDisplayOptions,
          style: TextStyle(
            fontSize: isLandscape ? 15.0.sp : 16.0.sp,
            fontWeight: FontWeight.w600,
            color: AppColors.textPrimary,
          ),
        ),
        SizedBox(height: isLandscape ? 6.0 : 8.0),
        Container(
          decoration: BoxDecoration(
            color: AppColors.accentGold.withValues(alpha: 0.05),
            borderRadius: BorderRadius.circular(isLandscape ? 12.0 : 14.0),
            border: Border.all(
              color: AppColors.accentGold.withValues(alpha: 0.15),
              width: 1,
            ),
          ),
          child: Column(
            children: [
              _buildSwitchRow(
                icon: Icons.menu_book_outlined,
                title: l10n.verseCardIncludeTafsir,
                value: includeTafsir,
                onChanged: onToggleTafsir,
                isLandscape: isLandscape,
              ),
              Divider(
                height: 1,
                indent: isLandscape ? 14.0 : 16.0,
                endIndent: isLandscape ? 14.0 : 16.0,
                color: AppColors.accentGold.withValues(alpha: 0.15),
              ),
              _buildSwitchRow(
                icon: Icons.g_translate_outlined,
                title: l10n.verseCardIncludeTranslation,
                value: includeTranslation,
                onChanged: onToggleTranslation,
                isLandscape: isLandscape,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSwitchRow({
    required IconData icon,
    required String title,
    required bool value,
    required ValueChanged<bool> onChanged,
    required bool isLandscape,
  }) {
    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: isLandscape ? 14.0 : 16.0,
        vertical: isLandscape ? 6.0 : 8.0,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Icon(
                icon,
                size: isLandscape ? 20.0 : 22.0,
                color: AppColors.accentGold,
              ),
              SizedBox(width: isLandscape ? 10.0 : 12.0),
              Text(
                title,
                style: TextStyle(
                  fontSize: isLandscape ? 14.5 : 15.5,
                  fontWeight: FontWeight.w500,
                  color: AppColors.textPrimary,
                ),
              ),
            ],
          ),
          Switch(
            value: value,
            onChanged: onChanged,
            activeThumbColor: AppColors.accentGold,
            activeTrackColor: AppColors.accentGold.withValues(alpha: 0.4),
          ),
        ],
      ),
    );
  }
}

class _VerseCardActionButtonsWeb extends StatelessWidget {
  final ShareFormat selectedFormat;
  final bool isSharing;
  final bool isSaving;
  final bool isExportingVideo;
  final bool isImageActionDisabled;
  final VoidCallback onShare;
  final VoidCallback onSave;
  final VoidCallback onCopyText;
  final VoidCallback? onShareVideo;
  final VoidCallback? onSaveVideo;
  final String? statusMessage;
  final bool isSuccessStatus;

  const _VerseCardActionButtonsWeb({
    required this.selectedFormat,
    required this.isSharing,
    required this.isSaving,
    this.isExportingVideo = false,
    this.isImageActionDisabled = false,
    required this.onShare,
    required this.onSave,
    required this.onCopyText,
    this.onShareVideo,
    this.onSaveVideo,
    this.statusMessage,
    this.isSuccessStatus = true,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final isLandscape =
        MediaQuery.sizeOf(context).width > MediaQuery.sizeOf(context).height;

    final buttonPadding = EdgeInsets.symmetric(
      vertical: isLandscape ? 16.0 : 18.0,
      horizontal: isLandscape ? 16.0 : 20.0,
    );
    final buttonShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(isLandscape ? 14.0 : 16.0),
    );
    final buttonMinSize = Size(0, isLandscape ? 52.0 : 54.0);
    final iconSize = isLandscape ? 22.0 : 24.0;
    final labelStyle = TextStyle(
      fontSize: isLandscape ? 16.5 : 18.0,
      fontWeight: FontWeight.w600,
    );
    final buttonSpacing = isLandscape ? 14.0 : 16.0;

    Widget buildButtons() {
      switch (selectedFormat) {
        case ShareFormat.video:
          return Row(
            key: const ValueKey('video_action_buttons_web'),
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: isExportingVideo ? null : onSaveVideo,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.accentGold,
                    foregroundColor: Colors.white,
                    disabledBackgroundColor: AppColors.accentGold.withValues(
                      alpha: 0.85,
                    ),
                    disabledForegroundColor: Colors.white.withValues(
                      alpha: 0.9,
                    ),
                    minimumSize: buttonMinSize,
                    padding: buttonPadding,
                    shape: buttonShape,
                    elevation: 2,
                  ),
                  icon: isExportingVideo
                      ? CupertinoActivityIndicator(
                          radius: isLandscape ? 9.0 : 11.0,
                          color: Colors.white,
                        )
                      : Icon(Icons.download_rounded, size: iconSize),
                  label: Text(l10n.videoStudioDownloadVideo, style: labelStyle),
                ),
              ),
            ],
          );
        case ShareFormat.image:
        case ShareFormat.fullPage:
          final bool disableImageActions =
              isSharing || isSaving || isImageActionDisabled;
          return Row(
            key: const ValueKey('image_action_buttons_web'),
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: disableImageActions ? null : onShare,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.accentGold,
                    foregroundColor: Colors.white,
                    disabledBackgroundColor: AppColors.accentGold.withValues(
                      alpha: 0.85,
                    ),
                    disabledForegroundColor: Colors.white.withValues(
                      alpha: 0.9,
                    ),
                    minimumSize: buttonMinSize,
                    padding: buttonPadding,
                    shape: buttonShape,
                    elevation: 2,
                  ),
                  icon: isSharing
                      ? CupertinoActivityIndicator(
                          radius: isLandscape ? 9.0 : 11.0,
                          color: Colors.white,
                        )
                      : Icon(Icons.share_rounded, size: iconSize),
                  label: Text(l10n.verseCardShareImage, style: labelStyle),
                ),
              ),
              SizedBox(width: buttonSpacing),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: disableImageActions ? null : onSave,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.accentGold,
                    disabledForegroundColor: AppColors.accentGold.withValues(
                      alpha: 0.85,
                    ),
                    side: BorderSide(
                      color: AppColors.accentGold.withValues(
                        alpha: disableImageActions ? 0.85 : 1.0,
                      ),
                      width: 1.5,
                    ),
                    minimumSize: buttonMinSize,
                    padding: buttonPadding,
                    shape: buttonShape,
                  ),
                  icon: isSaving
                      ? CupertinoActivityIndicator(
                          radius: isLandscape ? 9.0 : 11.0,
                          color: AppColors.accentGold,
                        )
                      : Icon(Icons.download_rounded, size: iconSize),
                  label: Text(l10n.verseCardSaveImage, style: labelStyle),
                ),
              ),
            ],
          );
        case ShareFormat.text:
          return SizedBox(
            key: const ValueKey('text_action_buttons_web'),
            width: MediaQuery.sizeOf(context).width,
            child: ElevatedButton.icon(
              onPressed: onCopyText,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.accentGold,
                foregroundColor: Colors.white,
                minimumSize: buttonMinSize,
                padding: buttonPadding,
                shape: buttonShape,
                elevation: 2,
              ),
              icon: Icon(Icons.copy_rounded, size: iconSize),
              label: Text(l10n.verseCardCopyText, style: labelStyle),
            ),
          );
      }
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 300),
          switchInCurve: Curves.easeOutCubic,
          switchOutCurve: Curves.easeInCubic,
          transitionBuilder: (child, animation) => SizeTransition(
            sizeFactor: animation,
            child: FadeTransition(opacity: animation, child: child),
          ),
          child: statusMessage == null
              ? const SizedBox.shrink()
              : Container(
                  key: ValueKey(statusMessage),
                  margin: const EdgeInsets.only(bottom: 14.0),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16.0,
                    vertical: 12.0,
                  ),
                  decoration: BoxDecoration(
                    color: isSuccessStatus
                        ? AppColors.accentGold.withValues(alpha: 0.15)
                        : Colors.red.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12.r),
                    border: Border.all(
                      color: isSuccessStatus
                          ? AppColors.accentGold.withValues(alpha: 0.5)
                          : Colors.red.withValues(alpha: 0.3),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        isSuccessStatus
                            ? Icons.check_circle_rounded
                            : Icons.info_outline_rounded,
                        size: 20.sp,
                        color: isSuccessStatus
                            ? AppColors.accentGold
                            : Colors.red,
                      ),
                      SizedBox(width: 10.w),
                      Expanded(
                        child: Text(
                          statusMessage!,
                          style: TextStyle(
                            fontSize: 15.sp,
                            fontWeight: FontWeight.w600,
                            color: isSuccessStatus
                                ? AppColors.textPrimary
                                : Colors.red.shade800,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
        ),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 250),
          switchInCurve: Curves.easeOutCubic,
          switchOutCurve: Curves.easeInCubic,
          transitionBuilder: (child, animation) =>
              FadeTransition(opacity: animation, child: child),
          child: buildButtons(),
        ),
      ],
    );
  }
}

class _VideoPreviewViewportWeb extends StatelessWidget {
  final VideoStudioState state;
  final bool isLandscape;
  final VoidCallback onTogglePlay;
  final ValueChanged<int>? onVerseIndexChanged;
  final VoidCallback? onOpenFullscreen;

  const _VideoPreviewViewportWeb({
    required this.state,
    this.isLandscape = false,
    required this.onTogglePlay,
    this.onVerseIndexChanged,
    this.onOpenFullscreen,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final config = state.config;
    final verse = state.currentVerse;
    final totalVerses = state.verses.length;
    final currentIndex = state.currentVerseIndex;

    final pageNumber = QuranMetadata.getPageNumberForAyah(
      config.surahNumber,
      verse?.verseNumber ?? config.startAyah,
    );

    final double previewHeight;
    switch (config.aspectRatio) {
      case VideoAspectRatio.portrait9x16:
        previewHeight = isLandscape ? 440.0 : 380.h;
        break;
      case VideoAspectRatio.square1x1:
        previewHeight = isLandscape ? 360.0 : 290.h;
        break;
      case VideoAspectRatio.landscape16x9:
        previewHeight = isLandscape ? 260.0 : 200.h;
        break;
    }

    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // 1. Real Video Preview Card
          Padding(
            padding: EdgeInsets.only(
              top: isLandscape ? 4.0 : 8.h,
              bottom: isLandscape ? 6.0 : 6.h,
              left: isLandscape ? 8.0 : 16.w,
              right: isLandscape ? 8.0 : 16.w,
            ),
            child: RepaintBoundary(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 300),
                curve: Curves.easeInOutCubic,
                height: previewHeight,
                alignment: Alignment.center,
                child: AspectRatio(
                  aspectRatio: config.aspectRatio.ratio,
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(
                        isLandscape ? 12.0 : 16.r,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.16),
                          blurRadius: 20,
                          spreadRadius: -1,
                          offset: const Offset(0, 8),
                        ),
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.08),
                          blurRadius: 8,
                          spreadRadius: 0,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(
                        isLandscape ? 12.0 : 16.r,
                      ),
                      child: Directionality(
                        textDirection: TextDirection.ltr,
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            // 0. Base Theme Layer (Always keeps the active luxury card theme visible underneath)
                            Positioned.fill(
                              child: RepaintBoundary(
                                child: CustomPaint(
                                  key: ValueKey(
                                    'preview_base_bg_${config.surahNumber}_${verse?.verseNumber}_${config.themePreset.id}_${config.aspectRatio.name}',
                                  ),
                                  painter: VideoStaticFramePainter(
                                    config: config.copyWith(
                                      backgroundType:
                                          VideoBackgroundType.gradient,
                                    ),
                                    verse: verse,
                                    includeBackground: true,
                                  ),
                                ),
                              ),
                            ),
                            if (config.backgroundType ==
                                    VideoBackgroundType.customVideo &&
                                config.customVideoPath != null &&
                                config.customVideoPath!.isNotEmpty)
                              Positioned.fill(
                                child: RepaintBoundary(
                                  child: IgnorePointer(
                                    child: VideoBackgroundPlayerView(
                                      key: ValueKey(
                                        'web_custom_video_bg_${config.customVideoPath}',
                                      ),
                                      videoPath: config.customVideoPath!,
                                      isPlaying: state.isPlaying,
                                      dimming: config.backgroundDimming,
                                      resetSignal: state.playbackResetTrigger,
                                      currentPosition: state
                                          .calculateCumulativePosition(
                                            state.currentVerseIndex,
                                            context
                                                .read<VideoStudioBloc>()
                                                .currentVersePosition,
                                          ),
                                      seekSignal: state.seekTrigger,
                                      seekPosition: state.lastSeekPosition,
                                    ),
                                  ),
                                ),
                              ),
                            Positioned.fill(
                              child: RepaintBoundary(
                                child: CustomPaint(
                                  painter: VideoStaticFramePainter(
                                    config: config,
                                    verse: verse,
                                    includeBackground:
                                        config.backgroundType !=
                                        VideoBackgroundType.customVideo,
                                  ),
                                ),
                              ),
                            ),
                            Positioned.fill(
                              child: RepaintBoundary(
                                child: StreamBuilder<Duration>(
                                  stream: context
                                      .read<VideoStudioBloc>()
                                      .playbackPositionStream,
                                  initialData: context
                                      .read<VideoStudioBloc>()
                                      .currentVersePosition,
                                  builder: (context, snapshot) {
                                    final bloc = context
                                        .read<VideoStudioBloc>();
                                    final liveState = bloc.state;
                                    final position =
                                        snapshot.data ??
                                        bloc.currentVersePosition;
                                    final activeVerse =
                                        liveState.currentVerse ?? verse;
                                    return CustomPaint(
                                      painter: VideoDynamicContentPainter(
                                        verse: activeVerse,
                                        projectVerses: liveState.verses,
                                        config: liveState.config,
                                        pageNumber: pageNumber,
                                        tafsirText: activeVerse?.tafsir,
                                        translationText:
                                            activeVerse?.translation,
                                        playbackPositionMs:
                                            position.inMilliseconds,
                                        totalDurationMs:
                                            liveState.currentVerseIndex <
                                                liveState.verseDurations.length
                                            ? liveState
                                                  .verseDurations[liveState
                                                      .currentVerseIndex]
                                                  .inMilliseconds
                                            : null,
                                        isPlaying: liveState.isPlaying,
                                        wordTimings:
                                            liveState.currentVerseWordTimings,
                                      ),
                                    );
                                  },
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),

          SizedBox(height: isLandscape ? 8.0 : 6.h),

          // 2. Bottom Playback & Scrubber Controls Bar (Matching Fullscreen Modal with light luxury theme)
          Padding(
            padding: EdgeInsets.only(
              left: isLandscape ? 8.0 : 16.w,
              right: isLandscape ? 8.0 : 16.w,
              top: isLandscape ? 6.0 : 4.h,
              bottom: isLandscape ? 6.0 : 6.h,
            ),
            child: RepaintBoundary(
              child: Container(
                padding: EdgeInsets.symmetric(
                  horizontal: isLandscape ? 12.0 : 14.w,
                  vertical: isLandscape ? 6.0 : 8.h,
                ),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.04),
                  borderRadius: BorderRadius.circular(
                    isLandscape ? 14.0 : 20.r,
                  ),
                  border: Border.all(
                    color: AppColors.accentGold.withValues(alpha: 0.20),
                    width: 1,
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Real-time Video Playback Timeline Scrubber
                    if (state.totalVideoDuration > Duration.zero)
                      VideoTimelineScrubber(
                        state: state,
                        isLandscape: isLandscape,
                      ),

                    // Verse indicator / step text
                    if (totalVerses > 0)
                      Padding(
                        padding: EdgeInsets.only(
                          bottom: isLandscape ? 2.0 : 4.h,
                        ),
                        child: Text(
                          config.startAyah == config.endAyah
                              ? l10n.videoStudioAyahOfSurah(
                                  config.startAyah,
                                  config.startAyah,
                                  QuranMetadata.getSurahNameForLocale(
                                    Localizations.localeOf(context)
                                        .languageCode,
                                    config.surahNumber,
                                  ),
                                )
                              : l10n.videoStudioAyahOfSurah(
                                  verse?.verseNumber ??
                                      (config.startAyah + currentIndex),
                                  config.endAyah,
                                  QuranMetadata.getSurahNameForLocale(
                                    Localizations.localeOf(context)
                                        .languageCode,
                                    config.surahNumber,
                                  ),
                                ),
                          style: TextStyle(
                            fontSize: isLandscape ? 9.5 : 10.5.sp,
                            color: AppColors.textSecondary,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),

                    // Playback Controls Row (Reset on Start, Prev/Play/Next in Center, Fullscreen on End)
                    Stack(
                      alignment: Alignment.center,
                      children: [
                        // 1. Reset / Replay Button (Start edge)
                        Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: IconButton(
                            onPressed: () {
                              context.read<VideoStudioBloc>().add(
                                const VideoStudioPlaybackReset(),
                              );
                            },
                            icon: const Icon(Icons.replay_rounded),
                            iconSize: isLandscape ? 18.0 : 20.sp,
                            color: AppColors.accentGold,
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(),
                            tooltip: l10n.videoStudioReplayFromStart,
                          ),
                        ),

                        // 2. Center Controls in LTR
                        Directionality(
                          textDirection: TextDirection.ltr,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              IconButton(
                                onPressed:
                                    currentIndex > 0 &&
                                        onVerseIndexChanged != null
                                    ? () =>
                                          onVerseIndexChanged!(currentIndex - 1)
                                    : null,
                                icon: const Icon(Icons.skip_previous_rounded),
                                iconSize: isLandscape ? 20.0 : 22.sp,
                                color: AppColors.accentGold,
                                disabledColor: AppColors.textSecondary
                                    .withValues(alpha: 0.3),
                                padding: EdgeInsets.zero,
                                constraints: BoxConstraints.tightFor(
                                  width: isLandscape ? 32.0 : 36.w,
                                  height: isLandscape ? 32.0 : 36.h,
                                ),
                                splashRadius: isLandscape ? 16.0 : 18.r,
                              ),
                              SizedBox(width: isLandscape ? 10.0 : 14.w),
                              GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTap: onTogglePlay,
                                child: Container(
                                  width: isLandscape ? 36.0 : 44.r,
                                  height: isLandscape ? 36.0 : 44.r,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: AppColors.accentGold,
                                    boxShadow: [
                                      BoxShadow(
                                        color: AppColors.accentGold.withValues(
                                          alpha: 0.35,
                                        ),
                                        blurRadius: 8,
                                        offset: const Offset(0, 2),
                                      ),
                                    ],
                                  ),
                                  child: state.isPreparingAudio
                                      ? Center(
                                          child: SizedBox(
                                            width: isLandscape ? 16.0 : 20.r,
                                            height: isLandscape ? 16.0 : 20.r,
                                            child:
                                                const CircularProgressIndicator(
                                                  strokeWidth: 2,
                                                  color: Colors.white,
                                                ),
                                          ),
                                        )
                                      : Icon(
                                          state.isPlaying
                                              ? Icons.pause_rounded
                                              : Icons.play_arrow_rounded,
                                          color: Colors.white,
                                          size: isLandscape ? 22.0 : 26.sp,
                                        ),
                                ),
                              ),
                              SizedBox(width: isLandscape ? 10.0 : 14.w),
                              IconButton(
                                onPressed:
                                    currentIndex < totalVerses - 1 &&
                                        onVerseIndexChanged != null
                                    ? () =>
                                          onVerseIndexChanged!(currentIndex + 1)
                                    : null,
                                icon: const Icon(Icons.skip_next_rounded),
                                iconSize: isLandscape ? 20.0 : 22.sp,
                                color: AppColors.accentGold,
                                disabledColor: AppColors.textSecondary
                                    .withValues(alpha: 0.3),
                                padding: EdgeInsets.zero,
                                constraints: BoxConstraints.tightFor(
                                  width: isLandscape ? 32.0 : 36.w,
                                  height: isLandscape ? 32.0 : 36.h,
                                ),
                                splashRadius: isLandscape ? 16.0 : 18.r,
                              ),
                            ],
                          ),
                        ),

                        // 3. Fullscreen Button (End edge)
                        if (onOpenFullscreen != null)
                          Align(
                            alignment: AlignmentDirectional.centerEnd,
                            child: IconButton(
                              onPressed: onOpenFullscreen,
                              icon: const Icon(Icons.fullscreen_rounded),
                              iconSize: isLandscape ? 19.0 : 22.sp,
                              color: AppColors.accentGold,
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(),
                              tooltip: l10n.videoStudioFullscreenPreview,
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
