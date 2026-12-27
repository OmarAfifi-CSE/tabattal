import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../../features/quran_audio/data/services/surah_audio_timing_service.dart';
import '../constants/quran_metadata.dart';
import '../constants/reciter_catalog.dart';

class ActiveSurahDownloadTask {
  final String key;
  final CancelToken cancelToken;
  final Completer<void> completion = Completer<void>();
  Object? error;
  StackTrace? stackTrace;
  double progress;
  final StreamController<double> _progressController =
      StreamController<double>.broadcast();

  Stream<double> get progressStream => _progressController.stream;

  ActiveSurahDownloadTask({
    required this.key,
    required this.cancelToken,
    this.progress = 0.0,
  });
}

class AudioDownloadManager {
  static final RegExp _unsafePathCharsRegex = RegExp(r'[^a-zA-Z0-9_-]');
  static final RegExp _contentRangeTotalRegex = RegExp(r'/(\d+)');

  final Dio _dio;
  final SurahAudioTimingService _timingService;
  final Future<Directory> Function()? _directoryProvider;
  final Future<Directory> Function()? _legacyWindowsDirectoryProvider;

  // Cached total audio sizes per surah (bytes) to compute accurate progress
  final Map<String, int> _surahTotalSizes = {};

  // Centralized active ongoing surah download tasks across the app lifecycle
  static final Map<String, ActiveSurahDownloadTask> _activeSurahDownloads = {};

  /// Monotonically incremented whenever a local surah download completes or is
  /// deleted so lightweight badges can refresh without polling every build().
  static final ValueNotifier<int> localFilesVersion = ValueNotifier<int>(0);

  static bool isSurahDownloadingStatic(
    String category,
    String reciterKey,
    int surah,
  ) {
    final task = _activeSurahDownloads['$category|$reciterKey|$surah'];
    return task != null && !task.cancelToken.isCancelled;
  }

  bool isSurahDownloading(String category, String reciterKey, int surah) {
    final task = _activeSurahDownloads[_surahKey(category, reciterKey, surah)];
    return task != null && !task.cancelToken.isCancelled;
  }

  double getActiveSurahDownloadProgress(
    String category,
    String reciterKey,
    int surah,
  ) =>
      _activeSurahDownloads[_surahKey(category, reciterKey, surah)]?.progress ??
      0.0;

  Stream<double>? getSurahDownloadProgressStream(
    String category,
    String reciterKey,
    int surah,
  ) => _activeSurahDownloads[_surahKey(category, reciterKey, surah)]
      ?.progressStream;

  void cancelSurahDownload(String category, String reciterKey, int surah) {
    final key = _surahKey(category, reciterKey, surah);
    final task = _activeSurahDownloads[key];
    if (task != null && !task.cancelToken.isCancelled) {
      task.cancelToken.cancel();
    }
  }

  static CancelToken? _activeBatchCancelToken;
  static String? _activeBatchCategory;
  static String? _activeBatchReciter;
  static int? _activeBatchSurah;
  static bool _isBatchRunning = false;
  static Completer<void>? _activeBatchCompletion;
  static int _batchRequestEpoch = 0;
  static String? _pendingBatchCategory;
  static String? _pendingBatchReciter;

  /// Incremented whenever batch download starts, advances, completes, or cancels
  /// so UI managers across breakpoints/re-entries stay synced without stale futures.
  static final ValueNotifier<int> batchStateVersion = ValueNotifier<int>(0);

  static bool isBatchDownloadingStatic(String category, String reciterKey) =>
      (_isBatchRunning &&
          _activeBatchCategory == category &&
          _activeBatchReciter == reciterKey) ||
      (_pendingBatchCategory == category && _pendingBatchReciter == reciterKey);

  bool isBatchDownloading(String category, String reciterKey) =>
      (_isBatchRunning &&
          _activeBatchCategory == category &&
          _activeBatchReciter == reciterKey) ||
      (_pendingBatchCategory == category && _pendingBatchReciter == reciterKey);

  bool get isAnyBatchDownloading =>
      _isBatchRunning || _pendingBatchCategory != null;

  int? activeBatchSurahFor(String category, String reciterKey) =>
      (_isBatchRunning &&
          _activeBatchCategory == category &&
          _activeBatchReciter == reciterKey)
      ? _activeBatchSurah
      : null;

  void cancelBatchDownload() {
    _batchRequestEpoch++;
    _pendingBatchCategory = null;
    _pendingBatchReciter = null;
    _activeBatchCancelToken?.cancel('Batch download cancelled');
    final activeSurah = _activeBatchSurah;
    final cat = _activeBatchCategory;
    final rec = _activeBatchReciter;
    _activeBatchCancelToken = null;
    _isBatchRunning = false;
    _activeBatchCategory = null;
    _activeBatchReciter = null;
    _activeBatchSurah = null;
    if (activeSurah != null && cat != null && rec != null) {
      cancelSurahDownload(cat, rec, activeSurah);
    }
    batchStateVersion.value++;
  }

