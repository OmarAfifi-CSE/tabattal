import 'dart:math' as math;

import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../../core/constants/quran_metadata.dart';
import '../../../../../../core/theme/app_colors.dart';
import '../../../../../../core/utils/arabic_text_utils.dart';
import '../../../../../../l10n/app_localizations.dart';
import '../helpers/verse_card_text_utils.dart';

class _SurahEntry {
  final int number;
  final String arabicName;
  final String englishName;
  final String normArabic;
  final String normQuran;
  final String normEnglish;

  const _SurahEntry({
    required this.number,
    required this.arabicName,
    required this.englishName,
    required this.normArabic,
    required this.normQuran,
    required this.normEnglish,
  });
}

/// Shared searchable 114-Surah picker modal used by Video Studio and Verse Card
/// Generator across Mobile (BottomSheet) and Tablet/Desktop/Web (Dialog).
class SurahPickerModal extends StatefulWidget {
  final int currentSurahNumber;
  final ValueChanged<int> onSurahSelected;
  final bool isDialog;

  const SurahPickerModal({
    super.key,
    required this.currentSurahNumber,
    required this.onSurahSelected,
    this.isDialog = false,
  });

  static final RegExp _arabicDiacriticsRegex = RegExp(
    r'[\u0610-\u061A\u064B-\u065F\u0670\u06D6-\u06ED\u0640\u06DE]',
  );
  static final RegExp _surahPrefixRegex = RegExp(
    r'^(?:سورة|سوره|surah)\s+',
    caseSensitive: false,
  );
  static final RegExp _englishStripRegex = RegExp(r"[-'\s]+");
  static final RegExp _digitsOnlyRegex = RegExp(r'^\d+$');
  static final RegExp _firstDigitsRegex = RegExp(r'\d+');
  static final RegExp _multiSpaceRegex = RegExp(r'\s+');

  static final List<_SurahEntry> _allEntries = List<_SurahEntry>.unmodifiable(
    List.generate(114, (index) {
      final number = index + 1;
      final ar = QuranMetadata.getSurahName(number);
      final en = QuranMetadata.getSurahNameEnglish(number);
      return _SurahEntry(
        number: number,
        arabicName: ar,
        englishName: en,
        normArabic: _normalizeArabicBasic(ar),
        normQuran: ArabicTextUtils.normalizeForQuranSearch(ar),
        normEnglish: _normalizeEnglish(en),
      );
    }),
  );

  static String _normalizeArabicBasic(String text) {
    if (text.isEmpty) return '';
    return text
        .trim()
        .replaceAll(_arabicDiacriticsRegex, '')
        .replaceAll('آ', 'ا')
        .replaceAll('أ', 'ا')
        .replaceAll('إ', 'ا')
        .replaceAll('ٱ', 'ا')
        .replaceAll('ؤ', 'و')
        .replaceAll('ئ', 'ي')
        .replaceAll('ء', '')
        .replaceAll('ة', 'ه')
        .replaceAll('ى', 'ي')
        .replaceAll(_multiSpaceRegex, ' ');
  }

  static String _normalizeEnglish(String text) {
    if (text.isEmpty) return '';
    return text.toLowerCase().replaceAll(_englishStripRegex, '');
  }

