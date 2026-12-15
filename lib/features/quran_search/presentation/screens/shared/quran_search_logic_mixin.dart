import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../core/constants/quran_metadata.dart';
import '../../../../../core/constants/quran_topics.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/utils/arabic_text_utils.dart';
import '../../../../quran_reader/domain/repositories/quran_repository.dart';
import '../../../data/models/search_verse_model.dart';

/// Shared state, debounced query execution, topic filtering, surah matching,
/// and Uthmani result highlighting logic for Quran Search screens across
/// Mobile, Tablet, Desktop, and Web. Platform widgets keep their own `build()`
/// trees untouched.
mixin QuranSearchLogicMixin<T extends StatefulWidget> on State<T> {
  final TextEditingController searchController = TextEditingController();
  late final QuranRepository _repository;

  Timer? _debounce;
  bool isLoading = false;
  List<SearchVerseModel> results = [];
  bool isNumericSearch = false;
  int _searchGeneration = 0;

  QuranTopic? selectedTopic;
  QuranSubTopic? selectedSubTopic;

  Map<int, int> surahPageMap = {};
  bool surahMapLoaded = false;

  static const List<int> juzStartPages = [
    1,
    22,
    42,
    62,
    82,
    102,
    122,
    142,
    162,
    182,
    202,
    222,
    242,
    262,
    282,
    302,
    322,
    342,
    362,
    382,
    402,
    422,
    442,
    462,
    482,
    502,
    522,
    542,
    562,
    582,
  ];

  @override
  void initState() {
    super.initState();
    _repository = context.read<QuranRepository>();
    surahPageMap = {
      for (int i = 1; i <= 114; i++) i: QuranMetadata.getStartPageForSurah(i),
    };
    surahMapLoaded = true;
  }

  @override
  void dispose() {
    searchController.dispose();
    _debounce?.cancel();
    super.dispose();
  }

  void onSearchChanged(String query) {
    if (selectedTopic != null) {
      setState(() {
        selectedTopic = null;
        selectedSubTopic = null;
      });
    }
    if (_debounce?.isActive ?? false) _debounce!.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () {
      _performSearch(query.trim());
    });
  }

  Future<void> selectTopic(QuranTopic topic) async {
    final generation = ++_searchGeneration;
    setState(() {
      selectedTopic = topic;
      selectedSubTopic = null;
      isLoading = true;
    });

    List<VerseRange> ranges = [];
    if (topic.subTopics != null && topic.subTopics!.isNotEmpty) {
      for (final sub in topic.subTopics!) {
        ranges.addAll(sub.verseRanges);
      }
    } else {
      ranges = topic.verseRanges;
    }

    final res = await _repository.getVersesByRanges(ranges);
    if (!mounted || generation != _searchGeneration) return;
    res.fold(
      (f) {
        setState(() {
          isLoading = false;
          results = [];
        });
      },
      (fetchedResults) {
        setState(() {
          isLoading = false;
          isNumericSearch = false;
          results = fetchedResults;
        });
      },
    );
  }

  Future<void> selectSubTopic(QuranSubTopic? subTopic) async {
    if (selectedTopic == null) return;
    final generation = ++_searchGeneration;
    setState(() {
      selectedSubTopic = subTopic;
      isLoading = true;
    });

    List<VerseRange> ranges = [];
    if (subTopic != null) {
      ranges = subTopic.verseRanges;
    } else if (selectedTopic!.subTopics != null) {
      for (final sub in selectedTopic!.subTopics!) {
        ranges.addAll(sub.verseRanges);
      }
    } else {
      ranges = selectedTopic!.verseRanges;
    }

    final res = await _repository.getVersesByRanges(ranges);
    if (!mounted || generation != _searchGeneration) return;
    res.fold(
      (f) {
        setState(() {
          isLoading = false;
          results = [];
        });
      },
      (fetchedResults) {
        setState(() {
          isLoading = false;
          isNumericSearch = false;
          results = fetchedResults;
        });
      },
    );
  }

  void clearSelectedTopic() {
    _searchGeneration++;
    setState(() {
      selectedTopic = null;
      selectedSubTopic = null;
      results = [];
    });
    if (searchController.text.isNotEmpty) {
      onSearchChanged(searchController.text);
    }
  }

  Future<void> _performSearch(String query) async {
    final generation = ++_searchGeneration;
    if (query.isEmpty) {
      setState(() {
        results = [];
        isNumericSearch = false;
        isLoading = false;
      });
      return;
    }

    setState(() => isLoading = true);

    final normalizedQuery = normalizeArabicNumbers(query.trim());

    if (int.tryParse(normalizedQuery) != null) {
      setState(() {
        isNumericSearch = true;
        results = [];
        isLoading = false;
      });
      return;
    }

    final searchResult = await _repository.searchQuran(normalizedQuery);
    if (!mounted || generation != _searchGeneration) return;
    searchResult.fold(
      (f) {
        setState(() {
          isLoading = false;
          results = [];
        });
      },
      (fetchedResults) {
        setState(() {
          isNumericSearch = false;
          results = fetchedResults;
          isLoading = false;
        });
      },
    );
  }

  void navigateToPage(int pageNumber, {String? verseKey}) {
    Navigator.pop(context, {'page': pageNumber, 'verseKey': verseKey});
  }

  static final _surahPrefixRegex = RegExp(
    r'^(سورة|سوره|surah)\s*',
    caseSensitive: false,
  );
  static final _delimiterRegex = RegExp(r'[,،|]+');
  static final _whitespaceRegex = RegExp(r'\s+');
  static final _nonAlphaNumeric = RegExp(r'[^a-z0-9]');

  String normalizeArabicNumbers(String input) =>
      normalizeArabicDigitsStatic(input);

  static String normalizeArabicDigitsStatic(String input) {
    const arabicNumbers = '٠١٢٣٤٥٦٧٨٩';
    const englishNumbers = '0123456789';
    String result = input;
    for (int i = 0; i < arabicNumbers.length; i++) {
      result = result.replaceAll(arabicNumbers[i], englishNumbers[i]);
    }
    return result;
  }

  static String _smartNormalize(String text) {
    return ArabicTextUtils.normalizeForQuranSearch(
      normalizeArabicDigitsStatic(text),
    );
  }

  static final List<({int surahNum, String normArabic, String normEnglish})>
  _normalizedSurahCache = [
    for (int i = 1; i <= 114; i++)
      (
        surahNum: i,
        normArabic: _smartNormalize(QuranMetadata.getSurahName(i)),
        normEnglish: QuranMetadata.getSurahNameEnglish(i)
            .toLowerCase()
            .replaceAll(_nonAlphaNumeric, ''),
      ),
  ];

  List<int> getMatchingSurahs(String rawQuery) {
    final queryText = rawQuery.trim();
    if (queryText.isEmpty) return [];

    final cleaned = queryText.replaceAll(_surahPrefixRegex, '');
    if (cleaned.isEmpty) return [];

    final normQuery = _smartNormalize(cleaned);
    if (normQuery.isEmpty) return [];

    final exactMatches = <int>[];
    final partialMatches = <int>[];
    final normQueryLower = normQuery.toLowerCase();

    for (final s in _normalizedSurahCache) {
      if (s.normArabic == normQuery || s.normEnglish == normQueryLower) {
        exactMatches.add(s.surahNum);
      } else if (s.normArabic.contains(normQuery) ||
          s.normEnglish.contains(normQueryLower)) {
        partialMatches.add(s.surahNum);
      }
    }

    return [...exactMatches, ...partialMatches];
  }

  List<TextSpan> getHighlightedUthmani(
    String textClean,
    String textUthmani,
    String query,
  ) {
    if (query.isEmpty) return [TextSpan(text: textUthmani)];

    String cleanedQuery = query.trim().replaceAll(_surahPrefixRegex, '');
    if (cleanedQuery.isEmpty) cleanedQuery = query.trim();

    final rawTerms = cleanedQuery.split(_delimiterRegex);
    final queryWords = <String>[];
    for (final term in rawTerms) {
      final normPhrase = _smartNormalize(term);
      for (final w in normPhrase.split(_whitespaceRegex)) {
        if (w.isNotEmpty) queryWords.add(w);
      }
    }
    if (queryWords.isEmpty) return [TextSpan(text: textUthmani)];

    final cleanWords = textClean.split(' ');
    final uthmaniWords = textUthmani.split(' ');

    final spans = <TextSpan>[];

    for (int i = 0; i < uthmaniWords.length; i++) {
      final cleanW = i < cleanWords.length
          ? ArabicTextUtils.normalizeWordForQuranSearch(cleanWords[i])
          : '';
      bool isMatch = false;

      for (final qw in queryWords) {
        if (ArabicTextUtils.isWordMatchForHighlight(cleanW, qw)) {
          isMatch = true;
          break;
        }
      }

      final wordText = i < uthmaniWords.length - 1
          ? '${uthmaniWords[i]} '
          : uthmaniWords[i];

      if (isMatch) {
        spans.add(
          TextSpan(
            text: wordText,
            style: TextStyle(
              backgroundColor: AppColors.accentGold,
              color: Colors.white,
            ),
          ),
        );
      } else {
        spans.add(TextSpan(text: wordText));
      }
    }

    return spans.isEmpty ? [TextSpan(text: textUthmani)] : spans;
  }
}