  Future<void> startBatchDownload(
    String category,
    String reciterKey, {
    void Function(int surah, double progress)? onSurahProgress,
    void Function(bool success, int failedCount)? onCompleted,
  }) async {
    if (kIsWeb) {
      onCompleted?.call(false, 0);
      return;
    }
    if (isBatchDownloading(category, reciterKey) || _isBatchRunning) {
      onCompleted?.call(false, 0);
      return;
    }

    final int myEpoch = ++_batchRequestEpoch;
    _pendingBatchCategory = category;
    _pendingBatchReciter = reciterKey;
    batchStateVersion.value++;

    while (_activeBatchCompletion != null) {
      final draining = _activeBatchCompletion!;
      await draining.future.catchError((_) {});
      if (myEpoch != _batchRequestEpoch) {
        onCompleted?.call(false, 0);
        return;
      }
      if (identical(_activeBatchCompletion, draining)) break;
    }
    if (_isBatchRunning || myEpoch != _batchRequestEpoch) {
      if (myEpoch == _batchRequestEpoch) {
        _pendingBatchCategory = null;
        _pendingBatchReciter = null;
        batchStateVersion.value++;
      }
      onCompleted?.call(false, 0);
      return;
    }

    _pendingBatchCategory = null;
    _pendingBatchReciter = null;
    _isBatchRunning = true;
    _activeBatchCategory = category;
    _activeBatchReciter = reciterKey;
    _activeBatchSurah = null;
    final batchToken = CancelToken();
    _activeBatchCancelToken = batchToken;
    final completion = Completer<void>();
    _activeBatchCompletion = completion;
    batchStateVersion.value++;

    int failedCount = 0;
    try {
      for (int surah = 1; surah <= 114; surah++) {
        if (batchToken.isCancelled || !_isBatchRunning) break;

        final numAyahs = QuranMetadata.surahLengths[surah - 1];
        final isDownloaded = await isSurahDownloaded(
          category,
          reciterKey,
          surah,
          numAyahs,
        );
        if (isDownloaded) continue;

        _activeBatchSurah = surah;
        batchStateVersion.value++;
        try {
          await downloadSurah(
            category,
            reciterKey,
            surah,
            numAyahs,
            onProgress: (p) => onSurahProgress?.call(surah, p),
          );
        } catch (e) {
          if (batchToken.isCancelled) break;
          failedCount++;
        } finally {
          if (_activeBatchSurah == surah) {
            _activeBatchSurah = null;
          }
        }
      }
    } finally {
      final wasCancelled = batchToken.isCancelled;
      if (identical(_activeBatchCancelToken, batchToken)) {
        _isBatchRunning = false;
        _activeBatchCategory = null;
        _activeBatchReciter = null;
        _activeBatchSurah = null;
        _activeBatchCancelToken = null;
      }
      if (identical(_activeBatchCompletion, completion)) {
        _activeBatchCompletion = null;
      }
      if (!completion.isCompleted) {
        completion.complete();
      }
      batchStateVersion.value++;
      onCompleted?.call(!wasCancelled, failedCount);
    }
  }

  String _surahKey(String category, String reciterKey, int surah) =>
      '$category|$reciterKey|$surah';

  AudioDownloadManager({
    Dio? dio,
    SurahAudioTimingService? timingService,
    this._directoryProvider,
    @visibleForTesting this._legacyWindowsDirectoryProvider,
  }) : _dio = dio ?? Dio(),
       _timingService = timingService ?? SurahAudioTimingService(dio: dio);

  // Active prefetch tasks to avoid duplicate downloads.
  // Keyed by category + reciter + verse: the same verseId exists under every
  // reciter directory with different bytes, so keying by verseId alone would
  // hand reciter B the file downloaded for reciter A.
  final Map<String, Future<String>> _activePrefetches = {};

  String _prefetchKey(String category, String reciterKey, int verseId) =>
      '$category|$reciterKey|$verseId';

  /// Grouped Mapping of recitation styles to backend paths
  static Map<String, Map<String, String>> get reciterCategories =>
      ReciterCatalog.reciterCategories;

  /// Helper to get the flat reciter path from any category
  static String getReciterPath(String categoryName, String reciterName) =>
      ReciterCatalog.getReciterPath(categoryName, reciterName);

  /// Returns the base directory for a specific reciter
  Future<String> getReciterDirectory(String category, String reciterKey) async {
    if (kIsWeb) return ''; // Not supported on web
    final Directory dir;
    final provider = _directoryProvider;
    if (provider != null) {
      dir = await provider();
    } else if (!kIsWeb && Platform.isWindows) {
      dir = await getApplicationSupportDirectory();
    } else {
      dir = await getApplicationDocumentsDirectory();
    }
    final reciterPath = getReciterPath(category, reciterKey);
    final targetDir = Directory('${dir.path}/audio/$reciterPath');
    if (!await targetDir.exists()) {
      await targetDir.create(recursive: true);
    }
    return targetDir.path;
  }

