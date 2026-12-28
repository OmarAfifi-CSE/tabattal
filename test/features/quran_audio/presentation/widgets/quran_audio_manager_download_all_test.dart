import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tabattal/core/network/audio_download_manager.dart';
import 'package:tabattal/features/quran_audio/domain/entities/ayah_repeat_range.dart';
import 'package:tabattal/features/quran_audio/presentation/bloc/audio_bloc.dart';
import 'package:tabattal/features/quran_audio/presentation/bloc/audio_event.dart';
import 'package:tabattal/features/quran_audio/presentation/bloc/audio_state.dart';
import 'package:tabattal/features/quran_audio/presentation/widgets/mobile/quran_audio_manager_view_mobile.dart';
import 'package:tabattal/l10n/app_localizations.dart';

class _StubAudioBloc extends Bloc<AudioEvent, AudioState> implements AudioBloc {
  _StubAudioBloc() : super(AudioIdle());

  final List<AudioEvent> recordedEvents = [];

  @override
  void add(AudioEvent event) => recordedEvents.add(event);

  @override
  String get currentReciter => 'محمد صديق المنشاوي';

  @override
  String get currentCategory => 'مرتل';

  @override
  int get currentRepeatCount => 1;

  @override
  bool get playOnce => false;

  @override
  int? get currentPlayingSurah => null;

  @override
  int? get activeOrLoadingSurah => null;

  @override
  int? get currentPlayingAyah => null;

  @override
  bool get hasActiveVerseTimings => true;

  @override
  DateTime? get sleepTimerEndTime => null;

  @override
  Stream<DateTime?> get sleepTimerEndTimeStream => const Stream.empty();

  @override
  AyahRepeatRange? get activeRepeatRange => null;

  @override
  int get rangePerAyahRepeatCount => 0;

  @override
  ValueListenable<AyahRepeatRangeProgress?> get repeatRangeProgressListenable =>
      ValueNotifier<AyahRepeatRangeProgress?>(null);
}

class _FakeAudioDownloadManager extends Fake implements AudioDownloadManager {
  final Set<int> downloadedSurahs;
  bool batchRunning = false;
  int? activeBatchSurah;
  final Map<int, StreamController<double>> activeStreams = {};

  _FakeAudioDownloadManager(this.downloadedSurahs);

  @override
  bool get isAnyBatchDownloading => batchRunning;

  @override
  bool isBatchDownloading(String category, String reciterKey) => batchRunning;

  @override
  int? activeBatchSurahFor(String category, String reciterKey) =>
      activeBatchSurah;

  @override
  bool isSurahDownloading(String category, String reciterKey, int surah) =>
      activeStreams.containsKey(surah);

  @override
  double getActiveSurahDownloadProgress(
    String category,
    String reciterKey,
    int surah,
  ) => 0.0;

  @override
  Stream<double>? getSurahDownloadProgressStream(
    String category,
    String reciterKey,
    int surah,
  ) => activeStreams[surah]?.stream;

  @override
  Future<double> getSurahDownloadProgress(
    String category,
    String reciterKey,
    int surah,
    int totalAyahs,
  ) async => downloadedSurahs.contains(surah) ? 1.0 : -1.0;

  @override
  Future<void> deleteSurah(
    String category,
    String reciterKey,
    int surah,
    int numAyahs,
  ) async {
    downloadedSurahs.remove(surah);
  }
}