  /// Filters all 114 Surah numbers by Arabic name (diacritic & hamza insensitive),
  /// English transliteration (hyphen/apostrophe insensitive), or Surah number
  /// in either Arabic-Indic (`١٨`) or Western (`18`) digits.
  static List<int> filterSurahs(String query) {
    final trimmed = query.trim();
    if (trimmed.isEmpty) {
      return List<int>.generate(114, (i) => i + 1, growable: false);
    }

    final normalizedDigitsRaw = ArabicTextUtils.normalizeArabicDigits(
      trimmed.replaceAll(_arabicDiacriticsRegex, ''),
    );
    final withoutPrefix = normalizedDigitsRaw.replaceFirst(
      _surahPrefixRegex,
      '',
    );
    final effectiveQuery = withoutPrefix.trim().isNotEmpty
        ? withoutPrefix.trim()
        : normalizedDigitsRaw;

    if (_digitsOnlyRegex.hasMatch(effectiveQuery)) {
      final parsedNumber = int.tryParse(effectiveQuery);
      final canonicalDigits = parsedNumber != null
          ? parsedNumber.toString()
          : effectiveQuery;
      final isZeroPadded =
          effectiveQuery.length > 1 && effectiveQuery.startsWith('0');
      final exact = <int>[];
      final startsWith = <int>[];
      for (final entry in _allEntries) {
        final numStr = entry.number.toString();
        if (numStr == canonicalDigits) {
          exact.add(entry.number);
        } else if (!isZeroPadded && numStr.startsWith(canonicalDigits)) {
          startsWith.add(entry.number);
        }
      }
      return [...exact, ...startsWith];
    }

    final qAr = _normalizeArabicBasic(effectiveQuery);
    final qQuran = ArabicTextUtils.normalizeForQuranSearch(effectiveQuery);
    final qEn = _normalizeEnglish(effectiveQuery);
    final rawEmbeddedDigits = _firstDigitsRegex
        .firstMatch(effectiveQuery)
        ?.group(0);
    final embeddedDigits = rawEmbeddedDigits != null
        ? (int.tryParse(rawEmbeddedDigits)?.toString() ?? rawEmbeddedDigits)
        : null;

    final matches = <int>[];
    for (final entry in _allEntries) {
      final matchesNumber =
          embeddedDigits != null && entry.number.toString() == embeddedDigits;
      final matchesArabic = qAr.isNotEmpty && entry.normArabic.contains(qAr);
      final matchesQuran =
          qQuran.length >= 2 && entry.normQuran.contains(qQuran);
      final matchesEnglish = qEn.isNotEmpty && entry.normEnglish.contains(qEn);

      if (matchesNumber || matchesArabic || matchesQuran || matchesEnglish) {
        matches.add(entry.number);
      }
    }
    return matches;
  }

  /// Opens the searchable Surah picker as a BottomSheet (Mobile) or Dialog
  /// (Tablet/Desktop/Web) and invokes [onSurahSelected] when a Surah is tapped.
  static Future<int?> show({
    required BuildContext context,
    required int currentSurahNumber,
    required ValueChanged<int> onSurahSelected,
    bool useDialog = false,
  }) {
    final isAr = Localizations.localeOf(context).languageCode == 'ar';

    if (useDialog) {
      return showDialog<int>(
        context: context,
        builder: (ctx) {
          final ctxSize = MediaQuery.sizeOf(ctx);
          final viewInsetsBottom = MediaQuery.viewInsetsOf(ctx).bottom;
          final dialogWidth = math.min(
            460.0,
            math.max(260.0, ctxSize.width - 32.0),
          );
          final availableHeight = math.max(
            0.0,
            ctxSize.height - viewInsetsBottom - 24.0,
          );
          final dialogHeight = math.min(580.0, availableHeight);

          return Directionality(
            textDirection: isAr ? TextDirection.rtl : TextDirection.ltr,
            child: Dialog(
              backgroundColor: Colors.transparent,
              elevation: 0,
              insetPadding: const EdgeInsets.symmetric(
                horizontal: 16.0,
                vertical: 12.0,
              ),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: dialogWidth,
                  maxHeight: dialogHeight,
                ),
                child: Container(
                  width: dialogWidth,
                  height: dialogHeight,
                  decoration: BoxDecoration(
                    color: AppColors.cardCream,
                    borderRadius: BorderRadius.circular(20.0),
                    border: Border.all(
                      color: AppColors.accentGold.withValues(alpha: 0.3),
                      width: 1.2,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.18),
                        blurRadius: 24.0,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  clipBehavior: Clip.hardEdge,
                  child: SurahPickerModal(
                    currentSurahNumber: currentSurahNumber,
                    onSurahSelected: (surah) {
                      Navigator.of(ctx).pop(surah);
                      onSurahSelected(surah);
                    },
                    isDialog: true,
                  ),
                ),
              ),
            ),
          );
        },
      );
    }