  Future<Directory?> _resolveLegacyWindowsAudioRoot() async {
    if (kIsWeb || !Platform.isWindows) return null;
    if (_legacyWindowsDirectoryProvider != null) {
      return _legacyWindowsDirectoryProvider();
    }
    if (_directoryProvider != null) return null;
    try {
      return await getApplicationDocumentsDirectory();
    } catch (_) {
      return null;
    }
  }

  /// Atomically migrates a legacy audio file to [targetPath] using a unique
  /// temp file + rename so concurrent calls or interrupted copies can never
  /// collide or leave a truncated `.mp3`.
  Future<String> _migrateLegacyFileAtomically(
    File legacyFile,
    String targetPath,
  ) async {
    final tempTarget = File(
      '$targetPath.${DateTime.now().microsecondsSinceEpoch}.mig',
    );
    try {
      await legacyFile.copy(tempTarget.path);
      await tempTarget.rename(targetPath);
      await _deleteWithWindowsLockRetry(legacyFile);
      return targetPath;
    } catch (_) {
      await _deleteWithWindowsLockRetry(tempTarget);
      final migrated = File(targetPath);
      if (await migrated.exists() && (await migrated.length()) > 0) {
        return targetPath;
      }
      return legacyFile.path;
    }
  }

  /// Returns the local path for a specific verse if it exists, otherwise null
  Future<String?> getLocalVersePath(
    String category,
    String reciterKey,
    int verseId,
  ) async {
    if (kIsWeb) return null;
    final dirPath = await getReciterDirectory(category, reciterKey);
    final file = File('$dirPath/$verseId.mp3');
    if (await file.exists() && (await file.length()) > 0) {
      return file.path;
    }
    // Backward-compatibility fallback for Windows: check previous Documents location
    final legacyRoot = await _resolveLegacyWindowsAudioRoot();
    if (legacyRoot != null) {
      try {
        final reciterPath = getReciterPath(category, reciterKey);
        final legacyFile = File(
          '${legacyRoot.path}/audio/$reciterPath/$verseId.mp3',
        );
        if (await legacyFile.exists() && (await legacyFile.length()) > 0) {
          return await _migrateLegacyFileAtomically(legacyFile, file.path);
        }
      } catch (_) {}
    }
    return null;
  }

  /// Returns the local path for a full surah audio file if it exists, otherwise null
  Future<String?> getLocalSurahPath(
    String category,
    String reciterKey,
    int surah,
  ) async {
    if (kIsWeb) return null;
    final dirPath = await getReciterDirectory(category, reciterKey);
    final surahStr = surah.toString().padLeft(3, '0');
    final file = File('$dirPath/$surahStr.mp3');
    if (await file.exists() && (await file.length()) > 0) {
      return file.path;
    }
    final fileAlt = File('$dirPath/$surah.mp3');
    if (await fileAlt.exists() && (await fileAlt.length()) > 0) {
      return fileAlt.path;
    }
    // Backward-compatibility fallback for Windows: migrate full surahs
    // downloaded by older versions under Documents/audio into AppData.
    final legacyRoot = await _resolveLegacyWindowsAudioRoot();
    if (legacyRoot != null) {
      try {
        final reciterPath = getReciterPath(category, reciterKey);
        final legacyPrimary = File(
          '${legacyRoot.path}/audio/$reciterPath/$surahStr.mp3',
        );
        if (await legacyPrimary.exists() &&
            (await legacyPrimary.length()) > 0) {
          return await _migrateLegacyFileAtomically(legacyPrimary, file.path);
        }
        final legacyAlt = File(
          '${legacyRoot.path}/audio/$reciterPath/$surah.mp3',
        );
        if (await legacyAlt.exists() && (await legacyAlt.length()) > 0) {
          return await _migrateLegacyFileAtomically(legacyAlt, file.path);
        }
      } catch (_) {}
    }
    return null;
  }

