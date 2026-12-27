import 'dart:math' as math;

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_text_styles.dart';
import '../../../../../core/utils/app_error_localizer.dart';
import '../../../../../core/utils/arabic_text_utils.dart';
import '../../../../../core/widgets/mixed_direction_text.dart';
import '../../../../../l10n/app_localizations.dart';
import '../../../../quran_audio/presentation/bloc/audio_bloc.dart';
import '../../../../quran_audio/presentation/bloc/audio_event.dart';
import '../../../../quran_audio/presentation/bloc/audio_state.dart';
import '../../../../quran_audio/presentation/widgets/tablet/audio_settings_sheet_tablet.dart';
import '../../../../quran_bookmarks/presentation/bloc/bookmark_bloc.dart';
import '../../../../quran_bookmarks/presentation/bloc/bookmark_event.dart';
import '../../../../quran_bookmarks/presentation/bloc/bookmark_state.dart';
import '../../../../quran_hifz/presentation/bloc/hifz_bloc.dart';
import '../../../../quran_hifz/presentation/bloc/hifz_event.dart';
import '../../../../quran_hifz/presentation/bloc/hifz_state.dart';
import '../../../../quran_verse_card/presentation/widgets/tablet/verse_card_generator_sheet_tablet.dart';
import '../../../data/models/verse_model.dart';
import '../../bloc/quran_bloc.dart';
import '../../bloc/quran_event.dart';
import '../../bloc/quran_state.dart';
import '../shared/overlay_position_delegate.dart';
import '../shared/tafsir_selector_menu.dart';
import 'word_meanings_sheet_tablet.dart';

class VerseActionMenuTablet extends StatefulWidget {
  final void Function({bool keepHighlight}) onDismiss;
  final VoidCallback? onClearHighlight;
  final Offset position;
  final Rect? verseRect;
  final VerseModel verse;
  final GlobalKey? pageRepaintKey;
  final int? pageNumber;

  const VerseActionMenuTablet({
    super.key,
    required this.onDismiss,
    this.onClearHighlight,
    required this.position,
    this.verseRect,
    required this.verse,
    this.pageRepaintKey,
    this.pageNumber,
  });

  @override
  State<VerseActionMenuTablet> createState() => _VerseActionMenuTabletState();
}

