import 'package:material_ui/material_ui.dart';

import '../../../../../core/constants/reciter_catalog.dart';
import '../../../../../core/network/audio_download_manager.dart';
import '../../../domain/entities/video_enums.dart';
import 'video_all_reciters_modal.dart';

/// Shared state, downloaded MP3Quran discovery, category switching, and reciter
/// fallback logic for Video Studio reciter selectors across Mobile, Tablet,
/// Desktop, and Web. Platform widgets keep their own `build()` trees untouched.
mixin VideoReciterSelectorLogicMixin<T extends StatefulWidget> on State<T> {
  String get selectorSelectedReciter;
  String? get selectorSelectedCategory;
  VideoTextDisplayMode get selectorDisplayMode;
  int? get selectorSurahNumber;
  void Function(String name, String category, String path)
  get selectorOnReciterSelected;

  /// Whether to inspect locally downloaded MP3Quran reciters on disk (disabled
  /// on Web where disk caching does not apply).
  bool get loadDownloadedMp3Quran => true;

  /// Whether "View All Reciters" opens as a Dialog (Tablet/Desktop/Web) vs
  /// BottomSheet (Mobile).
  bool get useDialogForAllReciters => true;

  late String activeCategory;
  Set<String> _downloadedMp3QuranPaths = const {};
  bool _isLoadingDownloaded = false;
  int? _lastLoadedSurahNumber;
  int _loadGeneration = 0;

  Map<String, List<Map<String, String>>> get recitersByCategory =>
      ReciterCatalog.getVideoRecitersByCategory(
        selectorDisplayMode,
        surahNumber: selectorSurahNumber,
        downloadedMp3QuranPaths: loadDownloadedMp3Quran
            ? _downloadedMp3QuranPaths
            : const {},
      );

  @override
  void initState() {
    super.initState();
    activeCategory = selectorSelectedCategory ?? ReciterCatalog.defaultCategory;
    _lastLoadedSurahNumber = selectorSurahNumber;
    if (loadDownloadedMp3Quran) {
      _isLoadingDownloaded = selectorSurahNumber != null;
      _loadDownloadedReciters();
    }
  }

  @override
  void didUpdateWidget(covariant T oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (selectorSelectedCategory != null) {
      activeCategory = selectorSelectedCategory!;
    }
    if (loadDownloadedMp3Quran &&
        selectorSurahNumber != _lastLoadedSurahNumber) {
      _lastLoadedSurahNumber = selectorSurahNumber;
      _downloadedMp3QuranPaths = const {};
      _isLoadingDownloaded = selectorSurahNumber != null;
      _loadDownloadedReciters();
    }
  }

  Future<void> _loadDownloadedReciters() async {
    final generation = ++_loadGeneration;
    final requestedSurah = selectorSurahNumber;
    if (requestedSurah == null) return;
    Set<String> downloaded = const {};
    try {
      downloaded = await AudioDownloadManager().getDownloadedSurahReciterPaths(
        requestedSurah,
      );
    } catch (_) {
      downloaded = const {};
    }
    if (mounted &&
        generation == _loadGeneration &&
        selectorSurahNumber == requestedSurah) {
      setState(() {
        _downloadedMp3QuranPaths = downloaded;
        _isLoadingDownloaded = false;
      });
    }
  }

  void showAllRecitersModal(BuildContext context) {
    final isEn = Localizations.localeOf(context).languageCode != 'ar';
    void onPicked(String name, String category, String path) {
      setState(() {
        activeCategory = category;
      });
      selectorOnReciterSelected(name, category, path);
    }

    if (useDialogForAllReciters) {
      VideoAllRecitersModal.showAsDialog(
        context: context,
        recitersByCategory: recitersByCategory,
        initialCategory: activeCategory,
        selectedReciter: selectorSelectedReciter,
        isEn: isEn,
        onReciterSelected: onPicked,
      );
    } else {
      VideoAllRecitersModal.show(
        context: context,
        recitersByCategory: recitersByCategory,
        initialCategory: activeCategory,
        selectedReciter: selectorSelectedReciter,
        isEn: isEn,
        onReciterSelected: onPicked,
      );
    }
  }

  void selectReciterCategory(String category) {
    if (activeCategory == category) return;
    setState(() {
      activeCategory = category;
    });
    final reciters = recitersByCategory[category] ?? const [];
    if (reciters.isEmpty) return;

    final matchingInCat = reciters
        .where((r) => r['name'] == selectorSelectedReciter)
        .firstOrNull;
    final selected = matchingInCat ?? reciters.first;
    selectorOnReciterSelected(selected['name']!, category, selected['path']!);
  }

  /// Resolves the reciters for [activeCategory] and schedules a safe fallback
  /// if the currently selected reciter is unsupported for this Surah/mode.
  List<Map<String, String>> resolveCurrentRecitersAndScheduleFallback() {
    final currentReciters = recitersByCategory[activeCategory] ?? const [];
    final isSelectedAvailable = currentReciters.any(
      (r) => r['name'] == selectorSelectedReciter,
    );
    if (!_isLoadingDownloaded &&
        !isSelectedAvailable &&
        currentReciters.isNotEmpty &&
        activeCategory == (selectorSelectedCategory ?? activeCategory)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          final fallback = currentReciters.first;
          selectorOnReciterSelected(
            fallback['name']!,
            activeCategory,
            fallback['path']!,
          );
        }
      });
    }
    return currentReciters;
  }
}
