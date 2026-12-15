import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:scrollable_positioned_list/scrollable_positioned_list.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../../../core/error/failures.dart';
import '../../../../../../core/utils/arabic_text_utils.dart';
import '../../../../../../l10n/app_localizations.dart';
import '../../../../../quran_audio/presentation/bloc/audio_bloc.dart';
import '../../../../../quran_audio/presentation/bloc/audio_state.dart';
import '../../../../data/datasources/quran_local_data_source.dart';
import '../../../../domain/entities/download_state.dart';
import '../../../../domain/repositories/quran_repository.dart';
import '../../shared/tafsir_selector_menu.dart';

/// Data model for a single verse entry in the Full Tafsir reader views.
class VerseTafsirItem {
  final String verseKey;
  final String textUthmani;
  final String tafsirText;
  final int surah;
  final int ayah;
  final int page;
  final int verseId;
  final String? groupVerseRange;
  final bool isGroupContinuation;

  VerseTafsirItem({
    required this.verseKey,
    required this.textUthmani,
    required this.tafsirText,
    required this.surah,
    required this.ayah,
    required this.page,
    this.groupVerseRange,
    this.isGroupContinuation = false,
  }) : verseId = surah * 1000 + ayah;
}

/// Shared state & pagination/download logic for Full Tafsir views across
/// Mobile, Tablet, Desktop, and Web. Platform widgets keep their own `build()`
/// trees untouched.
mixin QuranFullTafsirLogicMixin<T extends StatefulWidget> on State<T> {
  int get initialPageNumber;

  late final QuranRepository _repository;
  late final QuranLocalDataSource _localDS;

  bool isLoadingInitial = true;
  bool isLoadingMore = false;
  final List<VerseTafsirItem> tafsirList = [];
  int _currentSurahId = 1;
  int tafsirResourceId = 16; // Default: Al-Muyassar
  int initialScrollIndex = 0;

  bool isDownloading = false;
  int? downloadingResourceId;
  double downloadProgress = 0.0;
  String? downloadError;
  int _downloadGen = 0;
  int _loadGen = 0;

  // Track which verseKey the user started from, so we can return to it when popping
  String? _initialVerseKey;

  final ItemScrollController itemScrollController = ItemScrollController();
  final ItemPositionsListener itemPositionsListener =
      ItemPositionsListener.create();

  final Set<int> downloadedTafsirs = Set.from(TafsirOption.cachedDownloadedIds);

  late String _noTafsirText;

  @override
  void initState() {
    super.initState();
    _repository = context.read<QuranRepository>();
    _localDS = context.read<QuranLocalDataSource>();
    _loadPreferences();

    // Infinite scroll: load next surah when near end
    itemPositionsListener.itemPositions.addListener(_onScroll);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _noTafsirText = AppLocalizations.of(context)!.noTafsirAvailable;
  }

  Future<void> _checkDownloadedTafsirs() async {
    const toCheck = [14, 91, 15, 90, 93, 94, 169, 168, 817];
    final results = await Future.wait(
      toCheck.map((id) async {
        final progressResult = await _repository.getTafsirDownloadProgress(id);
        return progressResult.fold(
          (f) => null,
          (progress) => progress >= 0.995 ? id : null,
        );
      }),
    );
    if (mounted) {
      final downloaded = results.whereType<int>();
      if (downloaded.isNotEmpty) {
        TafsirOption.registerDownloadedIds(downloaded);
        setState(() {
          downloadedTafsirs.addAll(downloaded);
        });
      }
    }
  }

  Future<void> _loadPreferences() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;

    final langCode = Localizations.localeOf(context).languageCode;
    final isEn = langCode == 'en';
    final int? localeSpecificId = prefs.getInt('tafsir_id_$langCode');
    final savedId = localeSpecificId ?? prefs.getInt('tafsir_id');
    int effectiveId;

    if (isEn) {
      if (localeSpecificId == null ||
          savedId == null ||
          ![169, 168, 817].contains(savedId)) {
        effectiveId = 169;
        await prefs.setInt('tafsir_id', 169);
        await prefs.setInt('tafsir_id_en', 169);
      } else {
        effectiveId = savedId;
      }
    } else if (langCode == 'id') {
      const allowedIdTafsirs = [16, 14, 91, 15, 90, 93, 94, 169, 168, 817];
      if (localeSpecificId == null ||
          savedId == null ||
          !allowedIdTafsirs.contains(savedId)) {
        effectiveId = 16;
        await prefs.setInt('tafsir_id', 16);
        await prefs.setInt('tafsir_id_id', 16);
      } else {
        effectiveId = savedId;
      }
    } else {
      if (localeSpecificId == null ||
          savedId == null ||
          [169, 168, 817, 33].contains(savedId)) {
        effectiveId = 16;
        await prefs.setInt('tafsir_id', 16);
        await prefs.setInt('tafsir_id_$langCode', 16);
      } else {
        effectiveId = savedId;
      }
    }

    if (mounted) {
      setState(() {
        tafsirResourceId = effectiveId;
      });
    }

    await _checkDownloadedTafsirs();
    if (!mounted) return;

    if (!downloadedTafsirs.contains(effectiveId)) {
      if (mounted) {
        setState(() {
          isLoadingInitial = false;
        });
      }
      startDownload(effectiveId);
    } else {
      _initData();
    }
  }

  @override
  void dispose() {
    itemPositionsListener.itemPositions.removeListener(_onScroll);
    super.dispose();
  }

  void _onScroll() {
    final positions = itemPositionsListener.itemPositions.value;
    if (positions.isNotEmpty) {
      final maxIndex = positions
          .map((p) => p.index)
          .reduce((a, b) => a > b ? a : b);
      if (maxIndex >= tafsirList.length - 8 &&
          !isLoadingMore &&
          _currentSurahId < 114) {
        _loadNextSurah();
      }
    }
  }

  Future<void> _initData() async {
    final loadGen = ++_loadGen;
    final audioState = context.read<AudioBloc>().state;
    int? playingVerseId;
    if (audioState is AudioPlaying) playingVerseId = audioState.currentVerseId;
    if (audioState is AudioPaused) playingVerseId = audioState.currentVerseId;

    if (playingVerseId != null) {
      final surah = playingVerseId ~/ 1000;
      final ayah = playingVerseId % 1000;
      _currentSurahId = surah;
      _initialVerseKey = '$surah:$ayah';

      await _loadSurahData(_currentSurahId, expectedLoadGen: loadGen);
      if (!mounted || _loadGen != loadGen) return;

      if (_initialVerseKey != null) {
        final index = tafsirList.indexWhere(
          (e) => e.verseKey == _initialVerseKey,
        );
        if (index != -1) {
          initialScrollIndex = index;
        }
      }

      setState(() => isLoadingInitial = false);
      return;
    }

    final linesResult = await _repository.getLinesByPage(initialPageNumber);
    if (!mounted || _loadGen != loadGen) return;
    await linesResult.fold(
      (f) async {
        if (mounted && _loadGen == loadGen) {
          setState(() => isLoadingInitial = false);
        }
      },
      (lines) async {
        if (lines.isNotEmpty && lines.first.words.isNotEmpty) {
          final firstVerseKey = lines.first.words.first.verseKey;
          final parts = firstVerseKey.split(':');
          _currentSurahId = int.tryParse(parts[0]) ?? 1;
          _initialVerseKey = firstVerseKey;
        }

        await _loadSurahData(_currentSurahId, expectedLoadGen: loadGen);
        if (!mounted || _loadGen != loadGen) return;

        if (_initialVerseKey != null) {
          final index = tafsirList.indexWhere(
            (e) => e.verseKey == _initialVerseKey,
          );
          if (index != -1) {
            initialScrollIndex = index;
          }
        }

        setState(() => isLoadingInitial = false);
      },
    );
  }

  Future<void> _loadNextSurah() async {
    if (_currentSurahId >= 114 || isLoadingMore) return;
    final loadGen = _loadGen;
    setState(() => isLoadingMore = true);
    final nextSurah = _currentSurahId + 1;
    _currentSurahId = nextSurah;
    await _loadSurahData(nextSurah, expectedLoadGen: loadGen);
    if (!mounted || _loadGen != loadGen) return;
    setState(() => isLoadingMore = false);
  }

  String _cleanHtml(String text) {
    return ArabicTextUtils.cleanTafsirOrHtml(text);
  }

  Future<void> _loadSurahData(int surahId, {int? expectedLoadGen}) async {
    final resourceId = tafsirResourceId;
    final versesResult = await _repository.getVersesBySurah(surahId);
    if (!mounted || (expectedLoadGen != null && expectedLoadGen != _loadGen)) {
      return;
    }
    await versesResult.fold((f) async => null, (verses) async {
      final tafsirRows = await _localDS.getTafsirsBySurah(surahId, resourceId);
      if (!mounted ||
          (expectedLoadGen != null && expectedLoadGen != _loadGen)) {
        return;
      }
      final Map<String, String> tafsirMap = {
        for (final row in tafsirRows)
          if ((row['text'] as String?)?.trim().isNotEmpty == true)
            row['verse_key'] as String: _cleanHtml(row['text'] as String),
      };

      final directAyahs =
          verses
              .where((v) => tafsirMap.containsKey(v.verseKey))
              .map((v) => v.ayah)
              .toList()
            ..sort();

      final List<VerseTafsirItem> newItems = [];

      for (final verse in verses) {
        final rootAyah = directAyahs.lastWhere(
          (a) => a <= verse.ayah,
          orElse: () => verse.ayah,
        );

        final nextRootIndex = directAyahs.indexWhere((a) => a > rootAyah);
        final endAyah = nextRootIndex != -1
            ? directAyahs[nextRootIndex] - 1
            : (verses.isNotEmpty ? verses.last.ayah : rootAyah);

        final hasRoot =
            directAyahs.isNotEmpty &&
            tafsirMap.containsKey('$surahId:$rootAyah');
        String? groupRange;
        bool isContinuation = false;
        if (hasRoot && endAyah > rootAyah) {
          groupRange = '$rootAyah - $endAyah';
          isContinuation = verse.ayah > rootAyah;
        }

        final resolvedText = tafsirMap['$surahId:$rootAyah'] ?? _noTafsirText;

        newItems.add(
          VerseTafsirItem(
            verseKey: verse.verseKey,
            textUthmani: verse.textUthmani,
            tafsirText: resolvedText,
            surah: verse.surah,
            ayah: verse.ayah,
            page: verse.page,
            groupVerseRange: groupRange,
            isGroupContinuation: isContinuation,
          ),
        );
      }

      if (mounted && (expectedLoadGen == null || expectedLoadGen == _loadGen)) {
        setState(() {
          tafsirList.addAll(newItems);
        });
      }
    });
  }

  /// Auto-scroll to the item matching the currently playing verse.
  void scrollToPlayingVerse(int playingVerseId) {
    final index = tafsirList.indexWhere((e) => e.verseId == playingVerseId);
    if (index != -1 && itemScrollController.isAttached) {
      itemScrollController.scrollTo(
        index: index,
        duration: const Duration(milliseconds: 400),
        curve: Curves.easeInOut,
        alignment: 0.02,
      );
    }
  }

  /// Change tafsir source and reload data at the current visible position.
  Future<void> changeTafsir(int resourceId) async {
    if (tafsirResourceId == resourceId && tafsirList.isNotEmpty) {
      if (isDownloading ||
          downloadError != null ||
          downloadingResourceId != null) {
        setState(() {
          _downloadGen++;
          isDownloading = false;
          downloadProgress = 0.0;
          downloadError = null;
          downloadingResourceId = null;
        });
      }
      return;
    }

    if (!downloadedTafsirs.contains(resourceId)) {
      startDownload(resourceId);
      return;
    }

    final loadGen = ++_loadGen;
    _downloadGen++;
    if (isDownloading ||
        downloadError != null ||
        downloadingResourceId != null) {
      setState(() {
        isDownloading = false;
        downloadProgress = 0.0;
        downloadError = null;
        downloadingResourceId = null;
      });
    }

    final langCode = Localizations.localeOf(context).languageCode;
    final prefs = await SharedPreferences.getInstance();
    if (!mounted || _loadGen != loadGen) return;
    await prefs.setInt('tafsir_id', resourceId);
    await prefs.setInt('tafsir_id_$langCode', resourceId);
    if (!mounted || _loadGen != loadGen) return;

    // Remember which verse is currently at the top of the visible area
    String? currentVerseKey;
    final positions = itemPositionsListener.itemPositions.value;
    if (positions.isNotEmpty) {
      final minIndex = positions
          .map((p) => p.index)
          .reduce((a, b) => a < b ? a : b);
      if (minIndex < tafsirList.length) {
        currentVerseKey = tafsirList[minIndex].verseKey;
      }
    }
    currentVerseKey ??= _initialVerseKey;

    final targetSurah =
        int.tryParse(currentVerseKey?.split(':').first ?? '1') ?? 1;

    setState(() {
      tafsirResourceId = resourceId;
      tafsirList.clear();
      _currentSurahId = targetSurah;
      initialScrollIndex = 0;
      isLoadingMore = false;
      isLoadingInitial = true;
      isDownloading = false;
      downloadProgress = 0.0;
      downloadError = null;
      downloadingResourceId = null;
    });

    await _loadSurahData(targetSurah, expectedLoadGen: loadGen);
    if (!mounted || _loadGen != loadGen) return;

    setState(() => isLoadingInitial = false);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _loadGen != loadGen) return;
      if (currentVerseKey != null) {
        final index = tafsirList.indexWhere(
          (e) => e.verseKey == currentVerseKey,
        );
        if (index != -1 && itemScrollController.isAttached) {
          itemScrollController.jumpTo(index: index, alignment: 0.0);
        }
      }
    });
  }

  Future<void> startDownload(int resourceId) async {
    final l10n = AppLocalizations.of(context)!;
    final gen = ++_downloadGen;
    setState(() {
      isDownloading = true;
      downloadingResourceId = resourceId;
      downloadProgress = 0.0;
      downloadError = null;
    });

    try {
      await for (final state in _repository.downloadTafsir(resourceId)) {
        if (!mounted || _downloadGen != gen) return;
        switch (state) {
          case Progressing(:final progress):
            setState(() {
              downloadProgress = progress;
            });
          case Completed():
            TafsirOption.registerDownloadedIds([resourceId]);
            setState(() {
              isDownloading = false;
              downloadingResourceId = null;
              downloadedTafsirs.add(resourceId);
            });
            if (tafsirList.isEmpty) {
              tafsirResourceId = resourceId;
              _initData();
            } else {
              changeTafsir(resourceId);
            }
            return;
          case Failed(:final failure):
            setState(() {
              isDownloading = false;
              if (failure is NetworkFailure) {
                downloadError = l10n.downloadFailedInternet;
              } else {
                downloadError = l10n.downloadFailedServer;
              }
            });
            return;
        }
      }
    } catch (e) {
      if (mounted && _downloadGen == gen) {
        setState(() {
          isDownloading = false;
          downloadError = l10n.downloadFailedInternet;
        });
      }
    }
  }
}