class _VerseActionMenuTabletState extends State<VerseActionMenuTablet>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _scaleAnimation;
  late Animation<double> _fadeAnimation;
  bool _isClosing = false;
  final Set<int> _downloadedTafsirs = Set.from(
    TafsirOption.cachedDownloadedIds,
  );
  final Map<int, double> _tafsirProgress = Map.from(
    TafsirOption.cachedProgressMap,
  );

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 250),
    );

    _scaleAnimation = Tween<double>(
      begin: 0.8,
      end: 1.0,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOutBack));

    _fadeAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOut));

    _checkDownloadedTafsirs();
    _controller.forward();
  }

  Future<void> _checkDownloadedTafsirs() async {
    if (!mounted) return;
    final repo = context.read<QuranBloc>().repository;
    const toCheck = [14, 91, 15, 90, 93, 94, 169, 168, 817];
    final results = await Future.wait(
      toCheck.map((id) async {
        final progressResult = await repo.getTafsirDownloadProgress(id);
        return (id, progressResult.fold((f) => 0.0, (progress) => progress));
      }),
    );
    if (!mounted) return;
    final Map<int, double> newProgress = {};
    final Set<int> newDownloaded = {};
    for (final pair in results) {
      final id = pair.$1;
      final progress = pair.$2;
      if (progress > 0.0) {
        newProgress[id] = progress;
      }
      if (progress >= 0.995) {
        newDownloaded.add(id);
      }
    }
    if (newProgress.isNotEmpty || newDownloaded.isNotEmpty) {
      TafsirOption.registerDownloadedIds(newDownloaded);
      for (final e in newProgress.entries) {
        TafsirOption.updateProgress(e.key, e.value);
      }
      setState(() {
        _tafsirProgress.addAll(newProgress);
        _downloadedTafsirs.addAll(newDownloaded);
      });
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Widget _buildMenuItem(
    IconData icon,
    String text,
    VoidCallback onTap, {
    Color? iconColor,
    bool closeMenu = true,
  }) {
    return _VerseActionMenuItemTablet(
      icon: icon,
      text: text,
      iconColor: iconColor,
      onTap: () {
        if (_isClosing) return;
        if (closeMenu) {
          widget.onDismiss();
        }
        onTap();
      },
    );
  }

  void _close({bool keepHighlight = false}) {
    if (_isClosing) return;
    _isClosing = true;
    _controller.reverse().then((_) {
      _isClosing = false;
      widget.onDismiss(keepHighlight: keepHighlight);
    });
  }

  String _stripHtml(String htmlString) {
    return ArabicTextUtils.cleanTafsirOrHtml(htmlString);
  }

  String _getTafsirName(BuildContext context, int id) {
    return TafsirOption.getTafsirName(context, id);
  }

  void _showOverlayContent(
    BuildContext context,
    String initialTitle,
    QuranState state,
    VoidCallback onRetry,
  ) {
    final quranBloc = context.read<QuranBloc>();
    final isLandscape =
        MediaQuery.sizeOf(context).width > MediaQuery.sizeOf(context).height;

    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.background, // Soft cream background
      constraints: BoxConstraints(maxWidth: isLandscape ? 520.0.w : 620.0.w),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular((isLandscape ? 18.0 : 24.0).r),
        ),
      ),
      isScrollControlled: true, // Allow it to expand nicely
      builder: (bottomSheetContext) {
        return BlocProvider.value(
          value: quranBloc,
          child: StatefulBuilder(
            builder: (context, setState) {
              final l10n = AppLocalizations.of(context)!;
              final isAr = Localizations.localeOf(context).languageCode == 'ar';
              return Directionality(
                textDirection: isAr ? TextDirection.rtl : TextDirection.ltr,
                child: Container(
                  constraints: BoxConstraints(
                    maxHeight: isLandscape
                        ? 480.0.h
                        : MediaQuery.sizeOf(context).height * 0.7,
                  ),
                  padding: EdgeInsets.fromLTRB(
                    (isLandscape ? 16.0 : 24.0).w,
                    (isLandscape ? 10.0 : 14.0).h,
                    (isLandscape ? 16.0 : 24.0).w,
                    math.max(
                      (isLandscape ? 16.0 : 20.0).h,
                      MediaQuery.paddingOf(context).bottom,
                    ),
                  ),
                  child: BlocConsumer<QuranBloc, QuranState>(
                    listener: (context, state) {
                      if (state is TafsirDownloaded) {
                        setState(() {
                          _tafsirProgress[state.resourceId] = 1.0;
                          _downloadedTafsirs.add(state.resourceId);
                        });
                        quranBloc.add(
                          FetchTafsir(
                            widget.verse.verseKey,
                            resourceId: state.resourceId,
                            languageCode: Localizations.localeOf(context)
                                .languageCode,
                          ),
                        );
                      } else if (state is TafsirDownloading) {
                        setState(() {
                          _tafsirProgress[state.resourceId] = state.progress;
                        });
                      } else if (state is TafsirLoaded) {
                        setState(() {
                          if (!state.isDownloading) {
                            _downloadedTafsirs.add(state.tafsir.tafsirId);
                            _tafsirProgress[state.tafsir.tafsirId] = 1.0;
                          } else {
                            _tafsirProgress[state
                                    .effectiveDownloadingResourceId] =
                                state.downloadProgress;
                          }
                        });
                      }
                    },
                    builder: (context, currentState) {
                      return Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // Gold Drag Handle
                          Center(
                            child: Container(
                              width: (isLandscape ? 40.0 : 56.0).w,
                              height: (isLandscape ? 3.5 : 4.5).h,
                              margin: EdgeInsets.only(
                                bottom: (isLandscape ? 10.0 : 16.0).h,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.accentGold,
                                borderRadius: BorderRadius.circular(
                                  (isLandscape ? 2.0 : 3.0).r,
                                ),
                              ),
                            ),
                          ),
                          if (currentState is TafsirLoaded ||
                              currentState is TafsirDownloading ||
                              currentState is TafsirDownloadError ||
                              currentState is TafsirPartialDownloadError ||
                              (currentState is QuranOverlayLoading &&
                                  initialTitle.contains(
                                    AppLocalizations.of(context)!.menuTafsir,
                                  )))
                            Stack(
                              alignment: Alignment.center,
                              children: [
                                Align(
                                  alignment: Alignment.center,
                                  child: Text(
                                    AppLocalizations.of(context)!.menuTafsir,
                                    style: AppTextStyles.headerText.copyWith(
                                      fontSize: (isLandscape ? 17.0 : 22.0).sp,
                                      color: AppColors.accentGold,
                                    ),
                                  ),
                                ),
                                Align(
                                  alignment: Alignment.centerRight,
                                  child: Builder(
                                    builder: (context) {
                                      final langCode = Localizations.localeOf(
                                        context,
                                      ).languageCode;
                                      int displayResourceId = langCode == 'en'
                                          ? 169
                                          : 16;
                                      if (currentState is TafsirLoaded) {
                                        displayResourceId =
                                            currentState.tafsir.tafsirId;
                                      } else if (currentState
                                          is TafsirDownloading) {
                                        displayResourceId =
                                            currentState.resourceId;
                                      } else if (currentState
                                          is TafsirDownloaded) {
                                        displayResourceId =
                                            currentState.resourceId;
                                      } else if (currentState
                                          is TafsirDownloadError) {
                                        displayResourceId =
                                            currentState.resourceId;
                                      } else if (currentState
                                          is TafsirPartialDownloadError) {
                                        displayResourceId =
                                            currentState.resourceId;
                                      }
                                      final activeId =
                                          currentState is TafsirDownloading
                                          ? currentState.resourceId
                                          : (currentState is TafsirLoaded &&
                                                    currentState.isDownloading
                                                ? currentState
                                                      .effectiveDownloadingResourceId
                                                : null);
                                      final activeProgress =
                                          currentState is TafsirDownloading
                                          ? currentState.progress
                                          : (currentState is TafsirLoaded &&
                                                    currentState.isDownloading
                                                ? currentState.downloadProgress
                                                : null);

                                      return TafsirSelectorMenu(
                                        selectedId: displayResourceId,
                                        options:
                                            TafsirOption.getLocalizedOptions(
                                              context,
                                              downloadedIds: _downloadedTafsirs,
                                              progressMap: _tafsirProgress,
                                              activeDownloadingId: activeId,
                                              activeDownloadProgress:
                                                  activeProgress,
                                            ),
                                        downloadedIds: _downloadedTafsirs,
                                        progressMap: _tafsirProgress,
                                        activeDownloadingId: activeId,
                                        activeDownloadProgress: activeProgress,
                                        onSelected: (int newValue) {
                                          quranBloc.add(
                                            FetchTafsir(
                                              widget.verse.verseKey,
                                              resourceId: newValue,
                                              languageCode:
                                                  Localizations.localeOf(
                                                    context,
                                                  ).languageCode,
                                            ),
                                          );
                                        },
                                        openUpwards: true,
                                        menuWidth: isLandscape
                                            ? (Localizations.localeOf(context)
                                                          .languageCode !=
                                                      'ar'
                                                  ? 180.0.w
                                                  : 120.0.w)
                                            : (Localizations.localeOf(context)
                                                          .languageCode !=
                                                      'ar'
                                                  ? 220.w
                                                  : 160.w),
                                        itemHeight:
                                            (isLandscape ? 32.0 : 42.0).h,
                                        itemFontSize:
                                            (isLandscape ? 12.5 : 15.5).sp,
                                        trigger: Container(
                                          height: (isLandscape ? 32.0 : 42.0).h,
                                          width: isLandscape
                                              ? (Localizations.localeOf(context)
                                                            .languageCode !=
                                                        'ar'
                                                    ? 130.0.w
                                                    : 90.0.w)
                                              : (Localizations.localeOf(context)
                                                            .languageCode !=
                                                        'ar'
                                                    ? 150.w
                                                    : 115.w),
                                          padding: EdgeInsets.symmetric(
                                            horizontal:
                                                (isLandscape ? 8.0 : 10.0).w,
                                          ),
                                          decoration: BoxDecoration(
                                            color: AppColors.background,
                                            borderRadius: BorderRadius.circular(
                                              (isLandscape ? 10.0 : 16.0).r,
                                            ),
                                            border: Border.all(
                                              color: AppColors.accentGold
                                                  .withValues(alpha: 0.3),
                                            ),
                                          ),
                                          child: Row(
                                            mainAxisAlignment:
                                                MainAxisAlignment.spaceBetween,
                                            children: [
                                              Expanded(
                                                child: Text(
                                                  _getTafsirName(
                                                    context,
                                                    displayResourceId,
                                                  ),
                                                  style: TextStyle(
                                                    fontSize:
                                                        (isLandscape
                                                                ? 12.0
                                                                : 14.0)
                                                            .sp,
                                                    fontWeight: FontWeight.w600,
                                                    color: AppColors.accentGold,
                                                  ),
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                ),
                                              ),
                                              Icon(
                                                Icons.arrow_drop_up_rounded,
                                                color: AppColors.accentGold,
                                                size:
                                                    (isLandscape ? 18.0 : 24.0)
                                                        .sp,
                                              ),
                                            ],
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                                ),
                              ],
                            )
                          else
                            Text(
                              initialTitle,
                              textAlign: TextAlign.center,
                              style: AppTextStyles.headerText.copyWith(
                                color: AppColors.accentGold,
                              ),
                            ),
                          SizedBox(height: 16.h),
                          if (currentState is QuranOverlayLoading)
                            Center(
                              child: Padding(
                                padding: EdgeInsets.all(32.0.r),
                                child: CupertinoActivityIndicator(
                                  color: AppColors.accentGold,
                                  radius: 14.r,
                                ),
                              ),
                            )
                          else if (currentState is TafsirDownloading)
                            Center(
                              child: TweenAnimationBuilder<double>(
                                tween: Tween<double>(
                                  begin: 0.0,
                                  end: currentState.progress,
                                ),
                                duration: const Duration(milliseconds: 500),
                                curve: Curves.easeOut,
                                builder: (context, value, child) {
                                  final l10n = AppLocalizations.of(context)!;
                                  return Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      CupertinoActivityIndicator(
                                        radius: 10.r,
                                        color: AppColors.bronzeIcon,
                                      ),
                                      SizedBox(width: 12.w),
                                      Text(
                                        l10n.downloadingTafsir(
                                          (value * 100).toStringAsFixed(1) ==
                                                  '0.0'
                                              ? 0
                                              : (value * 100).toInt(),
                                        ),
                                        style: AppTextStyles.menuItemText
                                            .copyWith(
                                              fontSize: 14.sp,
                                              color: AppColors.accentGold,
                                            ),
                                        textAlign: TextAlign.center,
                                      ),
                                    ],
                                  );
                                },
                              ),
                            )
                          else if (currentState is TafsirDownloadError)
                            Center(
                              child: Padding(
                                padding: EdgeInsets.symmetric(vertical: 16.0.h),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.error_outline,
                                      color: Colors.red,
                                      size: 40.sp,
                                    ),
                                    SizedBox(height: 12.h),
                                    Text(
                                      AppErrorLocalizer.localizeTafsirDownloadError(
                                        context,
                                        currentState.message,
                                      ),
                                      style: const TextStyle(color: Colors.red),
                                      textAlign: TextAlign.center,
                                    ),
                                    SizedBox(height: 12.h),
                                    ElevatedButton(
                                      onPressed: () {
                                        quranBloc.add(
                                          DownloadTafsir(
                                            currentState.resourceId,
                                          ),
                                        );
                                      },
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: AppColors.accentGold,
                                        foregroundColor: AppColors.background,
                                      ),
                                      child: Text(l10n.retry),
                                    ),
                                  ],
                                ),
                              ),
                            )
                          else if (currentState is TafsirPartialDownloadError)
                            Center(
                              child: Padding(
                                padding: EdgeInsets.symmetric(vertical: 24.0.h),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.downloading_rounded,
                                      color: AppColors.accentGold.withValues(
                                        alpha: 0.8,
                                      ),
                                      size: 48.sp,
                                    ),
                                    SizedBox(height: 16.h),
                                    Text(
                                      l10n.tafsirNotAvailableLocally,
                                      style: AppTextStyles.menuItemText
                                          .copyWith(
                                            fontWeight: FontWeight.w600,
                                          ),
                                      textAlign: TextAlign.center,
                                    ),
                                    SizedBox(height: 8.h),
                                    Text(
                                      l10n.tafsirPartialDownloadHint(
                                        ((_tafsirProgress[currentState
                                                        .resourceId] ??
                                                    0.0) *
                                                100)
                                            .toInt(),
                                      ),
                                      style: AppTextStyles.menuItemText
                                          .copyWith(
                                            fontSize: 14.sp,
                                            color: Colors.grey[700],
                                          ),
                                      textAlign: TextAlign.center,
                                    ),
                                    SizedBox(height: 24.h),
                                    ElevatedButton.icon(
                                      onPressed: () {
                                        quranBloc.add(
                                          DownloadTafsir(
                                            currentState.resourceId,
                                          ),
                                        );
                                      },
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: AppColors.accentGold,
                                        foregroundColor: AppColors.background,
                                        padding: EdgeInsets.symmetric(
                                          horizontal: 24.w,
                                          vertical: 12.h,
                                        ),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(
                                            24.r,
                                          ),
                                        ),
                                      ),
                                      icon: const Icon(
                                        Icons.play_arrow_rounded,
                                      ),
                                      label: Text(
                                        l10n.continueDownload,
                                        style: TextStyle(
                                          fontSize: 16.sp,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            )
                          else if (currentState is TafsirLoaded)
                            Flexible(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  if (currentState.isDownloading)
                                    Padding(
                                      padding: EdgeInsets.only(bottom: 16.0.h),
                                      child: TweenAnimationBuilder<double>(
                                        tween: Tween<double>(
                                          begin: 0.0,
                                          end: currentState.downloadProgress,
                                        ),
                                        duration: const Duration(
                                          milliseconds: 500,
                                        ),
                                        curve: Curves.easeOut,
                                        builder: (context, value, child) {
                                          return Row(
                                            textDirection: isAr
                                                ? TextDirection.rtl
                                                : TextDirection.ltr,
                                            children: [
                                              CupertinoActivityIndicator(
                                                radius: 9.r,
                                                color: AppColors.accentGold,
                                              ),
                                              SizedBox(width: 8.w),
                                              Expanded(
                                                child: Text(
                                                  l10n.downloadingTafsirBackground(
                                                    _getTafsirName(
                                                      context,
                                                      currentState
                                                          .effectiveDownloadingResourceId,
                                                    ),
                                                  ),
                                                  style: AppTextStyles
                                                      .menuItemText
                                                      .copyWith(
                                                        fontSize: 12.sp,
                                                        color: AppColors
                                                            .accentGold,
                                                      ),
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                ),
                                              ),
                                              SizedBox(width: 8.w),
                                              Text(
                                                '${(value * 100).toStringAsFixed(1)}%',
                                                style: AppTextStyles
                                                    .menuItemText
                                                    .copyWith(
                                                      fontSize: 12.sp,
                                                      color:
                                                          AppColors.accentGold,
                                                    ),
                                                textDirection:
                                                    TextDirection.ltr,
                                              ),
                                            ],
                                          );
                                        },
                                      ),
                                    ),
                                  Flexible(
                                    child: SingleChildScrollView(
                                      physics: const BouncingScrollPhysics(),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.stretch,
                                        children: [
                                          if (currentState
                                                  .tafsir
                                                  .groupVerseRange !=
                                              null) ...[
                                            Align(
                                              alignment:
                                                  Localizations.localeOf(
                                                        context,
                                                      ).languageCode ==
                                                      'ar'
                                                  ? Alignment.centerRight
                                                  : Alignment.centerLeft,
                                              child: Container(
                                                margin: EdgeInsets.only(
                                                  bottom: 12.h,
                                                ),
                                                padding: EdgeInsets.symmetric(
                                                  horizontal: 10.w,
                                                  vertical: 5.h,
                                                ),
                                                decoration: BoxDecoration(
                                                  color: AppColors.accentGold
                                                      .withValues(alpha: 0.12),
                                                  borderRadius:
                                                      BorderRadius.circular(
                                                        20.r,
                                                      ),
                                                  border: Border.all(
                                                    color: AppColors.accentGold
                                                        .withValues(alpha: 0.3),
                                                    width: 1.w,
                                                  ),
                                                ),
                                                child: Row(
                                                  mainAxisSize:
                                                      MainAxisSize.min,
                                                  children: [
                                                    Icon(
                                                      currentState
                                                              .tafsir
                                                              .isGroupContinuation
                                                          ? Icons.link_rounded
                                                          : Icons
                                                                .collections_bookmark_rounded,
                                                      size: 14.r,
                                                      color:
                                                          AppColors.accentGold,
                                                    ),
                                                    SizedBox(width: 6.w),
                                                    Text(
                                                      currentState
                                                              .tafsir
                                                              .isGroupContinuation
                                                          ? l10n.tafsirGroupContinuation(
                                                              Localizations.localeOf(
                                                                        context,
                                                                      ).languageCode ==
                                                                      'ar'
                                                                  ? ArabicTextUtils.convertEnglishToArabicDigits(
                                                                      currentState
                                                                          .tafsir
                                                                          .groupVerseRange!,
                                                                    )
                                                                  : currentState
                                                                        .tafsir
                                                                        .groupVerseRange!,
                                                            )
                                                          : l10n.tafsirGroupRange(
                                                              Localizations.localeOf(
                                                                        context,
                                                                      ).languageCode ==
                                                                      'ar'
                                                                  ? ArabicTextUtils.convertEnglishToArabicDigits(
                                                                      currentState
                                                                          .tafsir
                                                                          .groupVerseRange!,
                                                                    )
                                                                  : currentState
                                                                        .tafsir
                                                                        .groupVerseRange!,
                                                            ),
                                                      style: TextStyle(
                                                        fontSize: 14.5.sp,
                                                        fontWeight:
                                                            FontWeight.w600,
                                                        color: AppColors
                                                            .accentGold,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ),
                                          ],
                                          MixedDirectionText(
                                            text: _stripHtml(
                                              currentState.tafsir.text,
                                            ),
                                            style: TextStyle(
                                              fontSize:
                                                  (isLandscape ? 15.0 : 19.5)
                                                      .sp,
                                              height: isLandscape
                                                  ? 1.6
                                                  : 1.85.h,
                                              color: AppColors.textPrimary,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            )
                          else if (currentState is TranslationLoaded)
                            Builder(
                              builder: (context) {
                                final strippedText = _stripHtml(
                                  currentState.translation.text,
                                );
                                return Flexible(
                                  child: SingleChildScrollView(
                                    physics: const BouncingScrollPhysics(),
                                    child: SizedBox(
                                      width: MediaQuery.sizeOf(context).width,
                                      child: MixedDirectionText(
                                        text: strippedText,
                                        style: TextStyle(
                                          fontSize:
                                              (isLandscape ? 15.0 : 19.5).sp,
                                          height: isLandscape ? 1.6 : 1.85.h,
                                          color: AppColors.textPrimary,
                                        ),
                                      ),
                                    ),
                                  ),
                                );
                              },
                            )
                          else if (currentState is QuranOverlayError)
                            Center(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.error_outline,
                                    color: Colors.red,
                                    size: 40.r,
                                  ),
                                  SizedBox(height: 12.h),
                                  Text(
                                    AppErrorLocalizer.localize(
                                      context,
                                      currentState.message,
                                    ),
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(color: Colors.red),
                                  ),
                                  SizedBox(height: 12.h),
                                  ElevatedButton(
                                    onPressed: () {
                                      Navigator.pop(
                                        context,
                                      ); // Close sheet to retry safely
                                      onRetry();
                                    },
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: AppColors.accentGold,
                                      foregroundColor: AppColors.background,
                                    ),
                                    child: Text(l10n.retry),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      );
                    },
                  ),
                ),
              );
            },
          ),
        );
      },
    ).then((_) {
      if (widget.onClearHighlight != null) {
        widget.onClearHighlight!();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final isLandscape =
        MediaQuery.sizeOf(context).width > MediaQuery.sizeOf(context).height;
    final menuWidth = isLandscape ? 165.0.w : 205.w;
    final menuHeight = isLandscape ? 260.0.h : 330.h;
    final menuSize = Size(menuWidth, menuHeight);

    return Stack(
      children: [
        GestureDetector(
          onTap: _close,
          child: SizedBox(
            width: MediaQuery.sizeOf(context).width,
            height: MediaQuery.sizeOf(context).height,
          ),
        ),
        CustomSingleChildLayout(
          delegate: OverlayPositionDelegate(
            tapPosition: widget.position,
            verseRect: widget.verseRect,
            menuSize: menuSize,
            topPadding: MediaQuery.paddingOf(context).top,
            bottomPadding: MediaQuery.paddingOf(context).bottom,
          ),
          child: FadeTransition(
            opacity: _fadeAnimation,
            child: ScaleTransition(
              scale: _scaleAnimation,
              alignment: Alignment.topRight,
              child: Material(
                borderRadius: BorderRadius.circular(
                  (isLandscape ? 12.0 : 16.0).r,
                ),
                color: Colors.transparent,
                child: Container(
                  width: menuWidth,
                  decoration: BoxDecoration(
                    color: AppColors.surfaceCream,
                    borderRadius: BorderRadius.circular(
                      (isLandscape ? 12.0 : 16.0).r,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.textPrimary.withValues(alpha: 0.15),
                        blurRadius: (isLandscape ? 14.0 : 20.0).r,
                        offset: Offset(0, (isLandscape ? 4.0 : 8.0).h),
                      ),
                    ],
                    border: Border.all(
                      color: AppColors.verseMarkerGold,
                      width: (isLandscape ? 1.0 : 1.5).w,
                    ),
                  ),
                  child: Directionality(
                    textDirection:
                        Localizations.localeOf(context).languageCode == 'ar'
                        ? TextDirection.rtl
                        : TextDirection.ltr,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _buildMenuItem(
                          Icons.menu_book_outlined,
                          l10n.menuTafsir,
                          () {
                            final qBloc = context.read<QuranBloc>();
                            final langCode = Localizations.localeOf(context)
                                .languageCode;
                            _showOverlayContent(
                              context,
                              l10n.menuTafsirTitle,
                              qBloc.state,
                              () {
                                qBloc.add(
                                  FetchTafsir(
                                    widget.verse.verseKey,
                                    languageCode: langCode,
                                  ),
                                );
                              },
                            );
                            qBloc.add(
                              FetchTafsir(
                                widget.verse.verseKey,
                                languageCode: langCode,
                              ),
                            );
                            _close(keepHighlight: true);
                          },
                          closeMenu: false,
                        ),
                        Divider(
                          height: 1.h,
                          thickness: 1,
                          color: AppColors.divider,
                        ),
                        if (Localizations.localeOf(context).languageCode ==
                            'ar')
                          _buildMenuItem(
                            Icons.translate_rounded,
                            l10n.menuWordMeanings,
                            () {
                              _close(keepHighlight: true);
                              WordMeaningsSheetTablet.show(
                                context,
                                verse: widget.verse,
                              ).then((_) {
                                widget.onClearHighlight?.call();
                              });
                            },
                            closeMenu: false,
                          )
                        else
                          _buildMenuItem(
                            Icons.g_translate_outlined,
                            l10n.menuTranslation,
                            () {
                              final qBloc = context.read<QuranBloc>();
                              final langCode = Localizations.localeOf(context)
                                  .languageCode;
                              _showOverlayContent(
                                context,
                                l10n.menuTranslation,
                                qBloc.state,
                                () {
                                  qBloc.add(
                                    FetchTranslation(
                                      widget.verse.verseKey,
                                      languageCode: langCode,
                                    ),
                                  );
                                },
                              );
                              qBloc.add(
                                FetchTranslation(
                                  widget.verse.verseKey,
                                  languageCode: langCode,
                                ),
                              );
                              _close(keepHighlight: true);
                            },
                            closeMenu: false,
                          ),
                        Divider(
                          height: 1.h,
                          thickness: 1,
                          color: AppColors.divider,
                        ),
                        BlocBuilder<AudioBloc, AudioState>(
                          buildWhen: (prev, curr) {
                            if (prev is AudioPlaying && curr is AudioPlaying) {
                              return prev.currentVerseId ~/ 1000 !=
                                      curr.currentVerseId ~/ 1000 ||
                                  prev.isTimingUnavailable !=
                                      curr.isTimingUnavailable;
                            }
                            return AudioState.playbackOrSurahChanged(
                              prev,
                              curr,
                            );
                          },
                          builder: (context, audioState) {
                            final bloc = context.read<AudioBloc>();
                            final isAudioActive =
                                audioState is! AudioIdle &&
                                audioState is! AudioError;
                            final canGoToVerse =
                                isAudioActive &&
                                bloc.hasActiveVerseTimings &&
                                bloc.currentPlayingSurah == widget.verse.surah;

                            return _buildMenuItem(
                              Icons.play_circle_outline,
                              canGoToVerse
                                  ? l10n.menuGoToVerse
                                  : l10n.menuListen,
                              () {
                                if (canGoToVerse) {
                                  bloc.add(PlayVerse('', widget.verse.id));
                                } else {
                                  showAudioSettingsSheetTablet(
                                    context,
                                    verseId: widget.verse.id,
                                  );
                                }
                              },
                            );
                          },
                        ),
                        Divider(
                          height: 1.h,
                          thickness: 1,
                          color: AppColors.divider,
                        ),
                        BlocBuilder<HifzBloc, HifzState>(
                          buildWhen: (prev, curr) =>
                              prev.isHifzModeActive != curr.isHifzModeActive,
                          builder: (context, hifzState) {
                            final isHifzActive = hifzState.isHifzModeActive;
                            return _buildMenuItem(
                              isHifzActive
                                  ? Icons.visibility_off_outlined
                                  : Icons.school_outlined,
                              isHifzActive
                                  ? l10n.hifzDisableMode
                                  : l10n.hifzEnableMode,
                              () {
                                context.read<HifzBloc>().add(
                                  const ToggleHifzMode(),
                                );
                              },
                            );
                          },
                        ),
                        Divider(
                          height: 1.h,
                          thickness: 1,
                          color: AppColors.divider,
                        ),
                        _buildMenuItem(
                          Icons.share_outlined,
                          l10n.menuShareCard,
                          () {
                            final qState = context.read<QuranBloc>().state;
                            String? translationText;
                            if (qState is TranslationLoaded) {
                              translationText = qState.translation.text;
                            }
                            showVerseCardGeneratorModalTablet(
                              context,
                              verse: widget.verse,
                              translationText: translationText,
                              pageRepaintKey: widget.pageRepaintKey,
                              pageNumber: widget.pageNumber,
                              initialFormat: ShareFormat.video,
                              initialVerses: [widget.verse],
                            );
                          },
                        ),
                        Divider(
                          height: 1.h,
                          thickness: 1,
                          color: AppColors.divider,
                        ),
                        BlocBuilder<BookmarkBloc, BookmarkState>(
                          buildWhen: (prev, curr) =>
                              prev.isBookmarked(widget.verse.verseKey) !=
                              curr.isBookmarked(widget.verse.verseKey),
                          builder: (context, state) {
                            final isBookmarked = state.isBookmarked(
                              widget.verse.verseKey,
                            );
                            return _buildMenuItem(
                              isBookmarked
                                  ? Icons.bookmark
                                  : Icons.bookmark_border,
                              isBookmarked
                                  ? l10n.menuBookmarkRemove
                                  : l10n.menuBookmarkAdd,
                              () {
                                context.read<BookmarkBloc>().add(
                                  ToggleBookmark(widget.verse.verseKey),
                                );
                              },
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _VerseActionMenuItemTablet extends StatelessWidget {
  final IconData icon;
  final String text;
  final VoidCallback onTap;
  final Color? iconColor;

  const _VerseActionMenuItemTablet({
    required this.icon,
    required this.text,
    required this.onTap,
    this.iconColor,
  });

  @override
  Widget build(BuildContext context) {
    final isLandscape =
        MediaQuery.sizeOf(context).width > MediaQuery.sizeOf(context).height;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: (isLandscape ? 12.0 : 14.0).w,
          vertical: (isLandscape ? 8.0 : 10.0).h,
        ),
        child: Row(
          children: [
            Icon(
              icon,
              color: iconColor ?? AppColors.bronzeIcon,
              size: (isLandscape ? 18.0 : 20.0).sp,
            ),
            SizedBox(width: (isLandscape ? 8.0 : 10.0).w),
            Expanded(
              child: Text(
                text,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: (isLandscape ? 13.5 : 14.5).sp,
                  color: AppColors.inkBrown,
                  fontWeight: FontWeight.normal,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