  /// Returns all reciter paths that have this surah downloaded locally on disk
  Future<Set<String>> getDownloadedSurahReciterPaths(int surahNumber) async {
    if (kIsWeb) return const {};
    final Directory baseDir;
    final provider = _directoryProvider;
    if (provider != null) {
      baseDir = await provider();
    } else if (!kIsWeb && Platform.isWindows) {
      baseDir = await getApplicationSupportDirectory();
    } else {
      baseDir = await getApplicationDocumentsDirectory();
    }

    final audioDir = Directory('${baseDir.path}/audio');
    final surahStr = surahNumber.toString().padLeft(3, '0');
    final downloadedPaths = <String>{};

    Future<void> scanAudioDir(Directory rootAudioDir, Directory dir) async {
      if (!await dir.exists()) return;
      try {
        final rootPrefix = rootAudioDir.path.endsWith(Platform.pathSeparator)
            ? rootAudioDir.path
            : '${rootAudioDir.path}${Platform.pathSeparator}';
        await for (final entity in dir.list(followLinks: false)) {
          if (entity is Directory) {
            final folderName = entity.uri.pathSegments
                .where((s) => s.isNotEmpty)
                .lastOrNull;
            if (folderName == 'streaming_cache') continue;

            var relPath = entity.path.startsWith(rootPrefix)
                ? entity.path.substring(rootPrefix.length)
                : (folderName ?? '');
            relPath = relPath.replaceAll('\\', '/');

            if (relPath.isNotEmpty &&
                !downloadedPaths.contains(relPath) &&
                ReciterCatalog.isMp3QuranReciter(relPath)) {
              final file1 = File('${entity.path}/$surahStr.mp3');
              final file2 = File('${entity.path}/$surahNumber.mp3');
              if ((await file1.exists() && await file1.length() > 0) ||
                  (await file2.exists() && await file2.length() > 0)) {
                downloadedPaths.add(relPath);
              }
            }

            await scanAudioDir(rootAudioDir, entity);
          }
        }
      } catch (_) {}
    }

    await scanAudioDir(audioDir, audioDir);

    final legacyRoot = await _resolveLegacyWindowsAudioRoot();
    if (legacyRoot != null) {
      try {
        final legacyAudioDir = Directory('${legacyRoot.path}/audio');
        await scanAudioDir(legacyAudioDir, legacyAudioDir);
      } catch (_) {}
    }

    return downloadedPaths;
  }

  /// Retrieves or precaches a surah audio file into the local fast streaming cache.
  /// For short surahs (or already cached surahs), this eliminates audio stutter/discontinuity
  /// on ExoPlayer/Android by converting small remote HTTP streams into local FileDataSources.
  Future<String?> getOrPrecacheStreamingSurah({
    required String category,
    required String reciterKey,
    required int surahNumber,
    required String remoteUrl,
    Duration timeout = const Duration(seconds: 4),
  }) async {
    if (kIsWeb) return null;

    // 1. Fast Bailout: Only genuinely tiny surahs (< 1.2 MB: Surah 1 and Surahs 90-114)
    // require pre-caching to eliminate ExoPlayer's EOF discontinuity race.
    // Medium and long surahs (Surahs 2-89, even those with <50 ayahs like Qaf or Al-Hujurat)
    // are 8-15 MB long; they stream directly via HTTP and start playback instantly (<1s)
    // while continuing to buffer seamlessly in the background.
    final isTinySurah =
        surahNumber == 1 || (surahNumber >= 90 && surahNumber <= 114);
    if (!isTinySurah) return null;

    File? tempFile;
    try {
      final cacheDir = await getTemporaryDirectory();
      if (cacheDir.path.isEmpty || cacheDir.path == '.') return null;

      final streamingDir = Directory('${cacheDir.path}/streaming_cache');
      if (!await streamingDir.exists()) {
        await streamingDir.create(recursive: true);
      }

      final surahStr = surahNumber.toString().padLeft(3, '0');
      final recPath = getReciterPath(category, reciterKey);
      final sanitizedRec = recPath.replaceAll(_unsafePathCharsRegex, '_');
      final cachedFilePath =
          '${streamingDir.path}/${sanitizedRec}_$surahStr.mp3';
      final cachedFile = File(cachedFilePath);

      // 2. If already cached and valid (>1KB), return immediately
      if (await cachedFile.exists() && (await cachedFile.length()) > 1024) {
        return cachedFilePath;
      }

      // 3. Isolated download with unique timestamp to prevent race collisions on rapid taps
      final tempSavePath =
          '$cachedFilePath.${DateTime.now().microsecondsSinceEpoch}.temp';
      tempFile = File(tempSavePath);

      await _dio.download(
        remoteUrl,
        tempSavePath,
        options: Options(receiveTimeout: timeout, sendTimeout: timeout),
      );

      if (await tempFile.exists()) {
        final len = await tempFile.length();
        if (len > 1024) {
          if (await cachedFile.exists()) {
            try {
              await cachedFile.delete();
            } catch (_) {}
          }
          await tempFile.rename(cachedFilePath);
          return cachedFilePath;
        } else {
          try {
            await tempFile.delete();
          } catch (_) {}
        }
      }
    } catch (_) {
      // Pre-cache failed or timed out; fall back seamlessly to remote streaming
    } finally {
      if (tempFile != null && await tempFile.exists()) {
        try {
          await tempFile.delete();
        } catch (_) {}
      }
    }
    return null;
  }

  /// Constructs the EveryAyah backend URL for a verse or Basmalah.
  static String getEveryAyahUrl(
    String category,
    String reciterKey,
    int surah,
    int ayah,
  ) {
    final reciterPath = getReciterPath(category, reciterKey);

    // Basmalah for any reciter (represented as ayah == 0):
    if (ayah == 0) {
      return 'https://everyayah.com/data/$reciterPath/001001.mp3';
    }

    final surahStr = surah.toString().padLeft(3, '0');
    final ayahStr = ayah.toString().padLeft(3, '0');
    return 'https://everyayah.com/data/$reciterPath/$surahStr$ayahStr.mp3';
  }

