import 'dart:async';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../../core/utils/app_snack_bar.dart';
import '../../../../../core/constants/quran_metadata.dart';
import '../../../../../core/network/audio_download_manager.dart';
import '../../../../../core/services/audio_preferences_service.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/utils/reciter_localization.dart';
import '../../../../../l10n/app_localizations.dart';
import '../../bloc/audio_bloc.dart';
import '../../bloc/audio_event.dart';
import '../shared/audio_selector_button.dart';
import '../shared/reciter_picker_modal.dart';
import '../shared/surah_download_status_card.dart';

class QuranAudioManagerViewDesktop extends StatefulWidget {
  const QuranAudioManagerViewDesktop({super.key});

  @override
  State<QuranAudioManagerViewDesktop> createState() =>
      _QuranAudioManagerViewDesktopState();
}

class _QuranAudioManagerViewDesktopState
    extends State<QuranAudioManagerViewDesktop> {
  late final AudioDownloadManager _downloadManager;

  String _selectedCategory = AudioDownloadManager.reciterCategories.keys.first;
  late String _selectedReciter;

  // Track download status: 1.0=done, 0.0-0.99=partial/downloading, -1.0=not downloaded
  final Map<int, ValueNotifier<double>> _surahProgress = {};
  final Set<int> _activeDownloads = {};
  final Map<int, int> _activeDownloadTokens = {};
  final Map<int, StreamSubscription<double>> _streamSubscriptions = {};
  int _nextDownloadToken = 0;
  int _trackerGeneration = 0;
  bool _isLoadingStatus = true;
  bool _isDownloadingAll = false;
  final ValueNotifier<bool> _isAllDownloaded = ValueNotifier<bool>(false);

  void _recomputeAllDownloaded() {
    final allDone =
        _surahProgress.length == 114 &&
        _surahProgress.values.every((n) => n.value >= 1.0);
    if (_isAllDownloaded.value != allDone) {
      _isAllDownloaded.value = allDone;
    }
  }

  void _attachActiveSurahStream(
    String category,
    String reciter,
    int surah,
    int trackerGen,
  ) {
    if (_streamSubscriptions.containsKey(surah)) return;
    final stream = _downloadManager.getSurahDownloadProgressStream(
      category,
      reciter,
      surah,
    );
    if (stream == null) return;
    final numAyahs = QuranMetadata.surahLengths[surah - 1];
    final prog = _downloadManager.getActiveSurahDownloadProgress(
      category,
      reciter,
      surah,
    );
    _surahProgress[surah]?.value = prog;
    if (!_activeDownloads.contains(surah) && mounted) {
      setState(() => _activeDownloads.add(surah));
    }
    late final StreamSubscription<double> sub;
    sub = stream.listen(
      (p) {
        if (mounted && _trackerGeneration == trackerGen) {
          _surahProgress[surah]?.value = p;
          if (p >= 1.0) {
            setState(() => _activeDownloads.remove(surah));
            _recomputeAllDownloaded();
          }
        }
      },
      onDone: () async {
        if (identical(_streamSubscriptions[surah], sub)) {
          _streamSubscriptions.remove(surah);
        }
        final progress = await _downloadManager.getSurahDownloadProgress(
          category,
          reciter,
          surah,
          numAyahs,
        );
        if (mounted &&
            _trackerGeneration == trackerGen &&
            _selectedCategory == category &&
            _selectedReciter == reciter &&
            !_activeDownloadTokens.containsKey(surah)) {
          _surahProgress[surah]?.value = progress > 0 ? progress : -1.0;
          setState(() => _activeDownloads.remove(surah));
          _recomputeAllDownloaded();
        }
      },
    );
    _streamSubscriptions[surah] = sub;
  }

  Future<void> _refreshSurahStatusesSilently() async {
    if (!mounted || _surahProgress.length != 114) return;
    final trackerGen = _trackerGeneration;
    final category = _selectedCategory;
    final reciter = _selectedReciter;

    await Future.wait([
      for (int surah = 1; surah <= 114; surah++)
        if (!_activeDownloads.contains(surah) &&
            !_downloadManager.isSurahDownloading(category, reciter, surah))
          _downloadManager
              .getSurahDownloadProgress(
                category,
                reciter,
                surah,
                QuranMetadata.surahLengths[surah - 1],
              )
              .then((progress) {
                if (mounted && _trackerGeneration == trackerGen) {
                  _surahProgress[surah]?.value = progress > 0 ? progress : -1.0;
                }
              }),
    ]);

    if (mounted && _trackerGeneration == trackerGen) {
      _recomputeAllDownloaded();
    }
  }

  void _onLocalFilesChanged() {
    if (!mounted) return;
    _refreshSurahStatusesSilently();
  }

  void _syncBatchDownloadState() {
    if (!mounted) return;
    final wasDownloadingAll = _isDownloadingAll;
    final runningForCurrent = _downloadManager.isBatchDownloading(
      _selectedCategory,
      _selectedReciter,
    );
    if (_isDownloadingAll != runningForCurrent) {
      setState(() {
        _isDownloadingAll = runningForCurrent;
        if (!runningForCurrent) {
          _activeDownloads.removeWhere(
            (s) =>
                !_activeDownloadTokens.containsKey(s) &&
                !_downloadManager.isSurahDownloading(
                  _selectedCategory,
                  _selectedReciter,
                  s,
                ),
          );
        }
      });
    }
    if (runningForCurrent) {
      final activeSurah = _downloadManager.activeBatchSurahFor(
        _selectedCategory,
        _selectedReciter,
      );
      if (activeSurah != null) {
        _attachActiveSurahStream(
          _selectedCategory,
          _selectedReciter,
          activeSurah,
          _trackerGeneration,
        );
      }
    } else if (wasDownloadingAll) {
      _refreshSurahStatusesSilently();
    }
  }

  @override
  void initState() {
    super.initState();
    _downloadManager = context.read<AudioDownloadManager>();
    _selectedReciter =
        AudioDownloadManager.reciterCategories[_selectedCategory]!.keys.first;
    AudioDownloadManager.batchStateVersion.addListener(_syncBatchDownloadState);
    AudioDownloadManager.localFilesVersion.addListener(_onLocalFilesChanged);
    _initializeProgressTrackers();
  }

  @override
  void dispose() {
    AudioDownloadManager.batchStateVersion.removeListener(
      _syncBatchDownloadState,
    );
    AudioDownloadManager.localFilesVersion.removeListener(_onLocalFilesChanged);
    for (final sub in _streamSubscriptions.values) {
      sub.cancel();
    }
    _streamSubscriptions.clear();
    for (final n in _surahProgress.values) {
      n.dispose();
    }
    _isAllDownloaded.dispose();
    super.dispose();
  }

  Future<void> _initializeProgressTrackers() async {
    if (!mounted) return;
    final trackerGen = ++_trackerGeneration;
    final category = _selectedCategory;
    final reciter = _selectedReciter;
    setState(() => _isLoadingStatus = true);

    for (final sub in _streamSubscriptions.values) {
      sub.cancel();
    }
    _streamSubscriptions.clear();
    _activeDownloads.clear();
    _activeDownloadTokens.clear();

    for (int i = 1; i <= 114; i++) {
      _surahProgress[i] ??= ValueNotifier(-1.0);
      _surahProgress[i]!.value = -1.0;
    }
    _isAllDownloaded.value = false;

    final futures = <Future<void>>[];
    for (int i = 1; i <= 114; i++) {
      final surah = i;
      final numAyahs = QuranMetadata.surahLengths[surah - 1];

      if (_downloadManager.isSurahDownloading(category, reciter, surah)) {
        _activeDownloads.add(surah);
        _surahProgress[surah]!.value = _downloadManager
            .getActiveSurahDownloadProgress(category, reciter, surah);
        final stream = _downloadManager.getSurahDownloadProgressStream(
          category,
          reciter,
          surah,
        );
        if (stream != null) {
          late final StreamSubscription<double> sub;
          sub = stream.listen(
            (p) {
              if (mounted && _trackerGeneration == trackerGen) {
                _surahProgress[surah]?.value = p;
                if (p >= 1.0) {
                  setState(() => _activeDownloads.remove(surah));
                  _recomputeAllDownloaded();
                }
              }
            },
            onDone: () async {
              if (identical(_streamSubscriptions[surah], sub)) {
                _streamSubscriptions.remove(surah);
              }
              final progress = await _downloadManager.getSurahDownloadProgress(
                category,
                reciter,
                surah,
                numAyahs,
              );
              if (mounted &&
                  _trackerGeneration == trackerGen &&
                  _selectedCategory == category &&
                  _selectedReciter == reciter &&
                  !_activeDownloadTokens.containsKey(surah)) {
                _surahProgress[surah]?.value = progress > 0 ? progress : -1.0;
                setState(() => _activeDownloads.remove(surah));
                _recomputeAllDownloaded();
              }
            },
          );
          _streamSubscriptions[surah] = sub;
        }
      } else {
        futures.add(
          _downloadManager
              .getSurahDownloadProgress(category, reciter, surah, numAyahs)
              .then((progress) {
                if (progress > 0 &&
                    mounted &&
                    _trackerGeneration == trackerGen) {
                  _surahProgress[surah]!.value = progress;
                }
              }),
        );
      }
    }
    await Future.wait(futures);

    if (mounted && _trackerGeneration == trackerGen) {
      _recomputeAllDownloaded();
      _isDownloadingAll = _downloadManager.isBatchDownloading(
        category,
        reciter,
      );
      setState(() => _isLoadingStatus = false);
    }
  }

  void _onReciterChanged(String newReciter) {
    if (_selectedReciter == newReciter) return;
    setState(() => _selectedReciter = newReciter);
    _initializeProgressTrackers();
  }

  Future<bool> _downloadSurah(int surah) async {
    if (_activeDownloads.contains(surah)) return true;

    final category = _selectedCategory;
    final reciter = _selectedReciter;
    final token = ++_nextDownloadToken;
    _activeDownloadTokens[surah] = token;

    if (mounted) {
      setState(() => _activeDownloads.add(surah));
    } else {
      _activeDownloads.add(surah);
    }

    final notifier = _surahProgress[surah]!;
    if (notifier.value < 0) {
      notifier.value = 0.0;
    }

    final numAyahs = QuranMetadata.surahLengths[surah - 1];
    bool isSuccess = false;
    final audioBloc = context.read<AudioBloc>();
    final rootMessenger = ScaffoldMessenger.maybeOf(context);
    final langCode = Localizations.localeOf(context).languageCode;
    final surahName = QuranMetadata.getSurahNameForLocale(langCode, surah);
    final l10n = AppLocalizations.of(context)!;

    bool isCurrentViewToken() =>
        _selectedCategory == category &&
        _selectedReciter == reciter &&
        _activeDownloadTokens[surah] == token;

    try {
      await _downloadManager.downloadSurah(
        category,
        reciter,
        surah,
        numAyahs,
        onProgress: (p) {
          if (mounted && isCurrentViewToken()) {
            notifier.value = p;
          }
        },
      );
      isSuccess = true;
      audioBloc.add(
        SurahDownloadedEvent(
          surahNumber: surah,
          category: category,
          reciterKey: reciter,
        ),
      );
      if (mounted && isCurrentViewToken()) {
        notifier.value = 1.0;
        _recomputeAllDownloaded();
      } else if (!mounted && rootMessenger != null && rootMessenger.mounted) {
        rootMessenger.showSnackBar(
          SnackBar(
            content: Row(
              children: [
                Icon(
                  Icons.check_circle_rounded,
                  color: AppColors.accentGold,
                  size: 20.r,
                ),
                SizedBox(width: 10.w),
                Expanded(
                  child: Text(
                    l10n.audioDownloadSuccess(surahName),
                    style: TextStyle(
                      fontSize: 14.sp,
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
          ),
        );
      }
    } catch (e) {
      isSuccess = false;
      final isCancelled = SurahDownloadStatusCard.isCancellationError(e);
      if (!isCurrentViewToken()) {
        if (!mounted &&
            !isCancelled &&
            rootMessenger != null &&
            rootMessenger.mounted) {
          final errorMsg = SurahDownloadStatusCard.resolveDownloadErrorMessage(
            l10n,
            e,
          );
          rootMessenger.hideCurrentSnackBar();
          rootMessenger.showSnackBar(
            SnackBar(
              content: Text(errorMsg),
              backgroundColor: Colors.redAccent,
            ),
          );
        }
        return false;
      }
      final actualProgress = await _downloadManager.getSurahDownloadProgress(
        category,
        reciter,
        surah,
        numAyahs,
      );
      if (mounted) {
        if (!isCurrentViewToken()) return false;
        notifier.value = actualProgress > 0 ? actualProgress : -1.0;
        if (!isCancelled) {
          final errorMsg = SurahDownloadStatusCard.resolveDownloadErrorMessage(
            l10n,
            e,
          );
          AppSnackBar.showError(context, errorMsg);
        }
      } else if (!isCancelled &&
          rootMessenger != null &&
          rootMessenger.mounted) {
        final errorMsg = SurahDownloadStatusCard.resolveDownloadErrorMessage(
          l10n,
          e,
        );
        rootMessenger.hideCurrentSnackBar();
        rootMessenger.showSnackBar(
          SnackBar(content: Text(errorMsg), backgroundColor: Colors.redAccent),
        );
      }
    } finally {
      final ownsToken = _activeDownloadTokens[surah] == token;
      if (ownsToken) {
        _activeDownloadTokens.remove(surah);
      }
      if (ownsToken &&
          _selectedCategory == category &&
          _selectedReciter == reciter) {
        if (mounted) {
          setState(() => _activeDownloads.remove(surah));
        } else {
          _activeDownloads.remove(surah);
        }
      }
    }
    return isSuccess;
  }

  void _cancelSurahDownload(int surah) {
    _activeDownloadTokens.remove(surah);
    _downloadManager.cancelSurahDownload(
      _selectedCategory,
      _selectedReciter,
      surah,
    );
    _streamSubscriptions[surah]?.cancel();
    _streamSubscriptions.remove(surah);
    _activeDownloads.remove(surah);
    if (mounted) setState(() {});
  }

  Future<void> _downloadAll() async {
    final l10n = AppLocalizations.of(context)!;
    if (_isDownloadingAll ||
        _downloadManager.isBatchDownloading(
          _selectedCategory,
          _selectedReciter,
        )) {
      _downloadManager.cancelBatchDownload();
      if (mounted) {
        setState(() {
          _isDownloadingAll = false;
          _activeDownloads.removeWhere(
            (s) => !_activeDownloadTokens.containsKey(s),
          );
        });
        AppSnackBar.show(
          context,
          message: l10n.audioDownloadPaused,
          icon: Icons.pause_circle_outline_rounded,
        );
      }
      return;
    }
    if (_isAllDownloaded.value) return;
    if (_downloadManager.isAnyBatchDownloading) {
      _downloadManager.cancelBatchDownload();
    }

    if (mounted) {
      setState(() => _isDownloadingAll = true);
      AppSnackBar.show(
        context,
        message: l10n.audioDownloadStartingAll,
        icon: Icons.downloading_rounded,
      );
    }

    final trackerGen = _trackerGeneration;
    final category = _selectedCategory;
    final reciter = _selectedReciter;
    final audioBloc = context.read<AudioBloc>();
    final rootMessenger = ScaffoldMessenger.maybeOf(context);

    bool isMatchingBatchTarget() =>
        mounted &&
        _trackerGeneration == trackerGen &&
        _selectedCategory == category &&
        _selectedReciter == reciter;

    await _downloadManager.startBatchDownload(
      category,
      reciter,
      onSurahProgress: (surah, p) {
        if (isMatchingBatchTarget()) {
          final prev = _surahProgress[surah]?.value ?? -1.0;
          _surahProgress[surah]?.value = p;
          if (p >= 1.0) {
            if (prev < 1.0) {
              audioBloc.add(
                SurahDownloadedEvent(
                  surahNumber: surah,
                  category: category,
                  reciterKey: reciter,
                ),
              );
            }
            if (_activeDownloads.contains(surah)) {
              setState(() => _activeDownloads.remove(surah));
            }
            _recomputeAllDownloaded();
          } else if (!_activeDownloads.contains(surah)) {
            setState(() => _activeDownloads.add(surah));
          }
        }
      },
      onCompleted: (success, failedCount) {
        if (isMatchingBatchTarget()) {
          setState(() {
            _isDownloadingAll = false;
            _activeDownloads.removeWhere(
              (s) =>
                  !_activeDownloadTokens.containsKey(s) &&
                  !_downloadManager.isSurahDownloading(category, reciter, s),
            );
          });
          _recomputeAllDownloaded();
          if (success) {
            if (failedCount == 0) {
              AppSnackBar.showSuccess(context, l10n.audioDownloadAllSuccess);
            } else {
              AppSnackBar.showError(
                context,
                l10n.audioDownloadFailedCount(failedCount),
              );
            }
          }
        } else if (!mounted &&
            success &&
            rootMessenger != null &&
            rootMessenger.mounted) {
          if (failedCount == 0) {
            rootMessenger.showSnackBar(
              SnackBar(
                content: Text(l10n.audioDownloadAllSuccess),
                behavior: SnackBarBehavior.floating,
              ),
            );
          }
        }
      },
    );
  }

  Future<void> _deleteSurah(int surah) async {
    context.read<AudioBloc>().add(
      SurahDeletedEvent(
        surahNumber: surah,
        category: _selectedCategory,
        reciterKey: _selectedReciter,
      ),
    );

    final numAyahs = QuranMetadata.surahLengths[surah - 1];
    await _downloadManager.deleteSurah(
      _selectedCategory,
      _selectedReciter,
      surah,
      numAyahs,
    );

    if (mounted) {
      _surahProgress[surah]?.value = -1.0;
      _recomputeAllDownloaded();
      HapticFeedback.lightImpact();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final isAr = Localizations.localeOf(context).languageCode == 'ar';
    final categories = AudioDownloadManager.reciterCategories.keys.toList();
    final reciters = AudioDownloadManager.reciterCategories[_selectedCategory]!;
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
                                    value: _selectedCategory,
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
                                    onChanged: (cat) {
                                      setState(() {
                                        _selectedCategory = cat;
                                        _selectedReciter = AudioDownloadManager
                                            .reciterCategories[cat]!
                                            .keys
                                            .first;
                                      });
                                      _initializeProgressTrackers();
                                    },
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
                                    value: _selectedReciter,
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
                                    onTap: (_selectedCategory == 'مرتل')
                                        ? () async {
                                            final audioPrefs = context
                                                .read<
                                                  AudioPreferencesService
                                                >();
                                            final chosen =
                                                await ReciterPickerModal.showAsDialog(
                                                  context: context,
                                                  selectedCategory:
                                                      _selectedCategory,
                                                  selectedReciter:
                                                      _selectedReciter,
                                                  reciters: reciters.keys
                                                      .toList(),
                                                  audioPrefs: audioPrefs,
                                                );
                                            if (!mounted) return;
                                            if (chosen != null) {
                                              _onReciterChanged(chosen);
                                            }
                                          }
                                        : null,
                                    onChanged: _onReciterChanged,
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
                          value: _selectedCategory,
                          items: categories,
                          height: 56.h,
                          labelFontSize: 14.sp,
                          valueFontSize: 17.sp,
                          itemFontSize: 17.sp,
                          iconSize: 24.sp,
                          labelBuilder: (c) =>
                              ReciterLocalization.localize(context, c),
                          onChanged: (cat) {
                            setState(() {
                              _selectedCategory = cat;
                              _selectedReciter = AudioDownloadManager
                                  .reciterCategories[cat]!
                                  .keys
                                  .first;
                            });
                            _initializeProgressTrackers();
                          },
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
                          value: _selectedReciter,
                          items: reciters.keys.toList(),
                          height: 56.h,
                          labelFontSize: 14.sp,
                          valueFontSize: 17.sp,
                          itemFontSize: 17.sp,
                          iconSize: 24.sp,
                          labelBuilder: (r) =>
                              ReciterLocalization.localize(context, r),
                          onTap: (_selectedCategory == 'مرتل')
                              ? () async {
                                  final audioPrefs = context
                                      .read<AudioPreferencesService>();
                                  final chosen =
                                      await ReciterPickerModal.showAsDialog(
                                        context: context,
                                        selectedCategory: _selectedCategory,
                                        selectedReciter: _selectedReciter,
                                        reciters: reciters.keys.toList(),
                                        audioPrefs: audioPrefs,
                                      );
                                  if (!mounted) return;
                                  if (chosen != null) {
                                    _onReciterChanged(chosen);
                                  }
                                }
                              : null,
                          onChanged: _onReciterChanged,
                        ),
                      ],
                      SizedBox(height: 16.h),
                      SizedBox(
                        height: 56.h,
                        child: ValueListenableBuilder<bool>(
                          valueListenable: _isAllDownloaded,
                          builder: (context, allDownloaded, _) {
                            final isCompleteState =
                                allDownloaded && !_isDownloadingAll;
                            return ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: _isDownloadingAll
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
                              icon: _isDownloadingAll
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
                                _isDownloadingAll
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
                              onPressed: (_isLoadingStatus || isCompleteState)
                                  ? null
                                  : _downloadAll,
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            if (_isLoadingStatus)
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
                      progressNotifier: _surahProgress[surah]!,
                      isActivelyDownloading: _activeDownloads.contains(surah),
                      onDownload: () => _downloadSurah(surah),
                      onCancel: () => _cancelSurahDownload(surah),
                      onDelete: () => _deleteSurah(surah),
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
                      progressNotifier: _surahProgress[surah]!,
                      isActivelyDownloading: _activeDownloads.contains(surah),
                      onDownload: () => _downloadSurah(surah),
                      onCancel: () => _cancelSurahDownload(surah),
                      onDelete: () => _deleteSurah(surah),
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
