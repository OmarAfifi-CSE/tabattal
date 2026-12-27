import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:scrollable_positioned_list/scrollable_positioned_list.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../../../core/constants/quran_constants.dart';
import '../../../../../../core/utils/arabic_text_utils.dart';
import '../../../../../../l10n/app_localizations.dart';
import '../../../../../quran_audio/presentation/bloc/audio_bloc.dart';
import '../../../../../quran_audio/presentation/bloc/audio_state.dart';
import '../../../../data/datasources/quran_local_data_source.dart';
import '../../../../domain/repositories/quran_repository.dart';

/// Data model for a single verse entry in the Translation reader views.
class VerseTranslationItem {
  final String verseKey;
  final String textUthmani;
  final String translationText;
  final int surah;
  final int ayah;
  final int page;
  final int verseId;

  VerseTranslationItem({
    required this.verseKey,
    required this.textUthmani,
    required this.translationText,
    required this.surah,
    required this.ayah,
    required this.page,
  }) : verseId = surah * 1000 + ayah;
}

/// Shared state & pagination/switching logic for Translation views across
/// Mobile, Tablet, Desktop, and Web. Platform widgets keep their own `build()`
/// trees untouched.
mixin QuranTranslationLogicMixin<T extends StatefulWidget> on State<T> {
  int get initialPageNumber;

  late final QuranRepository _repository;
  late final QuranLocalDataSource _localDS;

  bool isLoadingInitial = true;
  bool isLoadingMore = false;
  final List<VerseTranslationItem> translationList = [];
  int _currentSurahId = 1;
  int? translationResourceId;
  int initialScrollIndex = 0;

  String? _initialVerseKey;
  int _loadGen = 0;

  final ItemScrollController itemScrollController = ItemScrollController();
  final ItemPositionsListener itemPositionsListener =
      ItemPositionsListener.create();

  late String _noTranslationText;
  bool _initialLoadStarted = false;

  @override
  void initState() {
    super.initState();
    _repository = context.read<QuranRepository>();
    _localDS = context.read<QuranLocalDataSource>();
    itemPositionsListener.itemPositions.addListener(_onScroll);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _noTranslationText = AppLocalizations.of(context)!.noLocalTranslation;
    if (translationResourceId == null && !_initialLoadStarted) {
      _initialLoadStarted = true;
      final lang = Localizations.localeOf(context).languageCode;
      _loadInitialTranslation(lang);
    }
  }

  Future<void> _loadInitialTranslation(String lang) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.get('${QuranConstants.preferredTranslationIdKey}_$lang');
    final saved = raw is int ? raw : null;
    translationResourceId =
        saved ?? QuranConstants.defaultTranslationIdForLocale(lang);
    if (mounted) {
      await _initData();
    }
  }

  Future<void> switchTranslation(int newId) async {
    if (translationResourceId == newId || isLoadingInitial) return;

    final loadGen = ++_loadGen;
    String? currentVerseKey;
    final positions = itemPositionsListener.itemPositions.value;
    if (positions.isNotEmpty) {
      final minIndex = positions
          .map((p) => p.index)
          .reduce((a, b) => a < b ? a : b);
      if (minIndex >= 0 && minIndex < translationList.length) {
        currentVerseKey = translationList[minIndex].verseKey;
      }
    }

    final targetSurah =
        int.tryParse(currentVerseKey?.split(':').first ?? '') ??
        _currentSurahId;

    setState(() {
      translationResourceId = newId;
      _currentSurahId = targetSurah;
      initialScrollIndex = 0;
      isLoadingInitial = true;
      isLoadingMore = false;
      translationList.clear();
    });

    final lang = Localizations.localeOf(context).languageCode;
    final prefs = await SharedPreferences.getInstance();
    if (!mounted || _loadGen != loadGen) return;
    await prefs.setInt(
      '${QuranConstants.preferredTranslationIdKey}_$lang',
      newId,
    );
    if (!mounted || _loadGen != loadGen) return;

    await _loadSurahData(targetSurah, expectedLoadGen: loadGen);
    if (!mounted || _loadGen != loadGen) return;

    if (currentVerseKey != null) {
      final index = translationList.indexWhere(
        (e) => e.verseKey == currentVerseKey,
      );
      if (index != -1) {
        initialScrollIndex = index;
      }
    }

    setState(() => isLoadingInitial = false);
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
      if (maxIndex >= translationList.length - 8 &&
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
        final index = translationList.indexWhere(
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
          final index = translationList.indexWhere(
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
    final versesResult = await _repository.getVersesBySurah(surahId);
    if (!mounted || (expectedLoadGen != null && expectedLoadGen != _loadGen)) {
      return;
    }
    await versesResult.fold((f) async => null, (verses) async {
      final effectiveId =
          translationResourceId ?? QuranConstants.defaultTranslationId;
      final translationRows = await _localDS.getTranslationsBySurah(
        surahId,
        effectiveId,
      );
      if (!mounted ||
          (expectedLoadGen != null && expectedLoadGen != _loadGen)) {
        return;
      }

      final Map<String, String> translationMap = {
        for (final row in translationRows)
          row['verse_key'] as String: _cleanHtml(row['text'] as String),
      };

      final newItems = verses
          .map(
            (verse) => VerseTranslationItem(
              verseKey: verse.verseKey,
              textUthmani: verse.textUthmani,
              translationText:
                  translationMap[verse.verseKey] ?? _noTranslationText,
              surah: verse.surah,
              ayah: verse.ayah,
              page: verse.page,
            ),
          )
          .toList();

      if (mounted && (expectedLoadGen == null || expectedLoadGen == _loadGen)) {
        setState(() {
          translationList.addAll(newItems);
        });
      }
    });
  }

  void scrollToPlayingVerse(int playingVerseId) {
    final index = translationList.indexWhere(
      (e) => e.verseId == playingVerseId,
    );
    if (index != -1 && itemScrollController.isAttached) {
      itemScrollController.scrollTo(
        index: index,
        duration: const Duration(milliseconds: 400),
        curve: Curves.easeInOut,
        alignment: 0.02,
      );
    }
  }
}
