class ArabicTextUtils {
  const ArabicTextUtils._();

  static final RegExp _searchDiacriticsRegex = RegExp(
    r'[\u0610-\u061A\u064B-\u065F\u0670\u06D6-\u06ED\u0640\u06DE]',
  );
  static final RegExp _vocativeYaRegex = RegExp(r'(^|\s)يا\s+');
  static final RegExp _multiSpaceRegex = RegExp(r'\s+');

  static const List<(String, String)> _uthmaniPreAlefStems = [
    ('الاقصا', 'الاقصي'),
    ('الربوا', 'الربا'),
  ];

  static const List<(String, String)> _uthmaniPostAlefStems = [
    ('صلوه', 'صله'),
    ('صلوت', 'صلت'),
    ('زكوه', 'زكه'),
    ('زكوت', 'زكت'),
    ('حيوه', 'حيه'),
    ('حيوت', 'حيت'),
    ('غدوه', 'غده'),
    ('نجوه', 'نجه'),
    ('مشكوه', 'مشكه'),
    ('منوه', 'منه'),
    ('ابرهيم', 'ابرهم'),
    ('اسرييل', 'اسريل'),
  ];

  /// Normalizes a single Arabic word so standard Imlaei search queries match
  /// Uthmani script in `quran_search.text_clean` (handling dagger/omitted alefs,
  /// hamza seats, and Uthmani waw/alef spellings) while keeping short particles
  /// (like `إن`, `لا`, `ما`, `من`) intact without collapsing them to 1 letter.
  static String normalizeWordForQuranSearch(String word) {
    if (word.isEmpty) return '';
    String w = word
        .replaceAll(_searchDiacriticsRegex, '')
        .replaceAll('آ', 'ا')
        .replaceAll('أ', 'ا')
        .replaceAll('إ', 'ا')
        .replaceAll('ٱ', 'ا')
        .replaceAll('ؤ', 'و')
        .replaceAll('ئ', 'ي')
        .replaceAll('ء', '')
        .replaceAll('ة', 'ه')
        .replaceAll('ى', 'ي');
    for (final (src, dst) in _uthmaniPreAlefStems) {
      if (w.contains(src)) {
        w = w.replaceAll(src, dst);
      }
    }
    if (w.length > 2) {
      w = w[0] + w.substring(1).replaceAll('ا', '');
    }
    for (final (src, dst) in _uthmaniPostAlefStems) {
      if (w.contains(src)) {
        w = w.replaceAll(src, dst);
      }
    }
    return w;
  }

  /// Normalizes a full Arabic Quran phrase or query consistently for both
  /// `QuranLocalDataSource.searchQuran` and UI hit highlighting.
  static String normalizeForQuranSearch(String text) {
    if (text.isEmpty) return '';
    final pre = text
        .trim()
        .replaceAll(_searchDiacriticsRegex, '')
        .replaceAll('آ', 'ا')
        .replaceAll('أ', 'ا')
        .replaceAll('إ', 'ا')
        .replaceAll('ٱ', 'ا')
        .replaceAllMapped(_vocativeYaRegex, (m) => '${m.group(1)}ي');
    if (pre.isEmpty) return '';
    final buffer = StringBuffer();
    for (final token in pre.split(_multiSpaceRegex)) {
      final norm = normalizeWordForQuranSearch(token);
      if (norm.isNotEmpty) {
        if (buffer.isNotEmpty) buffer.write(' ');
        buffer.write(norm);
      }
    }
    return buffer.toString();
  }

  /// Matches a normalized verse word against a normalized query word for UI
  /// highlighting without causing 1-2 character particles (`ان`, `لا`, `ما`)
  /// to falsely highlight unrelated words that merely contain those letters.
  static bool isWordMatchForHighlight(
    String normalizedWord,
    String normalizedQueryWord,
  ) {
    if (normalizedWord.isEmpty || normalizedQueryWord.isEmpty) return false;
    if (normalizedQueryWord.length <= 2) {
      return normalizedWord == normalizedQueryWord;
    }
    return normalizedWord.contains(normalizedQueryWord);
  }

  static String normalizeArabicDiacritics(String text) {
    if (text.isEmpty) return text;
    final Map<String, String> diacritics = {
      'َ': '',
      'ً': '',
      'ُ': '',
      'ٌ': '',
      'ِ': '',
      'ٍ': '',
      'ّ': '',
      'ْ': '',
      'ـ': '',
      'ٰ': '',
      'ٔ': '',
      'ٕ': '',
      'آ': 'ا',
      'أ': 'ا',
      'إ': 'ا',
      'ٱ': 'ا',
      'ة': 'ه',
      'ي': 'ى',
    };
    String result = text;
    diacritics.forEach((key, value) {
      result = result.replaceAll(key, value);
    });
    return result;
  }

