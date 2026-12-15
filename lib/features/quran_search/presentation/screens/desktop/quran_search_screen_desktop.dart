import 'dart:async';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../../core/constants/quran_topics.dart';
import '../../../../../core/constants/quran_metadata.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_text_styles.dart';
import '../../../../../core/utils/arabic_text_utils.dart';
import '../../../../../l10n/app_localizations.dart';
import '../../../../quran_reader/domain/repositories/quran_repository.dart';
import '../../../data/models/search_verse_model.dart';

class QuranSearchScreenDesktop extends StatefulWidget {
  const QuranSearchScreenDesktop({super.key});

  @override
  State<QuranSearchScreenDesktop> createState() =>
      _QuranSearchScreenDesktopState();
}

class _QuranSearchScreenDesktopState extends State<QuranSearchScreenDesktop> {
  final TextEditingController _searchController = TextEditingController();
  late final QuranRepository _repository;

  Timer? _debounce;
  bool _isLoading = false;
  List<SearchVerseModel> _results = [];
  bool _isNumericSearch = false;
  int _searchGeneration = 0;

  QuranTopic? _selectedTopic;
  QuranSubTopic? _selectedSubTopic;

  Map<int, int> _surahPageMap = {};
  bool _surahMapLoaded = false;

  static const List<int> _juzStartPages = [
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
    _surahPageMap = {
      for (int i = 1; i <= 114; i++) i: QuranMetadata.getStartPageForSurah(i),
    };
    _surahMapLoaded = true;
  }

  @override
  void dispose() {
    _searchController.dispose();
    _debounce?.cancel();
    super.dispose();
  }

