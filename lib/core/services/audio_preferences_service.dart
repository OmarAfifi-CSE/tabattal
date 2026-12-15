import 'package:shared_preferences/shared_preferences.dart';

import '../network/audio_download_manager.dart';

/// Persists audio playback preferences: reciter, category, speed, repeat.
class AudioPreferencesService {
  static const String _keyCategory = 'audio_category';
  static const String _keyReciter = 'audio_reciter';
  static const String _keyRepeatCount = 'audio_repeat_count';
  static const String _keyLastPage = 'last_read_page'; // For saving last page
  static const String _keyLocale = 'app_locale';
  static const String _keyPlayOnce = 'audio_play_once';
  static const String _keyVolume = 'audio_app_volume';
  static const String _keyFavoriteReciters = 'audio_favorite_reciters';

  static const String defaultCategory = 'مرتل';
  static const String defaultReciter = 'محمد صديق المنشاوي';
  static const List<String> defaultFavoriteReciters = [
    'محمد صديق المنشاوي',
    'محمود خليل الحصري',
    'عبد الباسط عبد الصمد',
    'ماهر المعيقلي',
    'أحمد العجمي',
  ];
  static const int defaultRepeatCount =
      0; // 0 = continue reading, -1 = infinite, >0 = count
  static const double defaultVolume = 1.0;

  final SharedPreferences _prefs;

  AudioPreferencesService._(this._prefs);

  static Future<AudioPreferencesService> create() async {
    final prefs = await SharedPreferences.getInstance();
    return AudioPreferencesService._(prefs);
  }

  static const Set<String> supportedLocales = {'ar', 'en', 'id'};

  String? _safeString(String key) {
    final raw = _prefs.get(key);
    return raw is String ? raw : null;
  }

  int? _safeInt(String key) {
    final raw = _prefs.get(key);
    return raw is int ? raw : null;
  }

  bool? _safeBool(String key) {
    final raw = _prefs.get(key);
    return raw is bool ? raw : null;
  }

  double? _safeDouble(String key) {
    final raw = _prefs.get(key);
    if (raw is double) return raw;
    if (raw is int) return raw.toDouble();
    return null;
  }

  String get category {
    final saved = _safeString(_keyCategory) ?? defaultCategory;
    // Validate: make sure category still exists in reciterCategories
    if (AudioDownloadManager.reciterCategories.containsKey(saved)) return saved;
    return defaultCategory;
  }

  String get reciter {
    final saved = _safeString(_keyReciter) ?? defaultReciter;
    // Validate: make sure reciter belongs to the saved category
    final cat = AudioDownloadManager.reciterCategories[category];
    if (cat != null && cat.containsKey(saved)) return saved;
    // fallback: first reciter in category
    return AudioDownloadManager.reciterCategories[category]!.keys.first;
  }

  int get repeatCount => _safeInt(_keyRepeatCount) ?? defaultRepeatCount;
  int get lastReadPage => (_safeInt(_keyLastPage) ?? 1).clamp(1, 604);

  Future<void> saveCategory(String category) async {
    await _prefs.setString(_keyCategory, category);
  }

  Future<void> saveReciter(String reciter) async {
    await _prefs.setString(_keyReciter, reciter);
  }

  Future<void> saveRepeatCount(int count) async {
    await _prefs.setInt(_keyRepeatCount, count);
  }

  Future<void> saveLastReadPage(int page) async {
    await _prefs.setInt(_keyLastPage, page.clamp(1, 604));
  }

  String get appLocale {
    final saved = _safeString(_keyLocale);
    if (saved != null && supportedLocales.contains(saved)) return saved;
    return 'ar';
  }

  Future<void> saveAppLocale(String languageCode) async {
    final safeCode = supportedLocales.contains(languageCode)
        ? languageCode
        : 'ar';
    await _prefs.setString(_keyLocale, safeCode);
  }

  bool get playOnce => _safeBool(_keyPlayOnce) ?? false;

  Future<void> savePlayOnce(bool value) async {
    await _prefs.setBool(_keyPlayOnce, value);
  }

  double get volume {
    final raw = _safeDouble(_keyVolume) ?? defaultVolume;
    return raw.isFinite ? raw.clamp(0.0, 1.0).toDouble() : defaultVolume;
  }

  Future<void> saveVolume(double volume) async {
    if (!volume.isFinite) return;
    await _prefs.setDouble(_keyVolume, volume.clamp(0.0, 1.0).toDouble());
  }

  List<String> get favoriteReciters {
    final raw = _prefs.get(_keyFavoriteReciters);
    if (raw is List) {
      return raw.whereType<String>().toList();
    }
    return defaultFavoriteReciters;
  }

  Future<void> toggleFavoriteReciter(String reciter) async {
    final list = List<String>.from(favoriteReciters);
    if (list.contains(reciter)) {
      list.remove(reciter);
    } else {
      list.add(reciter);
    }
    await _prefs.setStringList(_keyFavoriteReciters, list);
  }

  bool isFavoriteReciter(String reciter) {
    return favoriteReciters.contains(reciter);
  }
}
