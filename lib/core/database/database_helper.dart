import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../../features/quran_audio/data/services/surah_audio_timing_service.dart';
import '../constants/quran_constants.dart';
import 'database_platform_helper.dart';

class _WebUpgradeSnapshot {
  final List<Map<String, Object?>> tafsirs;
  final List<Map<String, Object?>> translations;
  final List<Map<String, Object?>> completedChapters;
  final List<Map<String, Object?>> audioTimings;

  const _WebUpgradeSnapshot({
    this.tafsirs = const [],
    this.translations = const [],
    this.completedChapters = const [],
    this.audioTimings = const [],
  });

  bool get isEmpty =>
      tafsirs.isEmpty &&
      translations.isEmpty &&
      completedChapters.isEmpty &&
      audioTimings.isEmpty;
}

class DatabaseHelper {
  static final DatabaseHelper _instance = DatabaseHelper._internal();
  static Database? _database;
  static Future<Database>? _initFuture;

  /// Increment this whenever we update `assets/data/quran.db`.
  static const int currentDbVersion = 32;

  factory DatabaseHelper() => _instance;

  DatabaseHelper._internal();

  Future<Database> get database async {
    if (_database != null) return _database!;
    _initFuture ??= _initDatabase();
    try {
      _database = await _initFuture!;
      return _database!;
    } catch (_) {
      _initFuture = null;
      rethrow;
    }
  }

  @visibleForTesting
  static void setTestDatabase(Database? db) {
    _database = db;
    _initFuture = null;
  }

  @visibleForTesting
  static Future<void> ensureAudioTimingsTable(Database db) =>
      _ensureAudioTimingsTable(db);

  @visibleForTesting
  static Future<void> ensureTafsirChaptersTable(Database db) =>
      _ensureTafsirChaptersTable(db);

  /// Runs the exact native DB upgrade flow on [path] using [newDbBytes] and
  /// [prefs], preserving all user-downloaded tafsirs, custom translations,
  /// completed-chapter tracking, cached audio timings, and completion flags.
  @visibleForTesting
  static Future<Database> upgradeNativeDatabaseForTesting({
    required String path,
    required Uint8List newDbBytes,
    required SharedPreferences prefs,
    required int targetVersion,
    bool seedAudioTimings = false,
  }) async {
    return _openAndUpgradeNativeDatabase(
      path: path,
      prefs: prefs,
      targetVersion: targetVersion,
      loadDbBytes: () async => newDbBytes,
      runTimingSeed: seedAudioTimings,
    );
  }

  static int _safeGetInt(SharedPreferences prefs, String key, int fallback) {
    final raw = prefs.get(key);
    return raw is int ? raw : fallback;
  }

  static bool _safeGetBool(SharedPreferences prefs, String key, bool fallback) {
    final raw = prefs.get(key);
    return raw is bool ? raw : fallback;
  }

  static Future<Uint8List> _loadShippedDbBytes() async {
    final ByteData data = await rootBundle.load('assets/data/quran.db');
    final rawBytes = data.buffer.asUint8List(
      data.offsetInBytes,
      data.lengthInBytes,
    );
    try {
      // Try decoding GZip compressed database (3.85 MB instead of 13.1 MB - immune to IDM interception)
      return Uint8List.fromList(const GZipDecoder().decodeBytes(rawBytes));
    } catch (_) {
      // Fallback to raw bytes if the database asset is not compressed
      return rawBytes;
    }
  }

  Future<Database> _initDatabase() async {
    initDatabasePlatform();

    final prefs = await SharedPreferences.getInstance();
    if (kIsWeb) {
      return _openAndUpgradeWebDatabase(
        path: 'quran.db',
        prefs: prefs,
        targetVersion: currentDbVersion,
        loadDbBytes: _loadShippedDbBytes,
      );
    }

    final Directory documentsDirectory =
        await getApplicationDocumentsDirectory();
    final path = join(documentsDirectory.path, 'quran.db');
    return _openAndUpgradeNativeDatabase(
      path: path,
      prefs: prefs,
      targetVersion: currentDbVersion,
      loadDbBytes: _loadShippedDbBytes,
      runTimingSeed: true,
    );
  }