Widget _buildTestApp({
  required AudioBloc audioBloc,
  required AudioDownloadManager downloadManager,
  Locale locale = const Locale('ar'),
}) {
  return MultiRepositoryProvider(
    providers: [
      RepositoryProvider<AudioDownloadManager>.value(value: downloadManager),
    ],
    child: BlocProvider<AudioBloc>.value(
      value: audioBloc,
      child: ScreenUtilInit(
        designSize: const Size(390, 844),
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: locale,
          home: const QuranAudioManagerViewMobile(),
        ),
      ),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'Download Full Quran button switches to audioAllDownloaded when all 114 surahs are downloaded and reverts after deleting one',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final stubBloc = _StubAudioBloc();
      addTearDown(stubBloc.close);

      final all114 = {for (int s = 1; s <= 114; s++) s};
      final manager = _FakeAudioDownloadManager(all114);

      await tester.pumpWidget(
        _buildTestApp(audioBloc: stubBloc, downloadManager: manager),
      );
      await tester.pumpAndSettle();

      // Type and Reciter labels appear cleanly once inside their selector containers (no duplicates).
      expect(find.text('النوع'), findsOneWidget);
      expect(find.text('القارئ'), findsOneWidget);

      // All 114 downloaded -> button displays Arabic completed state & verified icon.
      expect(find.text('تم تحميل المصحف كامل'), findsOneWidget);
      expect(find.text('تحميل المصحف كامل'), findsNothing);
      expect(find.byIcon(Icons.verified_rounded), findsOneWidget);

      // Delete the first surah -> button reverts immediately to Download Full Quran.
      await tester.tap(find.byIcon(Icons.delete_outline_rounded).first);
      await tester.pumpAndSettle();

      expect(manager.downloadedSurahs.length, 113);
      expect(find.text('تحميل المصحف كامل'), findsOneWidget);
      expect(find.text('تم تحميل المصحف كامل'), findsNothing);
    },
  );

  testWidgets(
    'Download Full Quran button stays actionable when fewer than 114 surahs are downloaded',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final stubBloc = _StubAudioBloc();
      addTearDown(stubBloc.close);

      final partial = {1, 2, 3};
      final manager = _FakeAudioDownloadManager(partial);

      await tester.pumpWidget(
        _buildTestApp(
          audioBloc: stubBloc,
          downloadManager: manager,
          locale: const Locale('en'),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Download Full Quran'), findsOneWidget);
      expect(find.text('Full Quran Downloaded'), findsNothing);
    },
  );

  testWidgets(
    'Re-entered Audio Manager updates to audioAllDownloaded when background batch finishes all 114 surahs',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final stubBloc = _StubAudioBloc();
      addTearDown(stubBloc.close);

      // Simulate re-entering Audio Manager while a background batch has
      // downloaded 1..110 and is finishing 111..114.
      final downloaded = {for (int s = 1; s <= 110; s++) s};
      final manager = _FakeAudioDownloadManager(downloaded)
        ..batchRunning = true;

      await tester.pumpWidget(
        _buildTestApp(audioBloc: stubBloc, downloadManager: manager),
      );
      await tester.pumpAndSettle();

      expect(find.text('تم تحميل المصحف كامل'), findsNothing);

      // Background batch finishes Surahs 111..114 and signals version bumps.
      for (int s = 111; s <= 114; s++) {
        downloaded.add(s);
      }
      manager.batchRunning = false;
      AudioDownloadManager.localFilesVersion.value++;
      AudioDownloadManager.batchStateVersion.value++;
      await tester.pumpAndSettle();

      expect(find.text('تم تحميل المصحف كامل'), findsOneWidget);
      expect(find.byIcon(Icons.verified_rounded), findsOneWidget);
    },
  );

  testWidgets(
    'Re-entered Audio Manager attaches to active batch surah stream when task registers and cleans up on stream close',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final stubBloc = _StubAudioBloc();
      addTearDown(stubBloc.close);

      final manager = _FakeAudioDownloadManager({})..batchRunning = true;

      await tester.pumpWidget(
        _buildTestApp(audioBloc: stubBloc, downloadManager: manager),
      );
      await tester.pumpAndSettle();

      // Step 1: batch advances to Surah 1 before downloadSurah inserts task
      // (stream is still null) — must NOT leave Surah 1 stuck spinning.
      manager.activeBatchSurah = 1;
      AudioDownloadManager.batchStateVersion.value++;
      await tester.pump();
      expect(find.byType(CircularProgressIndicator), findsNothing);

      // Step 2: downloadSurah registers task & notifies batchStateVersion —
      // view attaches to stream and shows live progress.
      final firstAttempt = StreamController<double>.broadcast();
      manager.activeStreams[1] = firstAttempt;
      AudioDownloadManager.batchStateVersion.value++;
      await tester.pump();
      firstAttempt.add(0.45);
      await tester.pump();
      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      // Step 3: first attempt fails/closes without reaching 1.0 — spinner must
      // clear AND stale subscription must be removed so retry can re-attach.
      manager.activeStreams.remove(1);
      await firstAttempt.close();
      await tester.pump();
      await tester.pump();
      expect(find.byType(CircularProgressIndicator), findsNothing);

      // Step 4: retry registers a fresh stream for Surah 1 — must re-attach.
      final retryAttempt = StreamController<double>.broadcast();
      manager.activeStreams[1] = retryAttempt;
      AudioDownloadManager.batchStateVersion.value++;
      await tester.pump();
      retryAttempt.add(0.75);
      await tester.pump();
      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      manager.downloadedSurahs.add(1);
      manager.activeStreams.remove(1);
      retryAttempt.add(1.0);
      await retryAttempt.close();
      manager.batchRunning = false;
      manager.activeBatchSurah = null;
      AudioDownloadManager.batchStateVersion.value++;
      await tester.pumpAndSettle();
      expect(find.byType(CircularProgressIndicator), findsNothing);
    },
  );
}
