import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:tabattal/core/constants/quran_constants.dart';
import 'package:tabattal/core/constants/reciter_catalog.dart';
import 'package:tabattal/core/database/database_helper.dart';
import 'package:tabattal/core/network/audio_download_manager.dart';
import 'package:tabattal/core/services/audio_preferences_service.dart';
import 'package:tabattal/features/quran_bookmarks/domain/repositories/bookmark_repository.dart';

Future<Uint8List> _buildSampleDbBytes({
  required String tempDirPath,
  required String fileName,
  required String muyassarText,
  required String enTranslationText,
  List<Map<String, Object?>> extraTafsirs = const [],
  List<Map<String, Object?>> extraTranslations = const [],
  List<Map<String, Object?>> completedChapters = const [],
  List<Map<String, Object?>> audioTimings = const [],
}) async {
  final filePath = p.join(tempDirPath, fileName);
  final db = await databaseFactoryFfi.openDatabase(
    filePath,
    options: OpenDatabaseOptions(
      version: 1,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE tafsir (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            verse_key TEXT,
            resource_id INTEGER,
            text TEXT
          )
        ''');
        await db.execute('''
          CREATE TABLE translation (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            verse_key TEXT,
            resource_id INTEGER,
            text TEXT
          )
        ''');
      },
    ),
  );

  await db.insert('tafsir', {
    'verse_key': '1:1',
    'resource_id': 16,
    'text': muyassarText,
  });
  for (final row in extraTafsirs) {
    await db.insert('tafsir', row);
  }

  await db.insert('translation', {
    'verse_key': '1:1',
    'resource_id': 20,
    'text': enTranslationText,
  });
  for (final row in extraTranslations) {
    await db.insert('translation', row);
  }

  if (completedChapters.isNotEmpty) {
    await DatabaseHelper.ensureTafsirChaptersTable(db);
    for (final row in completedChapters) {
      await db.insert('tafsir_completed_chapters', row);
    }
  }

  if (audioTimings.isNotEmpty) {
    await DatabaseHelper.ensureAudioTimingsTable(db);
    for (final row in audioTimings) {
      await db.insert('surah_audio_timings', row);
    }
  }

  await db.close();
  final bytes = await File(filePath).readAsBytes();
  await File(filePath).delete();
  return bytes;
}

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  group('DatabaseHelper lossless upgrade migration', () {
    late Directory tempDir;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('tabattal_db_upgrade_');
    });

    tearDown(() async {
      try {
        await tempDir.delete(recursive: true);
      } catch (_) {}
    });

    test('preserves user-downloaded tafsirs, custom translations, chapter progress, audio timings, and valid flags across DB upgrade', () async {
      final dbPath = p.join(tempDir.path, 'quran.db');

      // 1. Seed an old v31 database with user downloads + rich audio timings.
      final oldBytes = await _buildSampleDbBytes(
        tempDirPath: tempDir.path,
        fileName: 'seed_old.db',
        muyassarText: 'تفسير ميسر قديم',
        enTranslationText: 'Old bundled EN translation',
        extraTafsirs: const [
          {'verse_key': '1:1', 'resource_id': 14, 'text': 'تفسير ابن كثير ١'},
          {'verse_key': '1:2', 'resource_id': 14, 'text': 'تفسير ابن كثير ٢'},
          {
            'verse_key': '1:1',
            'resource_id': 169,
            'text': 'English Ibn Kathir downloaded',
          },
        ],
        extraTranslations: const [
          {
            'verse_key': '1:1',
            'resource_id': 134,
            'text': 'King Fahad ID custom translation',
          },
        ],
        completedChapters: const [
          {'resource_id': 14, 'chapter_id': 1, 'completed_at': 1000},
          {'resource_id': 14, 'chapter_id': 2, 'completed_at': 2000},
        ],
        audioTimings: const [
          {
            'reciter_path': 'Minshawy_Murattal_128kbps',
            'surah_number': 1,
            'audio_url': 'https://example.com/001.mp3',
            'verse_timings': '[{"s":1,"a":1,"st":0,"en":4200}]',
            'created_at': 3000,
          },
        ],
      );
      await File(dbPath).writeAsBytes(oldBytes);

      // 2. Build a new v32 shipped database (updated bundled data only).
      final newBytes = await _buildSampleDbBytes(
        tempDirPath: tempDir.path,
        fileName: 'seed_new.db',
        muyassarText: 'تفسير ميسر محدث v32',
        enTranslationText: 'Updated bundled EN translation v32',
      );

      SharedPreferences.setMockInitialValues({
        'db_version': 31,
        'tafsir_completed_14': true,
        'tafsir_completed_91': true, // Stale flag with zero rows in DB
        'audio_timings_all_seeded_v1': true,
        'audio_timings_url_migrated_v2': true,
      });
      final prefs = await SharedPreferences.getInstance();

      // 3. Execute upgrade from v31 -> v32.
      final upgradedDb = await DatabaseHelper.upgradeNativeDatabaseForTesting(
        path: dbPath,
        newDbBytes: newBytes,
        prefs: prefs,
        targetVersion: 32,
        seedAudioTimings: false,
      );

      try {
        // Bundled tafsir 16 is updated without duplicating old v31 rows.
        final muyassarRows = await upgradedDb.query(
          'tafsir',
          where: 'resource_id = ?',
          whereArgs: [16],
        );
        expect(muyassarRows.length, 1);
        expect(muyassarRows.first['text'], 'تفسير ميسر محدث v32');

        // User-downloaded tafsirs (14 & 169) survived intact.
        final ibnKathirRows = await upgradedDb.query(
          'tafsir',
          where: 'resource_id = ?',
          whereArgs: [14],
          orderBy: 'verse_key ASC',
        );
        expect(ibnKathirRows.length, 2);
        expect(ibnKathirRows.first['text'], 'تفسير ابن كثير ١');

        final enKathirRows = await upgradedDb.query(
          'tafsir',
          where: 'resource_id = ?',
          whereArgs: [169],
        );
        expect(enKathirRows.length, 1);
        expect(enKathirRows.first['text'], 'English Ibn Kathir downloaded');

        // Custom translation 134 survived, bundled 20 updated.
        final trans20 = await upgradedDb.query(
          'translation',
          where: 'resource_id = ?',
          whereArgs: [20],
        );
        expect(trans20.length, 1);
        expect(trans20.first['text'], 'Updated bundled EN translation v32');

        final trans134 = await upgradedDb.query(
          'translation',
          where: 'resource_id = ?',
          whereArgs: [134],
        );
        expect(trans134.length, 1);
        expect(trans134.first['text'], 'King Fahad ID custom translation');

        // Completed chapter records survived.
        final chapters = await upgradedDb.query(
          'tafsir_completed_chapters',
          where: 'resource_id = ?',
          whereArgs: [14],
          orderBy: 'chapter_id ASC',
        );
        expect(chapters.map((r) => r['chapter_id']).toList(), [1, 2]);

        // Cached rich audio timings survived.
        final timings = await upgradedDb.query(
          'surah_audio_timings',
          where: 'reciter_path = ? AND surah_number = ?',
          whereArgs: ['Minshawy_Murattal_128kbps', 1],
        );
        expect(timings.length, 1);
        expect(
          timings.first['verse_timings'],
          '[{"s":1,"a":1,"st":0,"en":4200}]',
        );

        // Completion flag for preserved tafsir 14 is kept; stale 91 is cleared.
        expect(prefs.getBool('tafsir_completed_14'), isTrue);
        expect(prefs.containsKey('tafsir_completed_91'), isFalse);

        // Timing seed/migration flags reset so offline seed re-runs cleanly.
        expect(prefs.getBool('audio_timings_all_seeded_v1'), isFalse);
        expect(prefs.getBool('audio_timings_url_migrated_v2'), isFalse);
        expect(prefs.getInt('db_version'), 32);

        // Backup file cleanly removed.
        expect(await File('$dbPath.upgrade_bak').exists(), isFalse);
      } finally {
        await upgradedDb.close();
      }
    });

    test(
      'recovers cleanly when old database is corrupted and clears stale flags',
      () async {
        final dbPath = p.join(tempDir.path, 'corrupt_quran.db');
        await File(dbPath).writeAsBytes(Uint8List.fromList([1, 2, 3, 4, 5]));

        final newBytes = await _buildSampleDbBytes(
          tempDirPath: tempDir.path,
          fileName: 'fresh.db',
          muyassarText: 'تفسير ميسر سليم',
          enTranslationText: 'Fresh EN translation',
        );

        SharedPreferences.setMockInitialValues({
          'db_version': 30,
          'tafsir_completed_14': true,
        });
        final prefs = await SharedPreferences.getInstance();

        final upgradedDb = await DatabaseHelper.upgradeNativeDatabaseForTesting(
          path: dbPath,
          newDbBytes: newBytes,
          prefs: prefs,
          targetVersion: 32,
          seedAudioTimings: false,
        );

        try {
          final rows = await upgradedDb.query('tafsir');
          expect(rows.length, 1);
          expect(rows.first['text'], 'تفسير ميسر سليم');
          expect(prefs.containsKey('tafsir_completed_14'), isFalse);
          expect(prefs.getInt('db_version'), 32);
          expect(await File('$dbPath.upgrade_bak').exists(), isFalse);
        } finally {
          await upgradedDb.close();
        }
      },
    );
  });

  group('Legacy Tafsir preference migration (no reset on upgrade)', () {
    test('preserves valid legacy tafsir_id when locale key is missing', () {
      // Arabic user on older version chose Ibn Kathir (14) before tafsir_id_ar existed.
      expect(
        QuranConstants.resolveTafsirIdForLocale(
          localeSpecificId: null,
          legacyGlobalId: 14,
          languageCode: 'ar',
        ),
        14,
      );

      // English user on older version chose Ma'arif (168) before tafsir_id_en existed.
      expect(
        QuranConstants.resolveTafsirIdForLocale(
          localeSpecificId: null,
          legacyGlobalId: 168,
          languageCode: 'en',
        ),
        168,
      );

      // Indonesian user on older version chose Al-Saadi (91).
      expect(
        QuranConstants.resolveTafsirIdForLocale(
          localeSpecificId: null,
          legacyGlobalId: 91,
          languageCode: 'id',
        ),
        91,
      );
    });

    test('falls back cleanly when legacy ID is incompatible with locale', () {
      // Arabic user switching back from English (169) -> defaults to 16.
      expect(
        QuranConstants.resolveTafsirIdForLocale(
          localeSpecificId: null,
          legacyGlobalId: 169,
          languageCode: 'ar',
        ),
        16,
      );

      // English user switching from Arabic (16) -> defaults to 169.
      expect(
        QuranConstants.resolveTafsirIdForLocale(
          localeSpecificId: null,
          legacyGlobalId: 16,
          languageCode: 'en',
        ),
        169,
      );

      // Unknown/corrupt ID -> defaults per locale.
      expect(
        QuranConstants.resolveTafsirIdForLocale(
          localeSpecificId: 9999,
          legacyGlobalId: 8888,
          languageCode: 'en',
        ),
        169,
      );
    });

    test('prefers locale-specific ID over legacy global ID when valid', () {
      expect(
        QuranConstants.resolveTafsirIdForLocale(
          localeSpecificId: 91,
          legacyGlobalId: 14,
          languageCode: 'ar',
        ),
        91,
      );
    });
  });

  group('Windows legacy audio migration & delete cleanup', () {
    late Directory primaryDir;
    late Directory legacyDir;

    setUp(() async {
      primaryDir = await Directory.systemTemp.createTemp('tabattal_audio_pri_');
      legacyDir = await Directory.systemTemp.createTemp('tabattal_audio_leg_');
    });

    tearDown(() async {
      try {
        await primaryDir.delete(recursive: true);
        await legacyDir.delete(recursive: true);
      } catch (_) {}
    });

    test('migrates full surah audio atomically from legacy Windows directory and deletes legacy copies cleanly', () async {
      final manager = AudioDownloadManager(
        directoryProvider: () async => primaryDir,
        legacyWindowsDirectoryProvider: () async => legacyDir,
      );

      const category = ReciterCatalog.defaultCategory;
      const reciter = ReciterCatalog.defaultReciter;
      final reciterPath = AudioDownloadManager.getReciterPath(
        category,
        reciter,
      );

      // Place Surah 18 in the legacy Documents/audio directory.
      final legacyRecDir = Directory('${legacyDir.path}/audio/$reciterPath');
      await legacyRecDir.create(recursive: true);
      final legacySurah18 = File('${legacyRecDir.path}/018.mp3');
      await legacySurah18.writeAsBytes(List<int>.filled(2048, 7));

      final resolvedPath = await manager.getLocalSurahPath(
        category,
        reciter,
        18,
      );
      expect(resolvedPath, isNotNull);
      expect(File(resolvedPath!).existsSync(), isTrue);
      expect(File(resolvedPath).lengthSync(), 2048);
      if (Platform.isWindows) {
        expect(resolvedPath.startsWith(primaryDir.path), isTrue);
        expect(legacySurah18.existsSync(), isFalse);
        expect(File('$resolvedPath.mig').existsSync(), isFalse);
      }

      // Place Surah 1 in the legacy directory and delete via deleteSurah.
      final legacySurah1 = File('${legacyRecDir.path}/001.mp3');
      await legacySurah1.writeAsBytes(List<int>.filled(1024, 9));
      await manager.deleteSurah(category, reciter, 1, 7);

      if (Platform.isWindows) {
        expect(legacySurah1.existsSync(), isFalse);
        expect(await manager.getLocalSurahPath(category, reciter, 1), isNull);
      }
    });
  });

  group('BookmarkRepository & AudioPreferencesService upgrade resilience', () {
    test(
      'handles corrupted non-list bookmark entry without throwing',
      () async {
        SharedPreferences.setMockInitialValues({
          'quran_bookmarks': 'corrupted',
        });
        final prefs = await SharedPreferences.getInstance();
        final repo = BookmarkRepositoryImpl(prefs);

        expect(await repo.loadBookmarks(), isEmpty);

        final updated = await repo.toggle('2:255');
        expect(updated, ['2:255']);
        expect(await repo.loadBookmarks(), ['2:255']);
      },
    );

    test('preserves all user preferences across app restarts', () async {
      SharedPreferences.setMockInitialValues({
        'audio_category': 'مجود',
        'audio_reciter': 'محمد صديق المنشاوي',
        'audio_repeat_count': 3,
        'last_read_page': 293,
        'app_locale': 'id',
        'audio_play_once': true,
        'audio_app_volume': 0.75,
        'audio_favorite_reciters': ['أحمد العجمي', 'ماهر المعيقلي'],
      });
      final service = await AudioPreferencesService.create();

      expect(service.category, 'مجود');
      expect(service.reciter, 'محمد صديق المنشاوي');
      expect(service.repeatCount, 3);
      expect(service.lastReadPage, 293);
      expect(service.appLocale, 'id');
      expect(service.playOnce, isTrue);
      expect(service.volume, 0.75);
      expect(service.favoriteReciters, ['أحمد العجمي', 'ماهر المعيقلي']);
    });
  });
}