  static Future<Database> _openAndUpgradeNativeDatabase({
    required String path,
    required SharedPreferences prefs,
    required int targetVersion,
    required Future<Uint8List> Function() loadDbBytes,
    required bool runTimingSeed,
  }) async {
    final dbExists = await databaseFactory.databaseExists(path);
    final dbVersion = _safeGetInt(prefs, 'db_version', 0);
    final bakPath = '$path.upgrade_bak';
    final bakFile = File(bakPath);
    final hasPendingBackup = await bakFile.exists();
    final needsReplace = !dbExists || dbVersion < targetVersion;

    if (needsReplace) {
      try {
        await Directory(dirname(path)).create(recursive: true);
      } catch (_) {}

      // Load and decompress the shipped DB BEFORE touching the user's file so
      // an asset/memory failure never disturbs the working database.
      final dbBytes = await loadDbBytes();

      // Preserve existing database safely BEFORE writing the new asset so user
      // downloads (tafsirs, chapter progress, fetched audio timings) survive
      // upgrades and interrupted writes can roll back cleanly.
      bool createdBackupThisRun = false;
      if (dbExists && !hasPendingBackup) {
        await _checkpointAndMoveToBackup(path, bakPath);
        createdBackupThisRun = await bakFile.exists();
      }

      try {
        await _deleteSqliteSidecars(path);
        await databaseFactory.writeDatabaseBytes(path, dbBytes);
      } catch (_) {
        // Roll back to the user's working database if disk write failed.
        if (createdBackupThisRun && await bakFile.exists()) {
          try {
            await _deleteSqliteSidecars(path);
            await bakFile.rename(path);
          } catch (_) {}
        }
        rethrow;
      }

      final db = await databaseFactory.openDatabase(
        path,
        options: OpenDatabaseOptions(readOnly: false),
      );

      await _ensureAudioTimingsTable(db);
      await _ensureTafsirChaptersTable(db);

      final hadBackup = await bakFile.exists();
      if (hadBackup) {
        await _restoreUserDataFromBackupFile(db, bakPath);
      }

      await _reconcileTafsirCompletionFlags(db, prefs);
      // Force offline timing seed & stale-URL migration to re-run against the
      // newly installed DB (ConflictAlgorithm.ignore preserves restored rows).
      await prefs.setBool('audio_timings_all_seeded_v1', false);
      await prefs.setBool('audio_timings_url_migrated_v2', false);
      await prefs.setInt('db_version', targetVersion);

      if (hadBackup) {
        await _deleteFileQuietly(bakPath);
        await _deleteSqliteSidecars(bakPath);
      }

      if (runTimingSeed) {
        await _seedAudioTimingsIfNeeded(db, prefs);
      }
      return db;
    }

    // Clean up any leftover backup file from a previous upgrade whose deletion
    // was temporarily blocked (e.g. Windows antivirus/file lock).
    if (hasPendingBackup) {
      await _deleteFileQuietly(bakPath);
      await _deleteSqliteSidecars(bakPath);
    }

    final db = await databaseFactory.openDatabase(
      path,
      options: OpenDatabaseOptions(readOnly: false),
    );

    await _ensureAudioTimingsTable(db);
    await _ensureTafsirChaptersTable(db);
    if (runTimingSeed) {
      await _seedAudioTimingsIfNeeded(db, prefs);
    }
    return db;
  }