  void _onSearchChanged(String query) {
    if (_selectedTopic != null) {
      setState(() {
        _selectedTopic = null;
        _selectedSubTopic = null;
      });
    }
    if (_debounce?.isActive ?? false) _debounce!.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () {
      _performSearch(query.trim());
    });
  }

  void _selectTopic(QuranTopic topic) async {
    final generation = ++_searchGeneration;
    setState(() {
      _selectedTopic = topic;
      _selectedSubTopic = null;
      _isLoading = true;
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
          _isLoading = false;
          _results = [];
        });
      },
      (results) {
        setState(() {
          _isLoading = false;
          _isNumericSearch = false;
          _results = results;
        });
      },
    );
  }

  void _selectSubTopic(QuranSubTopic? subTopic) async {
    if (_selectedTopic == null) return;
    final generation = ++_searchGeneration;
    setState(() {
      _selectedSubTopic = subTopic;
      _isLoading = true;
    });

    List<VerseRange> ranges = [];
    if (subTopic != null) {
      ranges = subTopic.verseRanges;
    } else if (_selectedTopic!.subTopics != null) {
      for (final sub in _selectedTopic!.subTopics!) {
        ranges.addAll(sub.verseRanges);
      }
    } else {
      ranges = _selectedTopic!.verseRanges;
    }

    final res = await _repository.getVersesByRanges(ranges);
    if (!mounted || generation != _searchGeneration) return;
    res.fold(
      (f) {
        setState(() {
          _isLoading = false;
          _results = [];
        });
      },
      (results) {
        setState(() {
          _isLoading = false;
          _isNumericSearch = false;
          _results = results;
        });
      },
    );
  }

  void _clearSelectedTopic() {
    _searchGeneration++;
    setState(() {
      _selectedTopic = null;
      _selectedSubTopic = null;
      _results = [];
    });
    if (_searchController.text.isNotEmpty) {
      _onSearchChanged(_searchController.text);
    }
  }

  Future<void> _performSearch(String query) async {
    final generation = ++_searchGeneration;
    if (query.isEmpty) {
      setState(() {
        _results = [];
        _isNumericSearch = false;
        _isLoading = false;
      });
      return;
    }

    setState(() => _isLoading = true);

    final normalizedQuery = _normalizeArabicNumbers(query.trim());

    if (int.tryParse(normalizedQuery) != null) {
      setState(() {
        _isNumericSearch = true;
        _results = [];
        _isLoading = false;
      });
      return;
    }

    final searchResult = await _repository.searchQuran(normalizedQuery);
    if (!mounted || generation != _searchGeneration) return;
    searchResult.fold(
      (f) {
        setState(() {
          _isLoading = false;
          _results = [];
        });
      },
      (results) {
        setState(() {
          _isNumericSearch = false;
          _results = results;
          _isLoading = false;
        });
      },
    );
  }

  void _navigateToPage(int pageNumber, {String? verseKey}) {
    Navigator.pop(context, {'page': pageNumber, 'verseKey': verseKey});
  }

  String _normalizeArabicNumbers(String input) {
    const arabicNumbers = '٠١٢٣٤٥٦٧٨٩';
    const englishNumbers = '0123456789';
    String result = input;
    for (int i = 0; i < arabicNumbers.length; i++) {
      result = result.replaceAll(arabicNumbers[i], englishNumbers[i]);
    }
    return result;
  }

  String _smartNormalize(String text) {
    String c = _normalizeArabicNumbers(text);
    c = c.replaceAll(
      RegExp(
        r'[\u0610-\u061A\u064B-\u065F\u0670\u06D6-\u06DC\u06DF-\u06E8\u06EA-\u06ED\u0640]',
      ),
      '',
    );
    c = c.replaceAll('ـ', '');
    c = c.replaceAll(RegExp(r'[اأإآٱى]'), '');
    c = c.replaceAll(RegExp(r'ة'), 'ه');
    c = c.replaceAll(RegExp(r'[ئ]'), 'ي');
    c = c.replaceAll(RegExp(r'ؤ'), 'و');
    return c;
  }

  List<int> _getMatchingSurahs(String rawQuery) {
    final queryText = rawQuery.trim();
    if (queryText.isEmpty) return [];

    String cleaned = queryText.replaceAll(
      RegExp(r'^(سورة|سوره|surah)\s*', caseSensitive: false),
      '',
    );
    if (cleaned.isEmpty) return [];

    final normQuery = _smartNormalize(cleaned);
    if (normQuery.isEmpty) return [];

    final exactMatches = <int>[];
    final partialMatches = <int>[];

    for (int i = 1; i <= 114; i++) {
      final arabicName = QuranMetadata.getSurahName(i);
      final englishName = QuranMetadata.getSurahNameEnglish(i);

      final normArabic = _smartNormalize(arabicName);
      final normEnglish = englishName.toLowerCase().replaceAll(
        RegExp(r'[^a-z0-9]'),
        '',
      );

      if (normArabic == normQuery || normEnglish == normQuery.toLowerCase()) {
        exactMatches.add(i);
      } else if (normArabic.contains(normQuery) ||
          normEnglish.contains(normQuery.toLowerCase())) {
        partialMatches.add(i);
      }
    }

    return [...exactMatches, ...partialMatches];
  }

  List<TextSpan> _getHighlightedUthmani(
    String textClean,
    String textUthmani,
    String query,
  ) {
    if (query.isEmpty) return [TextSpan(text: textUthmani)];

    String cleanedQuery = query.trim().replaceAll(
      RegExp(r'^(سورة|سوره|surah)\s*', caseSensitive: false),
      '',
    );
    if (cleanedQuery.isEmpty) cleanedQuery = query.trim();

    final rawTerms = cleanedQuery.split(RegExp(r'[,،|]+'));
    final queryWords = <String>[];
    for (final term in rawTerms) {
      for (final w in term.trim().split(RegExp(r'\s+'))) {
        final norm = _smartNormalize(w);
        if (norm.isNotEmpty) queryWords.add(norm);
      }
    }
    if (queryWords.isEmpty) return [TextSpan(text: textUthmani)];

    final cleanWords = textClean.split(' ');
    final uthmaniWords = textUthmani.split(' ');

    final spans = <TextSpan>[];

    for (int i = 0; i < uthmaniWords.length; i++) {
      final cleanW = i < cleanWords.length
          ? _smartNormalize(cleanWords[i])
          : '';
      bool isMatch = false;

      for (final qw in queryWords) {
        if (cleanW.contains(qw)) {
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

  @override
  Widget build(BuildContext context) {
    final isAr = Localizations.localeOf(context).languageCode == 'ar';
    final content = Scaffold(
      backgroundColor: AppColors.surfaceCream,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: 1000.w),
            child: Column(
              children: [
                _buildHeader(context),
                SizedBox(height: 10.h),
                Expanded(child: _buildBody()),
              ],
            ),
          ),
        ),
      ),
    );
    return Directionality(
      textDirection: isAr ? TextDirection.rtl : TextDirection.ltr,
      child: GestureDetector(
        onTap: () => FocusScope.of(context).unfocus(),
        behavior: HitTestBehavior.opaque,
        child: content,
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final isAr = Localizations.localeOf(context).languageCode == 'ar';

    final backButton = GestureDetector(
      onTap: () => Navigator.pop(context),
      child: Container(
        padding: EdgeInsets.all(12.r),
        decoration: BoxDecoration(
          color: AppColors.borderLight,
          borderRadius: BorderRadius.circular(14.r),
          border: Border.all(color: AppColors.borderMedium, width: 1.w),
        ),
        child: Icon(
          Icons.arrow_forward_rounded,
          color: AppColors.textPrimary,
          size: 26.sp,
        ),
      ),
    );

    final searchField = Expanded(
      child: Container(
        height: 56.h,
        decoration: BoxDecoration(
          color: AppColors.cardCream,
          borderRadius: BorderRadius.circular(14.r),
          border: Border.all(color: AppColors.borderMedium, width: 1.w),
        ),
        child: Row(
          children: [
            SizedBox(width: 14.w),
            Icon(
              Icons.search_rounded,
              color: AppColors.textPrimary,
              size: 26.sp,
            ),
            SizedBox(width: 10.w),
            Expanded(
              child: TextField(
                controller: _searchController,
                textAlignVertical: TextAlignVertical.center,
                style: TextStyle(fontSize: 18.sp, color: AppColors.textPrimary),
                onChanged: _onSearchChanged,
                textDirection: isAr ? TextDirection.rtl : TextDirection.ltr,
                textAlign: isAr ? TextAlign.right : TextAlign.left,
                autofocus: false,
                decoration: InputDecoration(
                  hintText: l10n.searchHint,
                  hintStyle: TextStyle(
                    color: AppColors.textPrimary.withValues(alpha: 0.38),
                    fontSize: 18.sp,
                  ),
                  border: InputBorder.none,
                  isDense: true,
                  contentPadding: EdgeInsets.symmetric(vertical: 12.h),
                ),
              ),
            ),
          ],
        ),
      ),
    );

    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 16.0.w, vertical: 8.0.h),
      child: Row(
        children: isAr
            ? [backButton, SizedBox(width: 12.w), searchField]
            : [searchField, SizedBox(width: 12.w), backButton],
      ),
    );
  }

  Widget _buildTopicsSection(AppLocalizations l10n) {
    return SingleChildScrollView(
      padding: EdgeInsets.symmetric(horizontal: 20.w, vertical: 20.h),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(height: 16.h),
          Center(
            child: Icon(
              Icons.search_rounded,
              size: 150.r,
              color: AppColors.accentGold.withValues(alpha: 0.5),
            ),
          ),
          SizedBox(height: 14.h),
          Center(
            child: Text(
              l10n.searchByHint,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 20.sp,
                fontWeight: FontWeight.w500,
                height: 1.6.h,
                color: AppColors.textPrimary.withValues(alpha: 0.6),
              ),
            ),
          ),
          SizedBox(height: 32.h),
          Row(
            children: [
              Icon(
                Icons.auto_stories_rounded,
                size: 24.sp,
                color: AppColors.accentGold,
              ),
              SizedBox(width: 8.w),
              Text(
                l10n.topicSectionsTitle,
                style: TextStyle(
                  fontSize: 22.sp,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
            ],
          ),
          SizedBox(height: 20.h),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount:
                  MediaQuery.sizeOf(context).width >
                      MediaQuery.sizeOf(context).height
                  ? 4
                  : 2,
              crossAxisSpacing: 14.w,
              mainAxisSpacing: 14.h,
              mainAxisExtent: 60.h,
            ),
            itemCount: QuranTopics.topics.length,
            itemBuilder: (context, index) {
              final topic = QuranTopics.topics[index];
              final title = topic.getTitle(l10n);
              return GestureDetector(
                onTap: () => _selectTopic(topic),
                child: Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: 14.w,
                    vertical: 10.h,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.cardCream,
                    borderRadius: BorderRadius.circular(14.r),
                    border: Border.all(
                      color: AppColors.accentGold.withValues(alpha: 0.3),
                      width: 1.w,
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        topic.icon,
                        size: 24.sp,
                        color: AppColors.accentGold,
                      ),
                      SizedBox(width: 10.w),
                      Flexible(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            title,
                            maxLines: 1,
                            style: TextStyle(
                              fontSize: 18.sp,
                              fontWeight: FontWeight.w500,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildTopicHeader(AppLocalizations l10n) {
    final topicTitle = _selectedTopic!.getTitle(l10n);
    final langCode = Localizations.localeOf(context).languageCode;

    return Container(
      color: AppColors.cardCream.withValues(alpha: 0.5),
      padding: EdgeInsets.symmetric(horizontal: 20.w, vertical: 12.h),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    _selectedTopic!.icon,
                    size: 24.sp,
                    color: AppColors.accentGold,
                  ),
                  SizedBox(width: 10.w),
                  Text(
                    topicTitle,
                    style: TextStyle(
                      fontSize: 20.sp,
                      fontWeight: FontWeight.w600,
                      color: AppColors.accentGold,
                    ),
                  ),
                ],
              ),
              IconButton(
                icon: Icon(
                  Icons.close_rounded,
                  size: 26.sp,
                  color: AppColors.textPrimary,
                ),
                onPressed: _clearSelectedTopic,
              ),
            ],
          ),
          if (_selectedTopic!.subTopics != null &&
              _selectedTopic!.subTopics!.isNotEmpty) ...[
            SizedBox(height: 10.h),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  GestureDetector(
                    onTap: () => _selectSubTopic(null),
                    child: Container(
                      padding: EdgeInsets.symmetric(
                        horizontal: 16.w,
                        vertical: 10.h,
                      ),
                      margin: EdgeInsets.only(left: 6.w, right: 6.w),
                      decoration: BoxDecoration(
                        color: _selectedSubTopic == null
                            ? AppColors.accentGold
                            : AppColors.cardCream,
                        borderRadius: BorderRadius.circular(20.r),
                        border: Border.all(
                          color: AppColors.accentGold.withValues(alpha: 0.3),
                          width: 1.w,
                        ),
                      ),
                      child: Text(
                        l10n.searchFilterAll,
                        style: TextStyle(
                          fontSize: 15.sp,
                          fontWeight: _selectedSubTopic == null
                              ? FontWeight.w600
                              : FontWeight.w500,
                          color: _selectedSubTopic == null
                              ? Colors.white
                              : AppColors.textPrimary,
                        ),
                      ),
                    ),
                  ),
                  ..._selectedTopic!.subTopics!.map((sub) {
                    final isSelected = _selectedSubTopic?.id == sub.id;
                    return GestureDetector(
                      onTap: () => _selectSubTopic(sub),
                      child: Container(
                        padding: EdgeInsets.symmetric(
                          horizontal: 16.w,
                          vertical: 10.h,
                        ),
                        margin: EdgeInsets.only(left: 6.w, right: 6.w),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? AppColors.accentGold
                              : AppColors.cardCream,
                          borderRadius: BorderRadius.circular(20.r),
                          border: Border.all(
                            color: AppColors.accentGold.withValues(alpha: 0.3),
                            width: 1.w,
                          ),
                        ),
                        child: Text(
                          sub.getNameForLocale(langCode),
                          style: TextStyle(
                            fontSize: 15.sp,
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
                  }),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildBody() {
    final l10n = AppLocalizations.of(context)!;
    final langCode = Localizations.localeOf(context).languageCode;
    final isAr = langCode == 'ar';

    if (_selectedTopic != null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildTopicHeader(l10n),
          if (_isLoading)
            Expanded(
              child: Center(
                child: CupertinoActivityIndicator(
                  color: AppColors.accentGold,
                  radius: 14.r,
                ),
              ),
            )
          else if (_results.isEmpty)
            Expanded(
              child: Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.search_off_rounded,
                      size: 56.r,
                      color: AppColors.textPrimary.withValues(alpha: 0.3),
                    ),
                    SizedBox(height: 12.h),
                    Text(
                      l10n.noResults,
                      style: TextStyle(
                        fontSize: 20.sp,
                        color: AppColors.textPrimary.withValues(alpha: 0.6),
                      ),
                    ),
                  ],
                ),
              ),
            )
          else
            Expanded(
              child: ListView.separated(
                padding: EdgeInsets.all(16.r),
                itemCount: _results.length,
                separatorBuilder: (_, _) =>
                    Divider(color: AppColors.divider, height: 1.h),
                itemBuilder: (context, index) {
                  final verse = _results[index];
                  return GestureDetector(
                    onTap: () =>
                        _navigateToPage(verse.page, verseKey: verse.verseKey),
                    child: Padding(
                      padding: EdgeInsets.symmetric(vertical: 14.0.h),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                l10n.pageListItem(
                                  !isAr
                                      ? verse.page.toString()
                                      : verse.page.toArabicDigits,
                                ),
                                style: TextStyle(
                                  fontSize: 15.sp,
                                  color: AppColors.textPrimary.withValues(
                                    alpha: 0.6,
                                  ),
                                ),
                              ),
                              Text(
                                l10n.surahAndAyah(
                                  !isAr
                                      ? QuranMetadata.getSurahNameForLocale(
                                          langCode,
                                          verse.surah,
                                        )
                                      : QuranMetadata.getSurahName(verse.surah),
                                  !isAr
                                      ? verse.ayah.toString()
                                      : verse.ayah.toArabicDigits,
                                ),
                                style: TextStyle(
                                  fontSize: 17.sp,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.accentGold,
                                ),
                              ),
                            ],
                          ),
                          SizedBox(height: 8.h),
                          RichText(
                            textAlign: TextAlign.right,
                            textDirection: TextDirection.rtl,
                            text: TextSpan(
                              style: AppTextStyles.quranText.copyWith(
                                fontSize: 26.sp,
                                height: 1.6.h,
                                color: AppColors.textPrimary,
                              ),
                              children: [
                                TextSpan(
                                  text:
                                      ArabicTextUtils.removeExtendedUthmaniChars(
                                        verse.textUthmani,
                                      ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
        ],
      );
    }

    if (_searchController.text.trim().isEmpty) {
      return _buildTopicsSection(l10n);
    }

    if (_isLoading) {
      return Center(
        child: CupertinoActivityIndicator(
          color: AppColors.accentGold,
          radius: 14.r,
        ),
      );
    }

    if (_isNumericSearch) {
      return _buildNumericResults();
    }

    final matchingSurahs = _getMatchingSurahs(_searchController.text);

    if (_results.isEmpty && matchingSurahs.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.search_off_rounded,
              size: 56.r,
              color: AppColors.textPrimary.withValues(alpha: 0.3),
            ),
            SizedBox(height: 12.h),
            Text(
              l10n.noResults,
              style: TextStyle(
                fontSize: 20.sp,
                color: AppColors.textPrimary.withValues(alpha: 0.6),
              ),
            ),
          ],
        ),
      );
    }

    final surahCards = matchingSurahs.map((surahNum) {
      final surahName = QuranMetadata.getSurahNameForLocale(langCode, surahNum);
      final surahPage = _surahPageMap[surahNum] ?? 1;
      return _buildActionCard(
        title: l10n.goToSurahTitle(surahName, surahNum, surahPage),
        icon: Icons.menu_book_rounded,
        onTap: () => _navigateToPage(surahPage),
      );
    }).toList();

    final totalCount = surahCards.length + _results.length;

    return ListView.separated(
      padding: EdgeInsets.all(16.r),
      itemCount: totalCount,
      separatorBuilder: (_, _) =>
          Divider(color: AppColors.divider, height: 1.h),
      itemBuilder: (context, index) {
        if (index < surahCards.length) {
          return surahCards[index];
        }

        final verse = _results[index - surahCards.length];
        return GestureDetector(
          onTap: () => _navigateToPage(verse.page, verseKey: verse.verseKey),
          child: Padding(
            padding: EdgeInsets.symmetric(vertical: 14.0.h),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      l10n.pageListItem(
                        !isAr
                            ? verse.page.toString()
                            : verse.page.toArabicDigits,
                      ),
                      style: TextStyle(
                        fontSize: 15.sp,
                        color: AppColors.textPrimary.withValues(alpha: 0.6),
                      ),
                    ),
                    Text(
                      l10n.surahAndAyah(
                        !isAr
                            ? QuranMetadata.getSurahNameForLocale(
                                langCode,
                                verse.surah,
                              )
                            : QuranMetadata.getSurahName(verse.surah),
                        !isAr
                            ? verse.ayah.toString()
                            : verse.ayah.toArabicDigits,
                      ),
                      style: TextStyle(
                        fontSize: 17.sp,
                        fontWeight: FontWeight.w600,
                        color: AppColors.accentGold,
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 8.h),
                RichText(
                  textAlign: TextAlign.right,
                  textDirection: TextDirection.rtl,
                  text: TextSpan(
                    style: AppTextStyles.quranText.copyWith(
                      fontSize: 26.sp,
                      height: 1.6.h,
                      color: AppColors.textPrimary,
                    ),
                    children: _getHighlightedUthmani(
                      verse.textClean,
                      ArabicTextUtils.removeExtendedUthmaniChars(
                        verse.textUthmani,
                      ),
                      _searchController.text,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildNumericResults() {
    final l10n = AppLocalizations.of(context)!;
    final langCode = Localizations.localeOf(context).languageCode;
    final isAr = langCode == 'ar';
    final number =
        int.tryParse(_normalizeArabicNumbers(_searchController.text.trim())) ??
        1;
    final cards = <Widget>[];

    if (number >= 1 && number <= 604) {
      cards.add(
        _buildActionCard(
          title: l10n.goToPageTitle(number),
          icon: Icons.menu_book_rounded,
          onTap: () => _navigateToPage(number),
        ),
      );
    }

    if (number >= 1 && number <= 30) {
      final juzPage = _juzStartPages[number - 1];
      final juzName = QuranMetadata.getJuzNameForLocale(langCode, number);
      cards.add(
        _buildActionCard(
          title: l10n.goToJuzTitle(juzName, number, juzPage),
          icon: Icons.pie_chart_rounded,
          onTap: () => _navigateToPage(juzPage),
        ),
      );
    }

    if (number >= 1 && number <= 114) {
      final surahName = QuranMetadata.getSurahNameForLocale(langCode, number);
      final surahPage = _surahPageMap[number];
      if (surahPage != null) {
        cards.add(
          _buildActionCard(
            title: l10n.goToSurahTitle(surahName, number, surahPage),
            icon: Icons.my_library_books_rounded,
            onTap: () => _navigateToPage(surahPage),
          ),
        );
      } else if (!_surahMapLoaded) {
        cards.add(
          Center(
            child: Padding(
              padding: EdgeInsets.all(8.0.r),
              child: CupertinoActivityIndicator(
                color: AppColors.accentGold,
                radius: 10.r,
              ),
            ),
          ),
        );
      }
    }

    if (cards.isEmpty) {
      return Center(
        child: Text(
          l10n.outOfRange(!isAr ? number.toString() : number.toArabicDigits),
          style: TextStyle(
            fontSize: 18.sp,
            color: AppColors.textPrimary.withValues(alpha: 0.6),
          ),
        ),
      );
    }

    return ListView(
      padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.h),
      children: cards,
    );
  }

  Widget _buildActionCard({
    required String title,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    final isAr = Localizations.localeOf(context).languageCode == 'ar';
    return Card(
      margin: EdgeInsets.only(bottom: 12.h),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16.r)),
      color: AppColors.cardCream,
      elevation: 0,
      child: ListTile(
        onTap: onTap,
        contentPadding: EdgeInsets.symmetric(horizontal: 18.w, vertical: 10.h),
        leading: Container(
          width: 52.r,
          height: 52.r,
          decoration: BoxDecoration(
            color: AppColors.accentGold.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(14.r),
          ),
          child: Icon(icon, color: AppColors.accentGold, size: 26.sp),
        ),
        title: Text(
          title,
          textAlign: isAr ? TextAlign.right : TextAlign.left,
          textDirection: isAr ? TextDirection.rtl : TextDirection.ltr,
          style: TextStyle(
            fontSize: 18.5.sp,
            fontWeight: FontWeight.w500,
            color: AppColors.textPrimary,
          ),
        ),
        trailing: Icon(
          Icons.arrow_back_ios_rounded,
          size: 18.sp,
          color: AppColors.textPrimary.withValues(alpha: 0.4),
        ),
      ),
    );
  }
}
