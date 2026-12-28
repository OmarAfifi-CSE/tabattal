import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../core/constants/quran_metadata.dart';
import '../../../../../core/network/audio_download_manager.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/utils/app_snack_bar.dart';
import '../../../../../core/utils/quran_index_filter.dart';
import '../../../../../l10n/app_localizations.dart';
import '../../bloc/audio_bloc.dart';
import '../../bloc/audio_event.dart';
import 'surah_download_status_card.dart';

/// Shared state & download-lifecycle logic for Quran Audio Manager views
/// (Mobile, Tablet, Desktop). Platform widgets keep their own `build()` trees
/// and styling untouched.
mixin QuranAudioManagerLogicMixin<T extends StatefulWidget> on State<T> {
  late final AudioDownloadManager downloadManager;
  late final List<String> categories = AudioDownloadManager
      .reciterCategories
      .keys
      .toList(growable: false);

  String selectedCategory = AudioDownloadManager.reciterCategories.keys.first;
  late String selectedReciter;
  late List<String> recitersForSelectedCategory;

  // Track download status: 1.0=done, 0.0-0.99=partial/downloading, -1.0=not downloaded
  final Map<int, ValueNotifier<double>> surahProgress = {};
  final Set<int> activeDownloads = {};
  final Map<int, int> _activeDownloadTokens = {};
  final Map<int, StreamSubscription<double>> _streamSubscriptions = {};
  int _nextDownloadToken = 0;
  int _trackerGeneration = 0;
  bool isLoadingStatus = true;
  bool isDownloadingAll = false;
  final ValueNotifier<bool> isAllDownloaded = ValueNotifier<bool>(false);

  // Surah search & scroll state shared across Mobile, Tablet, and Desktop.
  // Isolated via ValueNotifiers so typing never rebuilds Scaffold, AppBar,
  // top selector card, or the pinned search TextField itself.
  final TextEditingController surahSearchController = TextEditingController();
  final FocusNode surahSearchFocusNode = FocusNode();
  final ScrollController scrollController = ScrollController();
  final ValueNotifier<bool> hasSearchQueryNotifier = ValueNotifier<bool>(false);
  final ValueNotifier<List<int>> filteredSurahsNotifier =
      ValueNotifier<List<int>>(QuranIndexFilter.filterSurahs(''));
  String _surahSearchQuery = '';

  /// Override in platform views if the off-screen completion SnackBar uses
  /// platform-specific icon or typography tokens.
  @protected
  SnackBar buildBackgroundDownloadSuccessSnackBar(String message) {
    return SnackBar(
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
              message,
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
    );
  }

  void _recomputeAllDownloaded() {
    final allDone =
        surahProgress.length == 114 &&
        surahProgress.values.every((n) => n.value >= 1.0);
    if (isAllDownloaded.value != allDone) {
      isAllDownloaded.value = allDone;
    }
  }

  void _attachActiveSurahStream(
    String category,
    String reciter,
    int surah,
    int trackerGen,
  ) {
    if (_streamSubscriptions.containsKey(surah)) return;
    final stream = downloadManager.getSurahDownloadProgressStream(
      category,
      reciter,
      surah,
    );
    if (stream == null) return;
    final numAyahs = QuranMetadata.surahLengthOf(surah);
    final prog = downloadManager.getActiveSurahDownloadProgress(
      category,
      reciter,
      surah,
    );
    surahProgress[surah]?.value = prog;
    if (!activeDownloads.contains(surah) && mounted) {
      setState(() => activeDownloads.add(surah));
    }
    late final StreamSubscription<double> sub;
    sub = stream.listen(
      (p) {
        if (mounted && _trackerGeneration == trackerGen) {
          surahProgress[surah]?.value = p;
          if (p >= 1.0) {
            setState(() => activeDownloads.remove(surah));
            _recomputeAllDownloaded();
          }
        }
      },
      onDone: () async {
        if (identical(_streamSubscriptions[surah], sub)) {
          _streamSubscriptions.remove(surah);
        }
        final progress = await downloadManager.getSurahDownloadProgress(
          category,
          reciter,
          surah,
          numAyahs,
        );
        if (mounted &&
            _trackerGeneration == trackerGen &&
            selectedCategory == category &&
            selectedReciter == reciter &&
            !_activeDownloadTokens.containsKey(surah)) {
          surahProgress[surah]?.value = progress > 0 ? progress : -1.0;
          setState(() => activeDownloads.remove(surah));
          _recomputeAllDownloaded();
        }
      },
    );
    _streamSubscriptions[surah] = sub;
  }

  Future<void> _refreshSurahStatusesSilently() async {
    if (!mounted || surahProgress.length != 114) return;
    final trackerGen = _trackerGeneration;
    final category = selectedCategory;
    final reciter = selectedReciter;

    await Future.wait([
      for (int surah = 1; surah <= 114; surah++)
        if (!activeDownloads.contains(surah) &&
            !downloadManager.isSurahDownloading(category, reciter, surah))
          downloadManager
              .getSurahDownloadProgress(
                category,
                reciter,
                surah,
                QuranMetadata.surahLengthOf(surah),
              )
              .then((progress) {
                if (mounted && _trackerGeneration == trackerGen) {
                  surahProgress[surah]?.value = progress > 0 ? progress : -1.0;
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
    final wasDownloadingAll = isDownloadingAll;
    final runningForCurrent = downloadManager.isBatchDownloading(
      selectedCategory,
      selectedReciter,
    );
    if (isDownloadingAll != runningForCurrent) {
      setState(() {
        isDownloadingAll = runningForCurrent;
        if (!runningForCurrent) {
          activeDownloads.removeWhere(
            (s) =>
                !_activeDownloadTokens.containsKey(s) &&
                !downloadManager.isSurahDownloading(
                  selectedCategory,
                  selectedReciter,
                  s,
                ),
          );
        }
      });
    }
    if (runningForCurrent) {
      final activeSurah = downloadManager.activeBatchSurahFor(
        selectedCategory,
        selectedReciter,
      );
      if (activeSurah != null) {
        _attachActiveSurahStream(
          selectedCategory,
          selectedReciter,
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
    downloadManager = context.read<AudioDownloadManager>();
    recitersForSelectedCategory = AudioDownloadManager
        .reciterCategories[selectedCategory]!
        .keys
        .toList(growable: false);
    selectedReciter = recitersForSelectedCategory.first;
    AudioDownloadManager.batchStateVersion.addListener(_syncBatchDownloadState);
    AudioDownloadManager.localFilesVersion.addListener(_onLocalFilesChanged);
    initializeProgressTrackers();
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
    for (final n in surahProgress.values) {
      n.dispose();
    }
    isAllDownloaded.dispose();
    surahSearchController.dispose();
    surahSearchFocusNode.dispose();
    scrollController.dispose();
    hasSearchQueryNotifier.dispose();
    filteredSurahsNotifier.dispose();
    super.dispose();
  }

  void onSurahSearchChanged(String value) {
    if (value == _surahSearchQuery) return;
    _surahSearchQuery = value;
    if (scrollController.positions.length == 1 &&
        scrollController.offset > 300.0) {
      scrollController.jumpTo(0.0);
    }
    final hasQuery = value.isNotEmpty;
    if (hasSearchQueryNotifier.value != hasQuery) {
      hasSearchQueryNotifier.value = hasQuery;
    }
    filteredSurahsNotifier.value = QuranIndexFilter.filterSurahs(value);
  }

  void clearSurahSearch() {
    surahSearchController.clear();
    onSurahSearchChanged('');
  }

  Future<void> initializeProgressTrackers() async {
    if (!mounted) return;
    final trackerGen = ++_trackerGeneration;
    final category = selectedCategory;
    final reciter = selectedReciter;
    setState(() => isLoadingStatus = true);

    for (final sub in _streamSubscriptions.values) {
      sub.cancel();
    }
    _streamSubscriptions.clear();
    activeDownloads.clear();
    _activeDownloadTokens.clear();

    for (int i = 1; i <= 114; i++) {
      surahProgress[i] ??= ValueNotifier(-1.0);
      surahProgress[i]!.value = -1.0;
    }
    isAllDownloaded.value = false;

    final futures = <Future<void>>[];
    for (int i = 1; i <= 114; i++) {
      final surah = i;
      final numAyahs = QuranMetadata.surahLengthOf(surah);

      if (downloadManager.isSurahDownloading(category, reciter, surah)) {
        activeDownloads.add(surah);
        final prog = downloadManager.getActiveSurahDownloadProgress(
          category,
          reciter,
          surah,
        );
        surahProgress[surah]!.value = prog;
        final stream = downloadManager.getSurahDownloadProgressStream(
          category,
          reciter,
          surah,
        );
        if (stream != null) {
          late final StreamSubscription<double> sub;
          sub = stream.listen(
            (p) {
              if (mounted && _trackerGeneration == trackerGen) {
                surahProgress[surah]?.value = p;
                if (p >= 1.0) {
                  setState(() => activeDownloads.remove(surah));
                  _recomputeAllDownloaded();
                }
              }
            },
            onDone: () async {
              if (identical(_streamSubscriptions[surah], sub)) {
                _streamSubscriptions.remove(surah);
              }
              final progress = await downloadManager.getSurahDownloadProgress(
                category,
                reciter,
                surah,
                numAyahs,
              );
              if (mounted &&
                  _trackerGeneration == trackerGen &&
                  selectedCategory == category &&
                  selectedReciter == reciter &&
                  !_activeDownloadTokens.containsKey(surah)) {
                surahProgress[surah]?.value = progress > 0 ? progress : -1.0;
                setState(() => activeDownloads.remove(surah));
                _recomputeAllDownloaded();
              }
            },
          );
          _streamSubscriptions[surah] = sub;
        }
        continue;
      }

      futures.add(
        downloadManager
            .getSurahDownloadProgress(category, reciter, surah, numAyahs)
            .then((progress) {
              if (progress > 0 && mounted && _trackerGeneration == trackerGen) {
                surahProgress[surah]!.value = progress;
              }
            }),
      );
    }
    await Future.wait(futures);

    if (mounted && _trackerGeneration == trackerGen) {
      _recomputeAllDownloaded();
      isDownloadingAll = downloadManager.isBatchDownloading(category, reciter);
      setState(() => isLoadingStatus = false);
    }
  }

  void onCategoryChanged(String newCategory) {
    final nextReciters = AudioDownloadManager
        .reciterCategories[newCategory]!
        .keys
        .toList(growable: false);
    setState(() {
      selectedCategory = newCategory;
      recitersForSelectedCategory = nextReciters;
      selectedReciter = nextReciters.first;
    });
    initializeProgressTrackers();
  }

  void onReciterChanged(String newReciter) {
    if (selectedReciter == newReciter) return;
    setState(() => selectedReciter = newReciter);
    initializeProgressTrackers();
  }

  Future<bool> downloadSurah(int surah) async {
    if (activeDownloads.contains(surah)) return true;

    final category = selectedCategory;
    final reciter = selectedReciter;
    final trackerGen = _trackerGeneration;
    final token = ++_nextDownloadToken;
    _activeDownloadTokens[surah] = token;

    if (mounted) {
      setState(() => activeDownloads.add(surah));
    } else {
      activeDownloads.add(surah);
    }

    final notifier = surahProgress[surah]!;
    if (notifier.value < 0) {
      notifier.value = 0.0;
    }

    final numAyahs = QuranMetadata.surahLengthOf(surah);
    bool isSuccess = false;

    bool isCurrentViewToken() =>
        _trackerGeneration == trackerGen &&
        selectedCategory == category &&
        selectedReciter == reciter &&
        _activeDownloadTokens[surah] == token;

    _streamSubscriptions[surah]?.cancel();
    _streamSubscriptions.remove(surah);
    final stream = downloadManager.getSurahDownloadProgressStream(
      category,
      reciter,
      surah,
    );
    StreamSubscription<double>? localSub;
    if (stream != null) {
      localSub = stream.listen(
        (p) {
          if (mounted && isCurrentViewToken()) {
            notifier.value = p;
            if (p >= 1.0) {
              setState(() => activeDownloads.remove(surah));
            }
          }
        },
        onDone: () {
          if (identical(_streamSubscriptions[surah], localSub)) {
            _streamSubscriptions.remove(surah);
          }
        },
      );
      _streamSubscriptions[surah] = localSub;
    }

    final audioBloc = context.read<AudioBloc>();
    final rootMessenger = ScaffoldMessenger.maybeOf(context);
    final l10n = AppLocalizations.of(context)!;
    final langCode = Localizations.localeOf(context).languageCode;
    final surahName = QuranMetadata.getSurahNameForLocale(langCode, surah);

    try {
      await downloadManager.downloadSurah(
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
          buildBackgroundDownloadSuccessSnackBar(
            l10n.audioDownloadSuccess(surahName),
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
      final actualProgress = await downloadManager.getSurahDownloadProgress(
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
      if (localSub != null) {
        localSub.cancel();
        if (identical(_streamSubscriptions[surah], localSub)) {
          _streamSubscriptions.remove(surah);
        }
      }
      final ownsToken = _activeDownloadTokens[surah] == token;
      if (ownsToken) {
        _activeDownloadTokens.remove(surah);
      }
      if (ownsToken &&
          selectedCategory == category &&
          selectedReciter == reciter) {
        if (mounted) {
          setState(() => activeDownloads.remove(surah));
        } else {
          activeDownloads.remove(surah);
        }
      }
    }
    return isSuccess;
  }

  void cancelSurahDownload(int surah) {
    _activeDownloadTokens.remove(surah);
    downloadManager.cancelSurahDownload(
      selectedCategory,
      selectedReciter,
      surah,
    );
    _streamSubscriptions[surah]?.cancel();
    _streamSubscriptions.remove(surah);
    activeDownloads.remove(surah);
    if (mounted) setState(() {});
  }

  Future<void> downloadAll() async {
    final l10n = AppLocalizations.of(context)!;
    if (isDownloadingAll ||
        downloadManager.isBatchDownloading(selectedCategory, selectedReciter)) {
      downloadManager.cancelBatchDownload();
      if (mounted) {
        setState(() {
          isDownloadingAll = false;
          activeDownloads.removeWhere(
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
    if (isAllDownloaded.value) return;
    if (downloadManager.isAnyBatchDownloading) {
      downloadManager.cancelBatchDownload();
    }

    if (mounted) {
      setState(() => isDownloadingAll = true);
      AppSnackBar.show(
        context,
        message: l10n.audioDownloadStartingAll,
        icon: Icons.downloading_rounded,
      );
    }

    final trackerGen = _trackerGeneration;
    final category = selectedCategory;
    final reciter = selectedReciter;
    final audioBloc = context.read<AudioBloc>();
    final rootMessenger = ScaffoldMessenger.maybeOf(context);

    bool isMatchingBatchTarget() =>
        mounted &&
        _trackerGeneration == trackerGen &&
        selectedCategory == category &&
        selectedReciter == reciter;

    await downloadManager.startBatchDownload(
      category,
      reciter,
      onSurahProgress: (surah, p) {
        if (isMatchingBatchTarget()) {
          final prev = surahProgress[surah]?.value ?? -1.0;
          surahProgress[surah]?.value = p;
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
            if (activeDownloads.contains(surah)) {
              setState(() => activeDownloads.remove(surah));
            }
            _recomputeAllDownloaded();
          } else if (!activeDownloads.contains(surah)) {
            setState(() => activeDownloads.add(surah));
          }
        }
      },
      onCompleted: (success, failedCount) {
        if (isMatchingBatchTarget()) {
          setState(() {
            isDownloadingAll = false;
            activeDownloads.removeWhere(
              (s) =>
                  !_activeDownloadTokens.containsKey(s) &&
                  !downloadManager.isSurahDownloading(category, reciter, s),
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

  Future<void> deleteSurah(int surah) async {
    context.read<AudioBloc>().add(
      SurahDeletedEvent(
        surahNumber: surah,
        category: selectedCategory,
        reciterKey: selectedReciter,
      ),
    );

    final numAyahs = QuranMetadata.surahLengthOf(surah);
    await downloadManager.deleteSurah(
      selectedCategory,
      selectedReciter,
      surah,
      numAyahs,
    );

    if (mounted) {
      surahProgress[surah]?.value = -1.0;
      _recomputeAllDownloaded();
      HapticFeedback.lightImpact();
    }
  }
}