  static Future<Database> _openAndUpgradeWebDatabase({
    required String path,
    required SharedPreferences prefs,
    required int targetVersion,
    required Future<Uint8List> Function() loadDbBytes,
  }) async {
    final exists = await databaseFactory.databaseExists(path);
    final dbVersion = _safeGetInt(prefs, 'db_version', 0);

    if (!exists || dbVersion < targetVersion) {
      _WebUpgradeSnapshot snapshot = const _WebUpgradeSnapshot();
      if (exists) {
        snapshot = await _captureWebUserSnapshot(path);
      }

      await databaseFactory.deleteDatabase(path);
      final dbBytes = await loadDbBytes();
      await databaseFactory.writeDatabaseBytes(path, dbBytes);

      final db = await databaseFactory.openDatabase(
        path,
        options: OpenDatabaseOptions(readOnly: false),
      );

      await _ensureAudioTimingsTable(db);
      await _ensureTafsirChaptersTable(db);

      if (!snapshot.isEmpty) {
        await _restoreWebUserSnapshot(db, snapshot);
      }

      await _reconcileTafsirCompletionFlags(db, prefs);
      await prefs.setBool('audio_timings_all_seeded_v1', false);
      await prefs.setBool('audio_timings_url_migrated_v2', false);
      await prefs.setInt('db_version', targetVersion);
      await _seedAudioTimingsIfNeeded(db, prefs);
      return db;
    }

    final db = await databaseFactory.openDatabase(
      path,
      options: OpenDatabaseOptions(readOnly: false),
    );
    await _ensureAudioTimingsTable(db);
    await _ensureTafsirChaptersTable(db);
    await _seedAudioTimingsIfNeeded(db, prefs);
    return db;
  }

  /// Flushes any pending SQLite WAL frames into the main database file so
  /// moving it to [bakPath] preserves 100% of recent writes (critical on
  /// Android API 28+ where SQLite defaults to WAL mode).
  static Future<void> _checkpointAndMoveToBackup(
    String dbPath,
    String bakPath,
  ) async {
    Database? oldDb;
    try {
      oldDb = await databaseFactory.openDatabase(
        dbPath,
        options: OpenDatabaseOptions(readOnly: false),
      );
      await oldDb.rawQuery('PRAGMA wal_checkpoint(TRUNCATE);');
    } catch (_) {
      // Old DB may be corrupted; proceed with best-effort move.
    } finally {
      try {
        await oldDb?.close();
      } catch (_) {}
    }

    await _deleteSqliteSidecars(dbPath);
    final source = File(dbPath);
    if (!await source.exists()) return;
    try {
      await source.rename(bakPath);
    } catch (_) {
      try {
        await source.copy(bakPath);
        await source.delete();
      } catch (_) {}
    }
  }

  /// Copies user-downloaded tafsirs, custom translations, completed chapter
  /// records, and cached audio timings from [bakPath] into the freshly written
  /// database using SQLite `ATTACH DATABASE` (near-zero Dart RAM overhead).
  static Future<void> _restoreUserDataFromBackupFile(
    Database db,
    String bakPath,
  ) async {
    bool attached = false;
    try {
      await db.execute('ATTACH DATABASE ? AS old_db', [bakPath]);
      attached = true;

      final tableRows = await db.rawQuery(
        "SELECT name FROM old_db.sqlite_master WHERE type = 'table'",
      );
      final oldTables = {
        for (final row in tableRows)
          if (row['name'] is String) row['name'] as String,
      };

      await db.transaction((txn) async {
        if (oldTables.contains('tafsir')) {
          try {
            await txn.execute('''
              INSERT INTO main.tafsir (verse_key, resource_id, text)
              SELECT verse_key, resource_id, text
              FROM old_db.tafsir
              WHERE resource_id IS NOT NULL
                AND resource_id NOT IN (
                  SELECT DISTINCT resource_id
                  FROM main.tafsir
                  WHERE resource_id IS NOT NULL
                )
            ''');
          } catch (_) {}
        }

        if (oldTables.contains('translation')) {
          try {
            await txn.execute('''
              INSERT INTO main.translation (verse_key, resource_id, text)
              SELECT verse_key, resource_id, text
              FROM old_db.translation
              WHERE resource_id IS NOT NULL
                AND resource_id NOT IN (
                  SELECT DISTINCT resource_id
                  FROM main.translation
                  WHERE resource_id IS NOT NULL
                )
            ''');
          } catch (_) {}
        }

        if (oldTables.contains('tafsir_completed_chapters')) {
          try {
            await txn.execute('''
              INSERT OR IGNORE INTO main.tafsir_completed_chapters
                (resource_id, chapter_id, completed_at)
              SELECT resource_id, chapter_id, completed_at
              FROM old_db.tafsir_completed_chapters
            ''');
          } catch (_) {}
        }

        if (oldTables.contains('surah_audio_timings')) {
          try {
            await txn.execute('''
              INSERT OR IGNORE INTO main.surah_audio_timings
                (reciter_path, surah_number, audio_url, verse_timings, created_at)
              SELECT reciter_path, surah_number, audio_url, verse_timings, created_at
              FROM old_db.surah_audio_timings
            ''');
          } catch (_) {}
        }
      });
    } catch (_) {
      // Corrupted or incompatible legacy DB: continue cleanly with fresh DB.
    } finally {
      if (attached) {
        try {
          await db.execute('DETACH DATABASE old_db');
        } catch (_) {}
      }
    }
  }