  /// Returns the local path for a specific verse if it exists, otherwise null
  Future<String> getVerseAudioPath(
    String category,
    String reciterKey,
    int surah,
    int ayah,
  ) async {
    final url = getEveryAyahUrl(category, reciterKey, surah, ayah);

    if (kIsWeb) return url;

    final dirPath = await getReciterDirectory(category, reciterKey);
    final verseId = surah * 1000 + ayah;
    final savePath = '$dirPath/$verseId.mp3';
    final file = File(savePath);

    if (await file.exists() && (await file.length()) > 0) {
      return savePath;
    }

    return url;
  }

  /// Downloads a specific verse audio file
  Future<String> downloadVerse(
    String category,
    String reciterKey,
    int surah,
    int ayah,
    Function(double)? onProgress, {
    CancelToken? cancelToken,
  }) async {
    final url = getEveryAyahUrl(category, reciterKey, surah, ayah);

    if (kIsWeb) return url;

    final dirPath = await getReciterDirectory(category, reciterKey);
    final verseId = surah * 1000 + ayah;
    final savePath = '$dirPath/$verseId.mp3';
    final tempPath = '$savePath.temp';

    // If it already exists and is not a temp file, return
    final saveFile = File(savePath);
    if (await saveFile.exists() && (await saveFile.length()) > 0) {
      if (onProgress != null) onProgress(1.0);
      return savePath;
    }

    if (cancelToken?.isCancelled == true) {
      throw DioException(
        requestOptions: RequestOptions(path: url),
        type: DioExceptionType.cancel,
      );
    }

    // Check if we are already downloading this exact verse file
    final prefetchKey = _prefetchKey(category, reciterKey, verseId);
    if (_activePrefetches.containsKey(prefetchKey)) {
      final existing = await _activePrefetches[prefetchKey]!;
      // A background prefetch swallows its own errors into ''; never hand
      // that back as a path — fall through to a real download attempt below.
      if (existing.isNotEmpty) return existing;
    }

    // Register active download. Attach a silent error handler immediately so
    // a failure with no second waiter yet never surfaces as an unhandled
    // async error (Dart reports completeError futures without any listener).
    // Real waiters still receive the error normally through their own await.
    final completer = Completer<String>();
    _activePrefetches[prefetchKey] = completer.future;
    // ignore: discarded_futures
    _activePrefetches[prefetchKey]!.then((_) {}, onError: (_) {});

    try {
      await _dio.download(
        url,
        tempPath,
        cancelToken: cancelToken,
        onReceiveProgress: (received, total) {
          if (total != -1 && onProgress != null) {
            onProgress(received / total);
          }
        },
      );

      // Rename temp file to actual file atomically
      final tempFile = File(tempPath);
      if (await tempFile.exists()) {
        await tempFile.rename(savePath);
      }

      _activePrefetches.remove(prefetchKey);
      completer.complete(savePath);
      return savePath;
    } catch (e) {
      // Clean up partial temp file if download failed
      final tempFile = File(tempPath);
      if (await tempFile.exists()) {
        try {
          await tempFile.delete();
        } catch (_) {}
      }
      _activePrefetches.remove(prefetchKey);
      completer.completeError(e);
      if (e is DioException && CancelToken.isCancel(e)) {
        rethrow;
      }
      throw Exception(
        'Failed to download audio for Surah $surah Ayah $ayah: $e',
      );
    }
  }

  /// Checks if an entire Surah is already downloaded locally
  Future<bool> isSurahDownloaded(
    String category,
    String reciterKey,
    int surah,
    int numAyahs,
  ) async {
    if (kIsWeb) return false;
    final path = await getLocalSurahPath(category, reciterKey, surah);
    return path != null;
  }

  Future<void> _deleteWithWindowsLockRetry(File file) async {
    try {
      if (await file.exists()) {
        await file.delete();
      }
    } catch (_) {
      await Future<void>.delayed(const Duration(milliseconds: 60));
      try {
        if (await file.exists()) {
          await file.delete();
        }
      } catch (_) {}
    }
  }