  /// Removes or downgrades extended Uthmanic characters (like open tanween)
  /// that are not supported by some fonts (e.g. KFGQPC HAFS) and appear as black circles.
  static String removeExtendedUthmaniChars(String text) {
    return text
        .replaceAll('\u08F0', '\u064B') // Open Fathatan -> Fathatan
        .replaceAll('\u08F1', '\u064C') // Open Dammatan -> Dammatan
        .replaceAll('\u08F2', '\u064D') // Open Kasratan -> Kasratan
        .replaceAll('\u08D6', '\u06E2') // Small meem for Iqlab
        .replaceAll('\u08D7', '\u06E8') // Small noon
        .replaceAll('\u08F3', '')
        .replaceAll('\u08D4', '')
        .replaceAll('\u08D5', '')
        .replaceAll('\u08D8', '')
        .replaceAll('\u08D9', '')
        .replaceAll('\u08DA', '')
        .replaceAll('\u08DB', '')
        .replaceAll('\u08DC', '')
        .replaceAll('\u08DD', '')
        .replaceAll('\u08DE', '')
        .replaceAll('\u08DF', '')
        .replaceAll('\u08E0', '')
        .replaceAll('\u08E1', '')
        .replaceAll('\u08E2', '')
        .replaceAll(
          '\u06ED',
          '',
        ) // Removes Arabic Small Low Meem / formatting circle
        .replaceAll(
          '\u06DF',
          '\u0652',
        ) // Small High Rounded Zero -> standard Sukun
        .replaceAll('\u06E0', '') // Small High Upright Rectangular Zero
        .replaceAll(
          '\u06E1',
          '\u0652',
        ); // Dotless Head of Khah -> standard Sukun
  }

  static const Map<String, String> _englishToArabicDigits = {
    '0': '٠',
    '1': '١',
    '2': '٢',
    '3': '٣',
    '4': '٤',
    '5': '٥',
    '6': '٦',
    '7': '٧',
    '8': '٨',
    '9': '٩',
  };

  static String normalizeArabicDigits(String text) {
    const Map<String, String> arabicToEnglish = {
      '٠': '0',
      '١': '1',
      '٢': '2',
      '٣': '3',
      '٤': '4',
      '٥': '5',
      '٦': '6',
      '٧': '7',
      '٨': '8',
      '٩': '9',
    };
    String result = text;
    arabicToEnglish.forEach((key, value) {
      result = result.replaceAll(key, value);
    });
    return result;
  }

  static String toArabicDigits(int number) {
    return convertEnglishToArabicDigits(number.toString());
  }

  static String convertEnglishToArabicDigits(String text) {
    String result = text;
    _englishToArabicDigits.forEach((key, value) {
      result = result.replaceAll(key, value);
    });
    return result;
  }

  static String toEnglishDigits(String text) {
    return normalizeArabicDigits(text);
  }

  static final RegExp _htmlSupRegex = RegExp(
    r'<sup[^>]*>.*?<\/sup>',
    multiLine: true,
    caseSensitive: false,
  );
  static final RegExp _htmlBlockTagRegex = RegExp(
    r'</p>|</li>|<br\s*/?>',
    caseSensitive: false,
  );
  static final RegExp _htmlTagRegex = RegExp(
    r'<[^>]*>',
    multiLine: true,
    caseSensitive: false,
  );
  static final RegExp _htmlPageAnnotationRegex = RegExp(
    r'(<|&lt;)\s*\d+-\d+\s*(>|&gt;)',
    caseSensitive: false,
  );
  static final RegExp _horizontalSpacesRegex = RegExp(r'[ \t]{2,}');

  /// Thoroughly sanitizes Tafsir, Translation, or rich Quranic explanation text
  /// by stripping HTML tags, superscript footnotes, digitized page numbers, HTML entities,
  /// and invisible formatting characters.
  static String cleanTafsirOrHtml(String htmlString) {
    if (htmlString.isEmpty) return '';

    // 1. Remove superscript footnotes completely: <sup foot_note=123>1</sup>
    String text = htmlString.replaceAll(_htmlSupRegex, '');

    // 2. Replace block tags with newlines to prevent words from squishing
    text = text.replaceAll(_htmlBlockTagRegex, '\n\n');

    // 3. Remove all other HTML tags
    text = text.replaceAll(_htmlTagRegex, '');

    // 4. Remove printed page number annotations from digitized texts e.g. < 1-599 > or &lt; 1-599 &gt;
    text = text.replaceAll(_htmlPageAnnotationRegex, '');

    // 5. Replace HTML entities and preserve poetry spaces
    text = text
        .replaceAll('&nbsp;', ' ')
        .replaceAll('&quot;', '"')
        .replaceAll('&#39;', "'")
        .replaceAll('&amp;', '&')
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>');
    text = text.replaceAll('\\"', '"').replaceAll("\\'", "'");

    // 6. Remove invisible unicode characters and fix non-breaking spaces
    text = text
        .replaceAll('\u200d', '')
        .replaceAll('\u200c', '')
        .replaceAll('\u200f', '')
        .replaceAll('\u200e', '')
        .replaceAll('\xa0', ' ');

    // 7. Normalize excessive spaces while preserving clean line breaks
    return text.replaceAll(_horizontalSpacesRegex, ' ').trim();
  }

  static String stripHtml(String text) {
    return cleanTafsirOrHtml(text);
  }

  static ({int surah, int ayah})? parseVerseKey(String key) {
    final parts = key.split(':');
    if (parts.length != 2) return null;
    final surah = int.tryParse(parts[0]);
    final ayah = int.tryParse(parts[1]);
    if (surah == null || ayah == null) return null;
    return (surah: surah, ayah: ayah);
  }

  static int verseKeyToVerseId(String key) {
    final parts = parseVerseKey(key);
    if (parts == null) return 0;
    return parts.surah * 1000 + parts.ayah;
  }

  static String verseIdToVerseKey(int id) {
    final surah = id ~/ 1000;
    final ayah = id % 1000;
    return '$surah:$ayah';
  }
}

extension ArabicDigitsStringX on String {
  /// Converts all English digits in a string to Arabic-Indic digits.
  String get toArabicDigits =>
      ArabicTextUtils.convertEnglishToArabicDigits(this);
}

extension ArabicDigitsIntX on int {
  /// Converts the integer to a string with Arabic-Indic digits.
  String get toArabicDigits => ArabicTextUtils.toArabicDigits(this);
}
