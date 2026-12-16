import '../constants/quran_metadata.dart';
import 'arabic_text_utils.dart';

class _SurahEntry {
  final int number;
  final String normArabic;
  final String normQuran;
  final String normEnglish;

  const _SurahEntry({
    required this.number,
    required this.normArabic,
    required this.normQuran,
    required this.normEnglish,
  });
}

class _JuzEntry {
  final int number;
  final String normArabic;
  final String normArabicAccusative;
  final List<String> normAliases;
  final List<String> normEnglish;

  const _JuzEntry({
    required this.number,
    required this.normArabic,
    required this.normArabicAccusative,
    required this.normAliases,
    required this.normEnglish,
  });
}

/// Pure-Dart, zero-allocation search & filter engine for Quran Surahs (1..114)
/// and Juzs (1..30). Shared by the Quran Index, Surah Picker modal, and Search.
class QuranIndexFilter {
  const QuranIndexFilter._();

  static final RegExp _arabicDiacriticsRegex = RegExp(
    r'[\u0610-\u061A\u064B-\u065F\u0670\u06D6-\u06ED\u0640\u06DE]',
  );
  static final RegExp _surahPrefixRegex = RegExp(
    r'^(?:سورة|سوره|surah|surat)\s*',
    caseSensitive: false,
  );
  static final RegExp _juzPrefixRegex = RegExp(
    r"^(?:[اأإآٱ]لجزء|جزء|juz'?|part)\s*",
    caseSensitive: false,
  );
  static final RegExp _englishStripRegex = RegExp(r"[-'\s]+");
  static final RegExp _digitsOnlyRegex = RegExp(r'^\d+$');
  static final RegExp _firstDigitsRegex = RegExp(r'\d+');
  static final RegExp _multiSpaceRegex = RegExp(r'\s+');

  static const List<int> _allSurahNumbers = [
    1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, //
    21, 22, 23, 24, 25, 26, 27, 28, 29, 30, 31, 32, 33, 34, 35, 36, 37, 38, 39,
    40, 41, 42, 43, 44, 45, 46, 47, 48, 49, 50, 51, 52, 53, 54, 55, 56, 57, 58,
    59, 60, 61, 62, 63, 64, 65, 66, 67, 68, 69, 70, 71, 72, 73, 74, 75, 76, 77,
    78, 79, 80, 81, 82, 83, 84, 85, 86, 87, 88, 89, 90, 91, 92, 93, 94, 95, 96,
    97, 98, 99, 100, 101, 102, 103, 104, 105, 106, 107, 108, 109, 110, 111, 112,
    113, 114,
  ];

  static const List<int> _allJuzNumbers = [
    1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, //
    16, 17, 18, 19, 20, 21, 22, 23, 24, 25, 26, 27, 28, 29, 30,
  ];

  /// Famous traditional Arabic opening-phrase nicknames for each Juz (1..30).
  static const List<List<String>> _juzArabicAliases = [
    ['الم'],
    ['سيقول'],
    ['تلك الرسل'],
    ['لن تنالوا'],
    ['والمحصنات'],
    ['لا يحب الله'],
    ['وإذا سمعوا'],
    ['ولو أننا'],
    ['قال الملأ'],
    ['واعلموا'],
    ['يعتذرون'],
    ['وما من دابة'],
    ['وما أبرئ'],
    ['ربما'],
    ['سبحان الذي'],
    ['قال ألم'],
    ['اقترب'],
    ['قد أفلح'],
    ['وقال الذين'],
    ['أمن خلق'],
    ['اتل ما أوحي'],
    ['ومن يقنت'],
    ['وما لي'],
    ['فمن أظلم'],
    ['إليه يرد'],
    ['حم'],
    ['قال فما خطبكم', 'الذاريات'],
    ['قد سمع'],
    ['تبارك'],
    ['عم'],
  ];