  /// Deletes all downloaded audio for a specific surah
  Future<void> deleteSurah(
    String category,
    String reciterKey,
    int surah,
    int numAyahs,
  ) async {
    if (kIsWeb) return;
    final dirPath = await getReciterDirectory(category, reciterKey);
    final surahStr = surah.toString().padLeft(3, '0');
    await _deleteWithWindowsLockRetry(File('$dirPath/$surahStr.mp3'));
    await _deleteWithWindowsLockRetry(File('$dirPath/$surahStr.mp3.temp'));
    await _deleteWithWindowsLockRetry(File('$dirPath/$surah.mp3'));
    await _deleteWithWindowsLockRetry(File('$dirPath/$surah.mp3.temp'));
    _surahTotalSizes.remove(_surahKey(category, reciterKey, surah));

    // Also delete any legacy Windows Documents/audio copy so a deleted surah
    // cannot resurrect via the legacy fallback path.
    final legacyRoot = await _resolveLegacyWindowsAudioRoot();
    if (legacyRoot != null) {
      final recPath = getReciterPath(category, reciterKey);
      final legacyDir = '${legacyRoot.path}/audio/$recPath';
      await _deleteWithWindowsLockRetry(File('$legacyDir/$surahStr.mp3'));
      await _deleteWithWindowsLockRetry(File('$legacyDir/$surahStr.mp3.temp'));
      await _deleteWithWindowsLockRetry(File('$legacyDir/$surah.mp3'));
      await _deleteWithWindowsLockRetry(File('$legacyDir/$surah.mp3.temp'));
    }

    // Clean up any matching streaming cache file
    try {
      final cacheDir = await getTemporaryDirectory();
      if (cacheDir.path.isNotEmpty && cacheDir.path != '.') {
        final recPath = getReciterPath(category, reciterKey);
        final sanitizedRec = recPath.replaceAll(_unsafePathCharsRegex, '_');
        final cachedFile = File(
          '${cacheDir.path}/streaming_cache/${sanitizedRec}_$surahStr.mp3',
        );
        if (await cachedFile.exists()) {
          try {
            await cachedFile.delete();
          } catch (_) {}
        }
      }
    } catch (_) {}

    // Backward-compatibility: delete legacy per-ayah files if any exist
    for (int ayah = 1; ayah <= numAyahs; ayah++) {
      final verseId = surah * 1000 + ayah;
      final verseFile = File('$dirPath/$verseId.mp3');
      if (await verseFile.exists()) {
        try {
          await verseFile.delete();
        } catch (_) {}
      }
    }
    localFilesVersion.value++;
  }

  /// Returns download progress for a surah (0.0 to 1.0).
  Future<double> getSurahDownloadProgress(
    String category,
    String reciterKey,
    int surah,
    int numAyahs,
  ) async {
    if (kIsWeb) return 0.0;
    final path = await getLocalSurahPath(category, reciterKey, surah);
    if (path != null) return 1.0;

    final dirPath = await getReciterDirectory(category, reciterKey);
    final surahStr = surah.toString().padLeft(3, '0');
    final tempFile = File('$dirPath/$surahStr.mp3.temp');
    if (await tempFile.exists()) {
      final tempLen = await tempFile.length();
      if (tempLen > 0) {
        final cacheKey = _surahKey(category, reciterKey, surah);
        int? total = _surahTotalSizes[cacheKey];
        if (total == null || total <= 0) {
          try {
            final reciterPath = getReciterPath(category, reciterKey);
            final timings = await _timingService.getSurahTimings(
              reciterPath: reciterPath,
              surahNumber: surah,
            );
            if (timings != null && timings.audioUrl.isNotEmpty) {
              final headRes = await _dio.head<void>(
                timings.audioUrl,
                options: Options(
                  validateStatus: (s) => s != null && s < 400,
                  sendTimeout: const Duration(seconds: 4),
                  receiveTimeout: const Duration(seconds: 4),
                ),
              );
              final cl = headRes.headers.value(Headers.contentLengthHeader);
              if (cl != null) {
                total = int.tryParse(cl);
                if (total != null && total > 0) {
                  _surahTotalSizes[cacheKey] = total;
                }
              }
            }
          } catch (_) {}
        }
        if (total != null && total > 0) {
          return (tempLen / total).clamp(0.01, 0.99);
        }
        return 0.05;
      }
    }
    return 0.0;
  }