  static Future<_WebUpgradeSnapshot> _captureWebUserSnapshot(
    String path,
  ) async {
    Database? oldDb;
    try {
      oldDb = await databaseFactory.openDatabase(
        path,
        options: OpenDatabaseOptions(readOnly: true),
      );
      final tableRows = await oldDb.rawQuery(
        "SELECT name FROM sqlite_master WHERE type = 'table'",
      );
      final tables = {
        for (final row in tableRows)
          if (row['name'] is String) row['name'] as String,
      };

      List<Map<String, Object?>> tafsirs = const [];
      if (tables.contains('tafsir')) {
        try {
          final bundled = QuranConstants.bundledTafsirIds.toList();
          final placeholders = List.filled(bundled.length, '?').join(',');
          tafsirs = await oldDb.rawQuery(
            'SELECT verse_key, resource_id, text FROM tafsir '
            'WHERE resource_id IS NOT NULL AND resource_id NOT IN ($placeholders)',
            bundled,
          );
        } catch (_) {}
      }

      List<Map<String, Object?>> translations = const [];
      if (tables.contains('translation')) {
        try {
          translations = await oldDb.rawQuery(
            'SELECT verse_key, resource_id, text FROM translation '
            'WHERE resource_id IS NOT NULL AND resource_id NOT IN (?, ?)',
            [
              QuranConstants.defaultTranslationId,
              QuranConstants.indonesianKemenagTranslationId,
            ],
          );
        } catch (_) {}
      }

      List<Map<String, Object?>> completedChapters = const [];
      if (tables.contains('tafsir_completed_chapters')) {
        try {
          completedChapters = await oldDb.query(
            'tafsir_completed_chapters',
            columns: ['resource_id', 'chapter_id', 'completed_at'],
          );
        } catch (_) {}
      }

      List<Map<String, Object?>> audioTimings = const [];
      if (tables.contains('surah_audio_timings')) {
        try {
          audioTimings = await oldDb.query(
            'surah_audio_timings',
            columns: [
              'reciter_path',
              'surah_number',
              'audio_url',
              'verse_timings',
              'created_at',
            ],
          );
        } catch (_) {}
      }

      return _WebUpgradeSnapshot(
        tafsirs: tafsirs,
        translations: translations,
        completedChapters: completedChapters,
        audioTimings: audioTimings,
      );
    } catch (_) {
      return const _WebUpgradeSnapshot();
    } finally {
      try {
        await oldDb?.close();
      } catch (_) {}
    }
  }

  static Future<void> _restoreWebUserSnapshot(
    Database db,
    _WebUpgradeSnapshot snapshot,
  ) async {
    try {
      final bundledTafsirRows = await db.rawQuery(
        'SELECT DISTINCT resource_id FROM tafsir WHERE resource_id IS NOT NULL',
      );
      final bundledTafsirs = {
        for (final r in bundledTafsirRows)
          if (r['resource_id'] is int) r['resource_id'] as int,
      };
      final bundledTransRows = await db.rawQuery(
        'SELECT DISTINCT resource_id FROM translation WHERE resource_id IS NOT NULL',
      );
      final bundledTrans = {
        for (final r in bundledTransRows)
          if (r['resource_id'] is int) r['resource_id'] as int,
      };

      await db.transaction((txn) async {
        final batch = txn.batch();
        for (final row in snapshot.tafsirs) {
          final resId = row['resource_id'];
          if (resId is int && !bundledTafsirs.contains(resId)) {
            batch.insert('tafsir', row);
          }
        }
        for (final row in snapshot.translations) {
          final resId = row['resource_id'];
          if (resId is int && !bundledTrans.contains(resId)) {
            batch.insert('translation', row);
          }
        }
        for (final row in snapshot.completedChapters) {
          batch.insert(
            'tafsir_completed_chapters',
            row,
            conflictAlgorithm: ConflictAlgorithm.ignore,
          );
        }
        for (final row in snapshot.audioTimings) {
          batch.insert(
            'surah_audio_timings',
            row,
            conflictAlgorithm: ConflictAlgorithm.ignore,
          );
        }
        await batch.commit(noResult: true);
      });
    } catch (_) {}
  }