  /// English ordinal names & famous Juz titles (1..30).
  static const List<List<String>> _juzEnglishAliases = [
    ['first', 'alif lam mim'],
    ['second', 'sayaqul'],
    ['third', 'tilkal rusul'],
    ['fourth', 'lan tanalu'],
    ['fifth', 'wal muhsanat'],
    ['sixth', 'la yuhibbullah'],
    ['seventh', 'wa idha samiu'],
    ['eighth', 'wa law annana'],
    ['ninth', 'qalal mala'],
    ['tenth', 'wa lamu'],
    ['eleventh', 'yatadhirun'],
    ['twelfth', 'wa ma min dabbah'],
    ['thirteenth', 'wa ma ubarri'],
    ['fourteenth', 'rubama'],
    ['fifteenth', 'subhanalladhi'],
    ['sixteenth', 'qala alam'],
    ['seventeenth', 'iqtaraba'],
    ['eighteenth', 'qad aflaha'],
    ['nineteenth', 'wa qalalladhina'],
    ['twentieth', 'twenty', 'amman khalaqa'],
    ['twenty first', 'utlu ma uhiya'],
    ['twenty second', 'wa man yaqnut'],
    ['twenty third', 'wa ma liya'],
    ['twenty fourth', 'faman azlamu'],
    ['twenty fifth', 'ilayhi yuraddu'],
    ['twenty sixth', 'ha mim'],
    ['twenty seventh', 'qala fama khatbukum'],
    ['twenty eighth', 'qad samia'],
    ['twenty ninth', 'tabarak'],
    ['thirtieth', 'thirty', 'amma'],
  ];

  static final List<_SurahEntry> _surahEntries = List<_SurahEntry>.unmodifiable(
    List.generate(114, (index) {
      final number = index + 1;
      final ar = QuranMetadata.getSurahName(number);
      final en = QuranMetadata.getSurahNameEnglish(number);
      return _SurahEntry(
        number: number,
        normArabic: normalizeArabicBasic(ar),
        normQuran: ArabicTextUtils.normalizeForQuranSearch(ar),
        normEnglish: normalizeEnglish(en),
      );
    }),
  );

  static final List<_JuzEntry> _juzEntries = List<_JuzEntry>.unmodifiable(
    List.generate(30, (index) {
      final number = index + 1;
      final ar = QuranMetadata.getJuzName(number);
      final normAr = normalizeArabicBasic(ar);
      // Support accusative/colloquial Arabic endings (العشرين / الثلاثين).
      final normAccusative = normAr
          .replaceAll('العشرون', 'العشرين')
          .replaceAll('الثلاثون', 'الثلاثين');
      return _JuzEntry(
        number: number,
        normArabic: normAr,
        normArabicAccusative: normAccusative,
        normAliases: _juzArabicAliases[index]
            .map(normalizeArabicBasic)
            .toList(growable: false),
        normEnglish: _juzEnglishAliases[index]
            .map(normalizeEnglish)
            .toList(growable: false),
      );
    }),
  );