  /// Downloads an entire Surah as a single continuous audio stream matching SurahAudioTimingService.
  /// Supports resuming partial downloads from disk using HTTP Range headers.
  Future<void> downloadSurah(
    String category,
    String reciterKey,
    int surah,
    int numAyahs, {
    Function(double)? onProgress,
    CancelToken? cancelToken,
  }) async {
    if (kIsWeb) return;

    final cacheKey = _surahKey(category, reciterKey, surah);

    // Coordinate active/dying download tasks BEFORE any await so concurrent or
    // cancel->restart callers never race on `.temp` or inherit cancellation.
    while (_activeSurahDownloads.containsKey(cacheKey)) {
      final existingTask = _activeSurahDownloads[cacheKey]!;
      if (existingTask.cancelToken.isCancelled) {
        await existingTask.completion.future.catchError((_) {});
        continue;
      }
      StreamSubscription<double>? sub;
      if (onProgress != null) {
        onProgress(existingTask.progress);
        sub = existingTask.progressStream.listen(onProgress);
      }
      try {
        await existingTask.completion.future;
        if (existingTask.error != null) {
          Error.throwWithStackTrace(
            existingTask.error!,
            existingTask.stackTrace ?? StackTrace.current,
          );
        }
      } finally {
        await sub?.cancel();
      }
      return;
    }

    final effectiveCancelToken = cancelToken ?? CancelToken();
    if (effectiveCancelToken.isCancelled) {
      throw DioException(
        requestOptions: RequestOptions(path: ''),
        type: DioExceptionType.cancel,
      );
    }

    final task = ActiveSurahDownloadTask(
      key: cacheKey,
      cancelToken: effectiveCancelToken,
    );
    _activeSurahDownloads[cacheKey] = task;
    if (_isBatchRunning &&
        _activeBatchCategory == category &&
        _activeBatchReciter == reciterKey &&
        _activeBatchSurah == surah) {
      batchStateVersion.value++;
    }

    void notifyProgress(double p) {
      task.progress = p;
      if (!task._progressController.isClosed) {
        task._progressController.add(p);
      }
      onProgress?.call(p);
    }

    try {
      final dirPath = await getReciterDirectory(category, reciterKey);
      if (effectiveCancelToken.isCancelled) {
        throw DioException(
          requestOptions: RequestOptions(path: ''),
          type: DioExceptionType.cancel,
        );
      }
      final surahStr = surah.toString().padLeft(3, '0');
      final savePath = '$dirPath/$surahStr.mp3';
      final tempPath = '$savePath.temp';

      // 1. If already completely downloaded, NEVER re-download!
      final saveFile = File(savePath);
      if (await saveFile.exists() && (await saveFile.length()) > 0) {
        notifyProgress(1.0);
        return;
      }

      final reciterPath = getReciterPath(category, reciterKey);
      final timings = await _timingService.getSurahTimings(
        reciterPath: reciterPath,
        surahNumber: surah,
      );
      if (effectiveCancelToken.isCancelled) {
        throw DioException(
          requestOptions: RequestOptions(path: timings?.audioUrl ?? ''),
          type: DioExceptionType.cancel,
        );
      }

      if (timings == null || timings.audioUrl.isEmpty) {
        throw Exception(
          'Audio stream URL not found for Surah $surah ($reciterPath)',
        );
      }

      final url = timings.audioUrl;
      final tempFile = File(tempPath);
      int existingBytes = 0;
      if (await tempFile.exists()) {
        existingBytes = await tempFile.length();
      }

      Response<ResponseBody> response;
      try {
        response = await _dio.get<ResponseBody>(
          url,
          options: Options(
            responseType: ResponseType.stream,
            sendTimeout: const Duration(seconds: 15),
            receiveTimeout: const Duration(seconds: 30),
            headers: existingBytes > 0
                ? {'Range': 'bytes=$existingBytes-'}
                : null,
            validateStatus: (status) =>
                status != null &&
                ((status >= 200 && status < 300) || status == 416),
          ),
          cancelToken: effectiveCancelToken,
        );
      } catch (e) {
        if (e is DioException && CancelToken.isCancel(e)) {
          rethrow;
        }
        throw Exception('Failed to download audio for Surah $surah: $e');
      }

      // If server responded with 416 (Range Not Satisfiable), existing bytes are invalid/corrupt.
      if (response.statusCode == 416) {
        if (await tempFile.exists()) {
          try {
            await tempFile.delete();
          } catch (_) {}
        }
        existingBytes = 0;
        try {
          response = await _dio.get<ResponseBody>(
            url,
            options: Options(
              responseType: ResponseType.stream,
              sendTimeout: const Duration(seconds: 15),
              receiveTimeout: const Duration(seconds: 30),
              validateStatus: (status) =>
                  status != null && (status >= 200 && status < 300),
            ),
            cancelToken: effectiveCancelToken,
          );
        } catch (e) {
          if (e is DioException && CancelToken.isCancel(e)) {
            rethrow;
          }
          throw Exception('Failed to restart download for Surah $surah: $e');
        }
      }

      final isPartial = response.statusCode == 206;
      int totalBytes = 0;

      if (isPartial) {
        final contentRange = response.headers.value('content-range');
        if (contentRange != null) {
          final match = _contentRangeTotalRegex.firstMatch(contentRange);
          if (match != null) {
            totalBytes = int.tryParse(match.group(1)!) ?? 0;
          }
        }
        if (totalBytes <= 0) {
          final cl = response.data?.contentLength ?? -1;
          if (cl > 0) {
            totalBytes = existingBytes + cl;
          } else if (_surahTotalSizes.containsKey(cacheKey)) {
            totalBytes = _surahTotalSizes[cacheKey]!;
          }
        }
      } else {
        // Full content from byte 0
        existingBytes = 0;
        final cl = response.data?.contentLength ?? -1;
        if (cl > 0) {
          totalBytes = cl;
        }
      }

      if (totalBytes > 0) {
        _surahTotalSizes[cacheKey] = totalBytes;
      }

      IOSink? sink;
      try {
        sink = tempFile.openWrite(
          mode: isPartial && existingBytes > 0
              ? FileMode.append
              : FileMode.write,
        );

        int currentBytes = isPartial ? existingBytes : 0;
        if (totalBytes > 0) {
          notifyProgress((currentBytes / totalBytes).clamp(0.0, 1.0));
        }

        final stream = response.data!.stream;
        await for (final chunk in stream) {
          if (effectiveCancelToken.isCancelled) {
            throw DioException(
              requestOptions: RequestOptions(path: url),
              type: DioExceptionType.cancel,
            );
          }
          sink.add(chunk);
          currentBytes += chunk.length;
          if (totalBytes > 0) {
            notifyProgress((currentBytes / totalBytes).clamp(0.0, 1.0));
          }
        }

        await sink.flush();
        await sink.close();
        sink = null;

        if (totalBytes > 0 && currentBytes < totalBytes) {
          throw Exception(
            'Incomplete download for Surah $surah: $currentBytes of $totalBytes bytes',
          );
        }
        if (currentBytes <= 0) {
          throw Exception('Downloaded audio for Surah $surah is empty');
        }

        if (await tempFile.exists()) {
          await tempFile.rename(savePath);
        }
        localFilesVersion.value++;
        notifyProgress(1.0);
      } catch (e, st) {
        if (sink != null) {
          try {
            await sink.flush();
            await sink.close();
          } catch (_) {}
        }
        // CRITICAL: Preserve tempFile so user can resume download anytime!
        if (e is DioException && CancelToken.isCancel(e)) {
          task.error = e;
          task.stackTrace = st;
          rethrow;
        }
        final wrapped = Exception(
          'Failed to download audio for Surah $surah: $e',
        );
        task.error = wrapped;
        task.stackTrace = st;
        throw wrapped;
      }
    } catch (e, st) {
      task.error ??= e;
      task.stackTrace ??= st;
      rethrow;
    } finally {
      if (!task.completion.isCompleted) {
        task.completion.complete();
      }
      _activeSurahDownloads.remove(cacheKey);
      if (!task._progressController.isClosed) {
        task._progressController.close();
      }
    }
  }