  /// Keeps `tafsir_completed_<id>` flags for every resource that actually has
  /// restored rows in the upgraded DB, and clears stale flags whose data could
  /// not be recovered (e.g. if an old DB was corrupted).
  static Future<void> _reconcileTafsirCompletionFlags(
    Database db,
    SharedPreferences prefs,
  ) async {
    try {
      final presentIds = <int>{};
      final tafsirRows = await db.rawQuery(
        'SELECT DISTINCT resource_id FROM tafsir WHERE resource_id IS NOT NULL',
      );
      for (final r in tafsirRows) {
        if (r['resource_id'] is int) presentIds.add(r['resource_id'] as int);
      }
      final transRows = await db.rawQuery(
        'SELECT DISTINCT resource_id FROM translation WHERE resource_id IS NOT NULL',
      );
      for (final r in transRows) {
        if (r['resource_id'] is int) presentIds.add(r['resource_id'] as int);
      }

      const prefix = 'tafsir_completed_';
      final keys = prefs.getKeys().where((k) => k.startsWith(prefix)).toList();
      for (final k in keys) {
        final resourceId = int.tryParse(k.substring(prefix.length));
        if (resourceId == null || !presentIds.contains(resourceId)) {
          await prefs.remove(k);
        }
      }
    } catch (_) {}
  }

  static Future<void> _deleteSqliteSidecars(String dbPath) async {
    await _deleteFileQuietly('$dbPath-wal');
    await _deleteFileQuietly('$dbPath-shm');
    await _deleteFileQuietly('$dbPath-journal');
  }

  static Future<void> _deleteFileQuietly(String filePath) async {
    try {
      final f = File(filePath);
      if (await f.exists()) {
        await f.delete();
      }
    } catch (_) {}
  }

  static Future<void> _ensureAudioTimingsTable(Database db) async {
    try {
      await db.execute('''
        CREATE TABLE IF NOT EXISTS surah_audio_timings (
          reciter_path TEXT NOT NULL,
          surah_number INTEGER NOT NULL,
          audio_url TEXT NOT NULL,
          verse_timings TEXT NOT NULL,
          created_at INTEGER,
          PRIMARY KEY (reciter_path, surah_number)
        );
      ''');
      await db.execute('''
        CREATE INDEX IF NOT EXISTS idx_surah_audio_timings_reciter 
        ON surah_audio_timings (reciter_path, surah_number);
      ''');
    } catch (_) {}
  }

  static Future<void> _ensureTafsirChaptersTable(Database db) async {
    try {
      await db.execute('''
        CREATE TABLE IF NOT EXISTS tafsir_completed_chapters (
          resource_id INTEGER NOT NULL,
          chapter_id INTEGER NOT NULL,
          completed_at INTEGER,
          PRIMARY KEY (resource_id, chapter_id)
        );
      ''');
    } catch (_) {}
  }

  static Future<void> _seedAudioTimingsIfNeeded(
    Database db,
    SharedPreferences prefs,
  ) async {
    try {
      final seeded = _safeGetBool(prefs, 'audio_timings_all_seeded_v1', false);
      if (!seeded) {
        await SurahAudioTimingService.seedAllSurahs(db);
        await prefs.setBool('audio_timings_all_seeded_v1', true);
      }
      final migratedV2 = _safeGetBool(
        prefs,
        'audio_timings_url_migrated_v2',
        false,
      );
      if (!migratedV2) {
        await SurahAudioTimingService.migrateStaleAudioUrls(db);
        await prefs.setBool('audio_timings_url_migrated_v2', true);
      }
    } catch (_) {}
  }
}