  static String normalizeArabicBasic(String text) {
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

  static String normalizeEnglish(String text) {
    if (text.isEmpty) return '';
    return text.toLowerCase().replaceAll(_englishStripRegex, '');
  }

  /// Filters Surah numbers (1..114) by Arabic name (diacritic & hamza
  /// insensitive), English transliteration (hyphen/apostrophe insensitive), or
  /// Surah number in Arabic-Indic (`١٨`) or Western (`18`, `018`) digits.
  static List<int> filterSurahs(
    String query, {
    bool emptyReturnsAll = true,
    bool allowNumberSearch = true,
  }) {
    final trimmed = query.trim();
    if (trimmed.isEmpty) {
      return emptyReturnsAll ? _allSurahNumbers : const [];
    }

    final strippedRaw = ArabicTextUtils.normalizeArabicDigits(
      trimmed.replaceAll(_arabicDiacriticsRegex, ''),
    );
    final withoutPrefix = strippedRaw
        .replaceFirst(_surahPrefixRegex, '')
        .trim();
    if (withoutPrefix.isEmpty) {
      return emptyReturnsAll ? _allSurahNumbers : const [];
    }
    final effectiveQuery = withoutPrefix;

    if (_digitsOnlyRegex.hasMatch(effectiveQuery)) {
      if (!allowNumberSearch) return const [];
      return _filterNumbers(effectiveQuery, 114);
    }

    final qAr = normalizeArabicBasic(effectiveQuery);
    final qQuran = ArabicTextUtils.normalizeForQuranSearch(effectiveQuery);
    final qEn = normalizeEnglish(effectiveQuery);
    final embeddedDigits = allowNumberSearch
        ? _extractCanonicalDigits(effectiveQuery)
        : null;

    final exactMatches = <int>[];
    final partialMatches = <int>[];

    for (final entry in _surahEntries) {
      final matchesNumber =
          embeddedDigits != null && entry.number.toString() == embeddedDigits;
      final isExactArabic = qAr.isNotEmpty && entry.normArabic == qAr;
      final isExactEnglish = qEn.isNotEmpty && entry.normEnglish == qEn;

      if (matchesNumber || isExactArabic || isExactEnglish) {
        exactMatches.add(entry.number);
        continue;
      }

      final matchesArabic = qAr.isNotEmpty && entry.normArabic.contains(qAr);
      final matchesQuran =
          qQuran.length >= 2 && entry.normQuran.contains(qQuran);
      final matchesEnglish = qEn.isNotEmpty && entry.normEnglish.contains(qEn);

      if (matchesArabic || matchesQuran || matchesEnglish) {
        partialMatches.add(entry.number);
      }
    }

    return [...exactMatches, ...partialMatches];
  }

  /// Filters Juz numbers (1..30) by Arabic ordinal name (`الأول`..`الثلاثون`,
  /// including `الجزء ...` and `العشرين`/`الثلاثين`), famous Juz nicknames
  /// (`عم`, `تبارك`, `قد سمع`, ...), English ordinals/names (`first`, `juz 30`,
  /// `amma`), or Juz number in Arabic-Indic (`٣٠`) or Western (`30`, `02`) digits.
  static List<int> filterJuzs(String query, {bool emptyReturnsAll = true}) {
    final trimmed = query.trim();
    if (trimmed.isEmpty) {
      return emptyReturnsAll ? _allJuzNumbers : const [];
    }

    final strippedRaw = ArabicTextUtils.normalizeArabicDigits(
      trimmed.replaceAll(_arabicDiacriticsRegex, ''),
    );
    final withoutPrefix = strippedRaw.replaceFirst(_juzPrefixRegex, '').trim();
    if (withoutPrefix.isEmpty) {
      return emptyReturnsAll ? _allJuzNumbers : const [];
    }
    final effectiveQuery = withoutPrefix;

    if (_digitsOnlyRegex.hasMatch(effectiveQuery)) {
      return _filterNumbers(effectiveQuery, 30);
    }

    final qAr = normalizeArabicBasic(effectiveQuery);
    final qEn = normalizeEnglish(effectiveQuery);
    final embeddedDigits = _extractCanonicalDigits(effectiveQuery);

    final exactMatches = <int>[];
    final partialMatches = <int>[];

    for (final entry in _juzEntries) {
      final matchesNumber =
          embeddedDigits != null && entry.number.toString() == embeddedDigits;
      final isExactArabic =
          qAr.isNotEmpty &&
          (entry.normArabic == qAr ||
              entry.normArabicAccusative == qAr ||
              entry.normAliases.any((a) => a == qAr));
      final isExactEnglish =
          qEn.isNotEmpty && entry.normEnglish.any((e) => e == qEn);

      if (matchesNumber || isExactArabic || isExactEnglish) {
        exactMatches.add(entry.number);
        continue;
      }

      final matchesArabic =
          qAr.isNotEmpty &&
          (entry.normArabic.contains(qAr) ||
              entry.normArabicAccusative.contains(qAr) ||
              entry.normAliases.any(
                (a) => a.length >= 3 && qAr.length >= 2 && a.contains(qAr),
              ));
      final matchesEnglish =
          qEn.length >= 2 && entry.normEnglish.any((e) => e.contains(qEn));

      if (matchesArabic || matchesEnglish) {
        partialMatches.add(entry.number);
      }
    }

    return [...exactMatches, ...partialMatches];
  }

  static List<int> _filterNumbers(String effectiveQuery, int maxCount) {
    final parsedNumber = int.tryParse(effectiveQuery);
    final canonicalDigits = parsedNumber != null
        ? parsedNumber.toString()
        : effectiveQuery;
    final isZeroPadded =
        effectiveQuery.length > 1 && effectiveQuery.startsWith('0');
    final exact = <int>[];
    final startsWith = <int>[];

    for (int number = 1; number <= maxCount; number++) {
      final numStr = number.toString();
      if (numStr == canonicalDigits) {
        exact.add(number);
      } else if (!isZeroPadded && numStr.startsWith(canonicalDigits)) {
        startsWith.add(number);
      }
    }

    return [...exact, ...startsWith];
  }

  static String? _extractCanonicalDigits(String text) {
    final rawDigits = _firstDigitsRegex.firstMatch(text)?.group(0);
    if (rawDigits == null) return null;
    return int.tryParse(rawDigits)?.toString() ?? rawDigits;
  }
}
