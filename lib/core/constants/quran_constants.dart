class QuranConstants {
  const QuranConstants._();

  static const int totalVerses = 6236;
  static const int totalSurahs = 114;
  static const int totalPages = 604;
  static const int linesPerPage = 15;

  /// Max verses to look backward when searching for a grouped tafsir entry.
  /// Must be > 20 to handle Ibn Kathir EN groups (e.g. 2:177→2:197 = 20 gap).
  static const int tafsirGroupLookbackWindow = 50;

  static const Set<int> bundledTafsirIds = {16}; // Muyassar bundled
  static const Set<int> arabicTafsirIds = {16, 14, 91, 15, 90, 93, 94};
  static const Set<int> englishTafsirIds = {169, 168, 817};
  static const Set<int> indonesianTafsirIds = {
    16,
    14,
    91,
    15,
    90,
    93,
    94,
    169,
    168,
    817,
  };
  static const Set<int> downloadableTafsirIds = {
    14,
    91,
    15,
    90,
    93,
    94,
    169,
    168,
    817,
  };
  static const int defaultTafsirId = 16;
  static const int defaultTranslationId = 20; // Saheeh International (EN)
  static const int indonesianKemenagTranslationId = 33; // Kemenag (ID)
  static const int indonesianComplexTranslationId =
      134; // King Fahad Complex (ID)
  static const int defaultIndonesianTranslationId = 33;
  static const String preferredTranslationIdKey = 'preferred_translation_id';

  /// Returns the appropriate default translation resource ID based on active language code.
  static int defaultTranslationIdForLocale(String languageCode) {
    if (languageCode == 'id') return defaultIndonesianTranslationId;
    return defaultTranslationId;
  }

  /// Returns the appropriate default tafsir resource ID based on active language code.
  static int defaultTafsirIdForLocale(String languageCode) {
    if (languageCode == 'en') return 169;
    return defaultTafsirId;
  }

  /// Checks whether [resourceId] is a valid Tafsir option for [languageCode].
  static bool isValidTafsirForLocale(int resourceId, String languageCode) {
    if (languageCode == 'en') return englishTafsirIds.contains(resourceId);
    if (languageCode == 'id') return indonesianTafsirIds.contains(resourceId);
    return arabicTafsirIds.contains(resourceId);
  }

  /// Resolves the user's preferred Tafsir ID for [languageCode], migrating a
  /// valid legacy `tafsir_id` into `tafsir_id_<lang>` on app upgrades instead
  /// of resetting it to the default.
  static int resolveTafsirIdForLocale({
    required int? localeSpecificId,
    required int? legacyGlobalId,
    required String languageCode,
  }) {
    if (localeSpecificId != null &&
        isValidTafsirForLocale(localeSpecificId, languageCode)) {
      return localeSpecificId;
    }
    if (legacyGlobalId != null &&
        isValidTafsirForLocale(legacyGlobalId, languageCode)) {
      return legacyGlobalId;
    }
    return defaultTafsirIdForLocale(languageCode);
  }

  static const int tafsirDownloadConcurrency = 2;
  static const int tafsirMaxRetries = 3;
  static const int tafsirPerPage = 20;
}
