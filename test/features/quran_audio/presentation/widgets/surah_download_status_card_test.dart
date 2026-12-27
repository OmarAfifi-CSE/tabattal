import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tabattal/core/network/audio_download_manager.dart';
import 'package:tabattal/features/quran_audio/domain/entities/ayah_repeat_range.dart';
import 'package:tabattal/features/quran_audio/presentation/bloc/audio_bloc.dart';
import 'package:tabattal/features/quran_audio/presentation/bloc/audio_event.dart';
import 'package:tabattal/features/quran_audio/presentation/bloc/audio_state.dart';
import 'package:tabattal/features/quran_audio/presentation/widgets/shared/surah_download_status_card.dart';
import 'package:tabattal/l10n/app_localizations.dart';

class _StubAudioBloc extends Bloc<AudioEvent, AudioState> implements AudioBloc {
  _StubAudioBloc() : super(AudioIdle());

  final List<AudioEvent> recordedEvents = [];

  @override
  void add(AudioEvent event) {
    recordedEvents.add(event);
  }

  @override
  String get currentReciter => 'أحمد النفيس';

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

class _RaceDownloadManager extends Fake implements AudioDownloadManager {
  int downloadCalls = 0;
  final List<Completer<void>> taskCompleters = [];
  bool downloaded = false;
  bool isDownloadingBackground = false;
  double backgroundProgress = 0.25;
  StreamController<double>? backgroundStream;

  @override
  bool isSurahDownloading(String category, String reciterKey, int surah) =>
      isDownloadingBackground;

  @override
  double getActiveSurahDownloadProgress(
    String category,
    String reciterKey,
    int surah,
  ) => backgroundProgress;

  @override
  Future<bool> isSurahDownloaded(
    String category,
    String reciterKey,
    int surah, [
    int numAyahs = 0,
  ]) async => downloaded;

  @override
  Stream<double>? getSurahDownloadProgressStream(
    String category,
    String reciterKey,
    int surah,
  ) => backgroundStream?.stream;

  @override
  Future<void> downloadSurah(
    String category,
    String reciterKey,
    int surah,
    int numAyahs, {
    Function(double)? onProgress,
    CancelToken? cancelToken,
  }) {
    downloadCalls++;
    final completer = Completer<void>();
    taskCompleters.add(completer);
    onProgress?.call(0.25);
    return completer.future;
  }

  @override
  void cancelSurahDownload(String category, String reciterKey, int surah) {
    // Deliberately left pending until test invokes settleFirstTaskCancelled()
    // so we can deterministically fire cancel error AFTER Task #2 starts.
  }

  void settleFirstTaskCancelled() {
    if (taskCompleters.isNotEmpty && !taskCompleters.first.isCompleted) {
      taskCompleters.first.completeError(
        DioException.requestCancelled(
          requestOptions: RequestOptions(path: '/test.mp3'),
          reason: 'User cancelled',
        ),
      );
    }
  }
}

void main() {
  testWidgets(
    'SurahDownloadStatusCard keeps active download UI when cancel is followed immediately by re-download',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final stubBloc = _StubAudioBloc();
      final mockManager = _RaceDownloadManager();
      addTearDown(stubBloc.close);

      await tester.pumpWidget(
        BlocProvider<AudioBloc>.value(
          value: stubBloc,
          child: ScreenUtilInit(
            designSize: const Size(390, 844),
            child: MaterialApp(
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: const [Locale('en', 'US'), Locale('ar', 'SA')],
              locale: const Locale('en', 'US'),
              home: Scaffold(
                body: SurahDownloadStatusCard(
                  surahNumber: 3,
                  category: 'مرتل',
                  reciterKey: 'أحمد النفيس',
                  downloadManager: mockManager,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 1. Start first download.
      await tester.tap(find.byIcon(Icons.download_rounded));
      await tester.pumpAndSettle();
      expect(mockManager.downloadCalls, 1);
      expect(find.byIcon(Icons.close_rounded), findsOneWidget);

      // 2. Cancel (UI switches back synchronously before Task #1 rejects).
      await tester.tap(find.byIcon(Icons.close_rounded));
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.download_rounded), findsOneWidget);

      // 3. Immediately tap Download again before Task #1 cancellation settles.
      await tester.tap(find.byIcon(Icons.download_rounded));
      await tester.pumpAndSettle();
      expect(mockManager.downloadCalls, 2);
      expect(find.byIcon(Icons.close_rounded), findsOneWidget);

      // 4. Now settle Task #1 with DioException.cancel.
      mockManager.settleFirstTaskCancelled();
      await tester.pumpAndSettle();

      // Task #1 cancellation MUST NOT clobber Task #2's downloading UI!
      expect(find.byIcon(Icons.close_rounded), findsOneWidget);
      expect(find.byIcon(Icons.download_rounded), findsNothing);

      // 5. Complete Task #2 and confirm transition to downloaded state.
      mockManager.downloaded = true;
      mockManager.taskCompleters[1].complete();
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.verified_rounded), findsOneWidget);
      expect(
        stubBloc.recordedEvents.whereType<SurahDownloadedEvent>().length,
        1,
      );
    },
  );

  testWidgets(
    'SurahDownloadStatusCard clears spinner via onDone when background stream closes after failure',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final stubBloc = _StubAudioBloc();
      final mockManager = _RaceDownloadManager();
      final controller = StreamController<double>.broadcast();
      mockManager.isDownloadingBackground = true;
      mockManager.backgroundStream = controller;
      addTearDown(() async {
        if (!controller.isClosed) await controller.close();
        await stubBloc.close();
      });

      await tester.pumpWidget(
        BlocProvider<AudioBloc>.value(
          value: stubBloc,
          child: ScreenUtilInit(
            designSize: const Size(390, 844),
            child: MaterialApp(
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: const [Locale('en', 'US'), Locale('ar', 'SA')],
              locale: const Locale('en', 'US'),
              home: Scaffold(
                body: SurahDownloadStatusCard(
                  surahNumber: 3,
                  category: 'مرتل',
                  reciterKey: 'أحمد النفيس',
                  downloadManager: mockManager,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.close_rounded), findsOneWidget);

      // Simulate AudioDownloadManager closing progress stream on failure (without 1.0)
      mockManager.isDownloadingBackground = false;
      mockManager.downloaded = false;
      await controller.close();
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.close_rounded), findsNothing);
      expect(find.byIcon(Icons.download_rounded), findsOneWidget);
    },
  );
}