  /// Automatically caches a surah audio stream in the background when played.
  /// Runs completely silently without interrupting playback or throwing unhandled errors.
  Future<void> autoCacheSurah(
    String category,
    String reciterKey,
    int surah,
  ) async {
    if (kIsWeb) return;
    try {
      final isDownloaded = await isSurahDownloaded(
        category,
        reciterKey,
        surah,
        0,
      );
      if (isDownloaded) return;

      final prefetchKey = 'surah_cache|$category|$reciterKey|$surah';
      if (_activePrefetches.containsKey(prefetchKey)) {
        await _activePrefetches[prefetchKey];
        return;
      }

      final completer = Completer<String>();
      _activePrefetches[prefetchKey] = completer.future;

      try {
        final numAyahs = QuranMetadata.surahLengthOf(surah);
        await downloadSurah(category, reciterKey, surah, numAyahs);
        completer.complete('');
      } catch (_) {
        completer.complete('');
      } finally {
        _activePrefetches.remove(prefetchKey);
      }
    } catch (_) {}
  }

  /// Constructs the streaming URL for a verse
  String getStreamingUrl(
    String category,
    String reciterKey,
    int surah,
    int ayah,
  ) {
    return getEveryAyahUrl(category, reciterKey, surah, ayah);
  }

  /// Predictive Prefetching Queue Engine (Anti-Stuttering)
  /// Instantly fires background downloads for N+1, N+2...
  Future<void> prefetchVerses(
    String category,
    String reciterKey,
    int currentSurah,
    int currentAyah, {
    int lookaheadCount = 3,
  }) async {
    if (kIsWeb) return;
    int surah = currentSurah;
    int ayah = currentAyah;

    for (int i = 0; i < lookaheadCount; i++) {
      ayah++;

      // Use QuranMetadata for accurate bound checking
      final maxAyah = QuranMetadata.surahLengthOf(surah);
      if (ayah > maxAyah) {
        surah++;
        ayah = 1;
      }
      if (surah > 114) break;

      final verseId = surah * 1000 + ayah;
      final prefetchKey = _prefetchKey(category, reciterKey, verseId);

      // If we are already prefetching this verse, skip
      if (_activePrefetches.containsKey(prefetchKey)) continue;

      // Check if file already exists locally
      final localPath = await getLocalVersePath(category, reciterKey, verseId);
      if (localPath != null) continue;

      // Launch background download task and catch errors silently since it's just prefetching
      final downloadTask =
          downloadVerse(
            category,
            reciterKey,
            surah,
            ayah,
            null,
          ).catchError((_) => '').whenComplete(() {
            _activePrefetches.remove(prefetchKey);
          });

      _activePrefetches[prefetchKey] = downloadTask;
    }
  }
}