    return showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      useSafeArea: false,
      elevation: 0,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final modalSize = MediaQuery.sizeOf(ctx);
        return Directionality(
          textDirection: isAr ? TextDirection.rtl : TextDirection.ltr,
          child: Align(
            alignment: Alignment.bottomCenter,
            child: Container(
              width: modalSize.width,
              height: modalSize.height * 0.78,
              decoration: BoxDecoration(
                color: AppColors.cardCream,
                borderRadius: BorderRadius.vertical(top: Radius.circular(24.r)),
                border: Border(
                  top: BorderSide(
                    color: AppColors.accentGold.withValues(alpha: 0.3),
                    width: 1.2,
                  ),
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.15),
                    blurRadius: 20.r,
                    offset: const Offset(0, -4),
                  ),
                ],
              ),
              clipBehavior: Clip.hardEdge,
              child: SafeArea(
                top: false,
                bottom: true,
                maintainBottomViewPadding: true,
                child: SurahPickerModal(
                  currentSurahNumber: currentSurahNumber,
                  onSurahSelected: (surah) {
                    Navigator.of(ctx).pop(surah);
                    onSurahSelected(surah);
                  },
                  isDialog: false,
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  State<SurahPickerModal> createState() => _SurahPickerModalState();
}

class _SurahPickerModalState extends State<SurahPickerModal> {
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  String _searchQuery = '';
  late List<int> _filteredSurahs;

  @override
  void initState() {
    super.initState();
    _filteredSurahs = SurahPickerModal.filterSurahs('');

    if (widget.currentSurahNumber > 1) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !_scrollController.hasClients) return;
        final estimatedOffset = ((widget.currentSurahNumber - 1) * 62.0) - 96.0;
        final maxExtent = _scrollController.position.maxScrollExtent;
        if (maxExtent > 0) {
          _scrollController.jumpTo(estimatedOffset.clamp(0.0, maxExtent));
        }
      });
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _onQueryChanged(String value) {
    final trimmed = value.trim();
    if (trimmed == _searchQuery) return;
    setState(() {
      _searchQuery = trimmed;
      _filteredSurahs = SurahPickerModal.filterSurahs(trimmed);
    });
    if (_scrollController.hasClients) {
      _scrollController.jumpTo(0.0);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final langCode = Localizations.localeOf(context).languageCode;
    final isAr = langCode == 'ar';
    final isDialog = widget.isDialog;
    final viewInsetsBottom = MediaQuery.viewInsetsOf(context).bottom;

    return Directionality(
      textDirection: isAr ? TextDirection.rtl : TextDirection.ltr,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isCompact =
              constraints.maxHeight.isFinite && constraints.maxHeight < 240.0;

          return Column(
            children: [
              if (!isDialog) ...[
                SizedBox(height: isCompact ? 6.0 : 10.h),
                Center(
                  child: Container(
                    width: 40.w,
                    height: 4.h,
                    decoration: BoxDecoration(
                      color: AppColors.accentGold.withValues(alpha: 0.45),
                      borderRadius: BorderRadius.circular(2.r),
                    ),
                  ),
                ),
              ],

              // Header
              Padding(
                padding: EdgeInsets.fromLTRB(
                  isDialog ? 16.0 : 18.w,
                  isCompact ? 4.0 : (isDialog ? 14.0 : 12.h),
                  isDialog ? 10.0 : 10.w,
                  isCompact ? 4.0 : (isDialog ? 8.0 : 8.h),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: EdgeInsets.all(
                        isCompact ? 5.0 : (isDialog ? 8.0 : 8.r),
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.accentGold.withValues(alpha: 0.12),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.menu_book_rounded,
                        color: AppColors.accentGold,
                        size: isCompact ? 15.0 : (isDialog ? 18.0 : 18.sp),
                      ),
                    ),
                    SizedBox(width: isDialog ? 10.0 : 10.w),
                    Expanded(
                      child: Text(
                        l10n.verseCardSelectSurah,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: isCompact
                              ? 14.5
                              : (isDialog ? 17.0 : 16.sp),
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      padding: EdgeInsets.zero,
                      constraints: BoxConstraints.tightFor(
                        width: isCompact ? 32.0 : 40.0,
                        height: isCompact ? 32.0 : 40.0,
                      ),
                      icon: Icon(
                        Icons.close_rounded,
                        color: AppColors.textSecondary,
                        size: isCompact ? 19.0 : (isDialog ? 22.0 : 22.sp),
                      ),
                      splashRadius: 18,
                    ),
                  ],
                ),
              ),

              // Search Box
              Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: isDialog ? 16.0 : 16.w,
                  vertical: isCompact ? 2.0 : (isDialog ? 4.0 : 4.h),
                ),
                child: Container(
                  height: isCompact ? 36.0 : (isDialog ? 44.0 : 44.h),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceCream,
                    borderRadius: BorderRadius.circular(isDialog ? 12.0 : 12.r),
                    border: Border.all(
                      color: _searchQuery.isNotEmpty
                          ? AppColors.accentGold
                          : AppColors.accentGold.withValues(alpha: 0.28),
                      width: 1.2,
                    ),
                  ),
                  padding: EdgeInsets.symmetric(
                    horizontal: isDialog ? 12.0 : 12.w,
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.search_rounded,
                        color: AppColors.accentGold,
                        size: isCompact ? 18.0 : (isDialog ? 20.0 : 20.sp),
                      ),
                      SizedBox(width: isDialog ? 8.0 : 8.w),
                      Expanded(
                        child: TextField(
                          controller: _searchController,
                          onChanged: _onQueryChanged,
                          style: TextStyle(
                            fontSize: isDialog ? 14.0 : 14.sp,
                            color: AppColors.textPrimary,
                            fontWeight: FontWeight.w500,
                          ),
                          decoration: InputDecoration(
                            hintText: l10n.verseCardSearchSurahHint,
                            hintStyle: TextStyle(
                              fontSize: isDialog ? 13.0 : 13.sp,
                              color: AppColors.textSecondary.withValues(
                                alpha: 0.65,
                              ),
                            ),
                            border: InputBorder.none,
                            isDense: true,
                            contentPadding: EdgeInsets.zero,
                          ),
                        ),
                      ),
                      if (_searchQuery.isNotEmpty)
                        MouseRegion(
                          cursor: SystemMouseCursors.click,
                          child: GestureDetector(
                            onTap: () {
                              _searchController.clear();
                              _onQueryChanged('');
                            },
                            child: Padding(
                              padding: EdgeInsets.all(isDialog ? 4.0 : 4.r),
                              child: Icon(
                                Icons.cancel_rounded,
                                color: AppColors.accentGold,
                                size: isDialog ? 18.0 : 18.sp,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),

              SizedBox(height: isCompact ? 2.0 : (isDialog ? 8.0 : 6.h)),
              Divider(height: 1, color: AppColors.borderLight),

              // Surah List
              Expanded(
                child: RepaintBoundary(
                  child: _filteredSurahs.isEmpty
                      ? Padding(
                          padding: EdgeInsets.only(
                            bottom: isDialog ? 0.0 : viewInsetsBottom,
                          ),
                          child: Center(
                            child: SingleChildScrollView(
                              padding: EdgeInsets.all(
                                isCompact ? 10.0 : (isDialog ? 24.0 : 24.r),
                              ),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.search_off_rounded,
                                    size: isCompact
                                        ? 26.0
                                        : (isDialog ? 40.0 : 40.sp),
                                    color: AppColors.accentGold.withValues(
                                      alpha: 0.55,
                                    ),
                                  ),
                                  SizedBox(
                                    height: isCompact
                                        ? 6.0
                                        : (isDialog ? 10.0 : 10.h),
                                  ),
                                  Text(
                                    l10n.verseCardNoSurahResults,
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: isCompact
                                          ? 13.0
                                          : (isDialog ? 14.5 : 14.sp),
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        )
                      : ListView.separated(
                          controller: _scrollController,
                          keyboardDismissBehavior:
                              ScrollViewKeyboardDismissBehavior.onDrag,
                          physics: const BouncingScrollPhysics(),
                          padding: EdgeInsets.fromLTRB(
                            isDialog ? 16.0 : 14.w,
                            isCompact ? 6.0 : (isDialog ? 10.0 : 10.h),
                            isDialog ? 16.0 : 14.w,
                            (isDialog ? 16.0 : 14.h) +
                                (isDialog ? 0.0 : viewInsetsBottom),
                          ),
                          itemCount: _filteredSurahs.length,
                          separatorBuilder: (_, _) =>
                              SizedBox(height: isDialog ? 6.0 : 6.h),
                          itemBuilder: (ctx, index) {
                            final surahNum = _filteredSurahs[index];
                            final isSelected =
                                surahNum == widget.currentSurahNumber;
                            final localizedName =
                                QuranMetadata.getSurahNameForLocale(
                                  langCode,
                                  surahNum,
                                );
                            final numberText = isAr
                                ? VerseCardTextUtils.toArabicDigits(surahNum)
                                : '$surahNum';
                            final subtitleText = isAr
                                ? QuranMetadata.getRevelationPlace(surahNum)
                                : QuranMetadata.getSurahName(surahNum);

                            return _SurahPickerTile(
                              surahNumberText: numberText,
                              title: l10n.verseCardSurah(localizedName),
                              subtitle: subtitleText,
                              isSelected: isSelected,
                              isDialog: isDialog,
                              onTap: () => widget.onSurahSelected(surahNum),
                            );
                          },
                        ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _SurahPickerTile extends StatelessWidget {
  final String surahNumberText;
  final String title;
  final String subtitle;
  final bool isSelected;
  final bool isDialog;
  final VoidCallback onTap;

  const _SurahPickerTile({
    required this.surahNumberText,
    required this.title,
    required this.subtitle,
    required this.isSelected,
    required this.isDialog,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(isDialog ? 12.0 : 12.r);

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: Material(
        color: isSelected
            ? AppColors.accentGold.withValues(alpha: 0.14)
            : AppColors.surfaceCream,
        borderRadius: radius,
        child: InkWell(
          onTap: onTap,
          borderRadius: radius,
          child: Container(
            padding: EdgeInsets.symmetric(
              horizontal: isDialog ? 12.0 : 12.w,
              vertical: isDialog ? 10.0 : 10.h,
            ),
            decoration: BoxDecoration(
              borderRadius: radius,
              border: Border.all(
                color: isSelected
                    ? AppColors.accentGold
                    : AppColors.accentGold.withValues(alpha: 0.18),
                width: isSelected ? 1.4 : 1.0,
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: isDialog ? 34.0 : 34.r,
                  height: isDialog ? 34.0 : 34.r,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: isSelected
                        ? AppColors.accentGold
                        : AppColors.accentGold.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(isDialog ? 9.0 : 9.r),
                  ),
                  child: Text(
                    surahNumberText,
                    style: TextStyle(
                      fontSize: isDialog ? 13.0 : 12.5.sp,
                      fontWeight: FontWeight.w700,
                      color: isSelected ? Colors.white : AppColors.accentGold,
                    ),
                  ),
                ),
                SizedBox(width: isDialog ? 12.0 : 12.w),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: isDialog ? 14.5 : 14.sp,
                          fontWeight: isSelected
                              ? FontWeight.w700
                              : FontWeight.w600,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      if (subtitle.isNotEmpty) ...[
                        SizedBox(height: isDialog ? 2.0 : 2.h),
                        Text(
                          subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: isDialog ? 12.0 : 11.5.sp,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (isSelected)
                  Icon(
                    Icons.check_circle_rounded,
                    color: AppColors.accentGold,
                    size: isDialog ? 20.0 : 20.sp,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
