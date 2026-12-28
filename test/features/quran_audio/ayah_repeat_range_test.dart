// ignore_for_file: depend_on_referenced_packages
import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_platform_interface/just_audio_platform_interface.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tabattal/core/network/audio_download_manager.dart';
import 'package:tabattal/core/services/audio_preferences_service.dart';
import 'package:tabattal/core/services/quran_audio_handler.dart';
import 'package:tabattal/features/quran_audio/data/models/surah_timing_model.dart';
import 'package:tabattal/features/quran_audio/data/services/surah_audio_timing_service.dart';
import 'package:tabattal/features/quran_audio/domain/entities/ayah_repeat_range.dart';
import 'package:tabattal/features/quran_audio/presentation/bloc/audio_bloc.dart';
import 'package:tabattal/features/quran_audio/presentation/bloc/audio_event.dart';
import 'package:tabattal/features/quran_audio/presentation/bloc/audio_state.dart';
import 'package:tabattal/features/quran_audio/presentation/widgets/mobile/audio_settings_sheet_mobile.dart';
import 'package:tabattal/features/quran_audio/presentation/widgets/shared/audio_range_active_pill.dart';
import 'package:tabattal/features/quran_audio/presentation/widgets/shared/audio_repeat_mode_section.dart';
import 'package:tabattal/features/quran_audio/presentation/widgets/shared/audio_selector_button.dart';
import 'package:tabattal/l10n/app_localizations.dart';

class _MockPlatform extends JustAudioPlatform {
  late _MockPlayer player;

  @override
  Future<AudioPlayerPlatform> init(InitRequest request) async {
    player = _MockPlayer(request.id);
    return player;
  }

  @override
  Future<DisposePlayerResponse> disposePlayer(
    DisposePlayerRequest request,
  ) async => DisposePlayerResponse();

  @override
  Future<DisposeAllPlayersResponse> disposeAllPlayers(
    DisposeAllPlayersRequest request,
  ) async => DisposeAllPlayersResponse();
}

class _MockPlayer extends AudioPlayerPlatform {
  _MockPlayer(super.id);
  final events = StreamController<PlaybackEventMessage>.broadcast();
  final seeks = <Duration>[];
  Duration _currentPos = Duration.zero;

  @override
  Stream<PlaybackEventMessage> get playbackEventMessageStream => events.stream;

  void broadcast([
    ProcessingStateMessage state = ProcessingStateMessage.ready,
    Duration position = Duration.zero,
  ]) {
    _currentPos = position;
    events.add(
      PlaybackEventMessage(
        processingState: state,
        updateTime: DateTime.now(),
        updatePosition: position,
        bufferedPosition: const Duration(minutes: 5),
        duration: const Duration(minutes: 5),
        currentIndex: 0,
        icyMetadata: null,
        androidAudioSessionId: null,
      ),
    );
  }

  @override
  Future<LoadResponse> load(LoadRequest request) async {
    _currentPos = request.initialPosition ?? Duration.zero;
    broadcast(ProcessingStateMessage.ready, _currentPos);
    return LoadResponse(duration: const Duration(minutes: 5));
  }

  @override
  Future<PlayResponse> play(PlayRequest request) async {
    broadcast(ProcessingStateMessage.ready, _currentPos);
    return PlayResponse();
  }

  @override
  Future<PauseResponse> pause(PauseRequest request) async {
    broadcast(ProcessingStateMessage.ready, _currentPos);
    return PauseResponse();
  }

  @override
  Future<SeekResponse> seek(SeekRequest request) async {
    _currentPos = request.position ?? Duration.zero;
    seeks.add(_currentPos);
    broadcast(ProcessingStateMessage.ready, _currentPos);
    return SeekResponse();
  }

  @override
  Future<SetVolumeResponse> setVolume(SetVolumeRequest request) async =>
      SetVolumeResponse();

  @override
  Future<SetSpeedResponse> setSpeed(SetSpeedRequest request) async =>
      SetSpeedResponse();

  @override
  Future<SetLoopModeResponse> setLoopMode(SetLoopModeRequest request) async =>
      SetLoopModeResponse();

  @override
  Future<SetShuffleModeResponse> setShuffleMode(
    SetShuffleModeRequest request,
  ) async => SetShuffleModeResponse();

  @override
  Future<SetPitchResponse> setPitch(SetPitchRequest request) async =>
      SetPitchResponse();
}

class _MockPrefs extends Fake implements AudioPreferencesService {
  String _cat = 'مرتل';
  String _rec = 'محمد صديق المنشاوي';
  int _repeat = 0;
  bool _once = false;

  @override
  String get category => _cat;
  @override
  String get reciter => _rec;
  @override
  int get repeatCount => _repeat;
  @override
  bool get playOnce => _once;
  @override
  String get appLocale => 'ar';
  @override
  double get volume => 1.0;

  @override
  Future<void> saveCategory(String category) async => _cat = category;
  @override
  Future<void> saveReciter(String reciter) async => _rec = reciter;
  @override
  Future<void> saveRepeatCount(int count) async => _repeat = count;
  @override
  Future<void> savePlayOnce(bool playOnce) async => _once = playOnce;
}

class _MockDownloads extends Fake implements AudioDownloadManager {
  @override
  Future<String?> getLocalSurahPath(
    String category,
    String reciterKey,
    int surah,
  ) async => null;

  @override
  Future<String?> getOrPrecacheStreamingSurah({
    required String category,
    required String reciterKey,
    required int surahNumber,
    required String remoteUrl,
    Duration timeout = const Duration(seconds: 4),
  }) async => null;
}

class _MockAudioHandler extends Fake implements QuranAudioHandler {
  final _actions = StreamController<QuranAudioAction>.broadcast();
  final AudioPlayer _player = AudioPlayer();

  @override
  Stream<QuranAudioAction> get actions => _actions.stream;

  @override
  AudioPlayer get player => _player;

  @override
  Future<void> updateItem(MediaItem item) async {}

  @override
  Future<void> stopQuietly() async {}

  @override
  Future<void> dispose() async {
    await _actions.close();
  }
}

class _MockTimingService extends Fake implements SurahAudioTimingService {
  final SurahTimings fixture;
  _MockTimingService(this.fixture);

  @override
  Future<SurahTimings?> getSurahTimings({
    required String reciterPath,
    required int surahNumber,
  }) async => fixture;
}

SurahTimings _buildSurah1Timings() {
  return SurahTimings(
    surah: 1,
    audioUrl: 'https://server7.mp3quran.net/minsh/001.mp3',
    verseTimings: [
      for (int i = 1; i <= 7; i++)
        VerseTimestamp(
          surah: 1,
          ayah: i,
          start: Duration(seconds: (i - 1) * 5),
          end: Duration(seconds: i * 5),
        ),
    ],
  );
}

class _StubRangeAudioBloc extends Bloc<AudioEvent, AudioState>
    implements AudioBloc {
  _StubRangeAudioBloc() : super(AudioIdle()) {
    on<SetAyahRepeatRange>((event, emit) {
      final norm = event.range.normalized();
      _activeRange = norm;
      _notifier.value = AyahRepeatRangeProgress(range: norm, currentCycle: 1);
    });
    on<ClearAyahRepeatRange>((event, emit) {
      _activeRange = null;
      _notifier.value = null;
    });
    on<ChangePlayOnce>((event, emit) {
      _playOnce = event.playOnce;
    });
  }

  AyahRepeatRange? _activeRange;
  bool _playOnce = false;
  final ValueNotifier<AyahRepeatRangeProgress?> _notifier =
      ValueNotifier<AyahRepeatRangeProgress?>(null);

  @override
  AyahRepeatRange? get activeRepeatRange => _activeRange;

  @override
  int get rangePerAyahRepeatCount => 0;

  @override
  ValueListenable<AyahRepeatRangeProgress?> get repeatRangeProgressListenable =>
      _notifier;

  @override
  String get currentReciter => 'محمد صديق المنشاوي';

  @override
  String get currentCategory => 'مرتل';

  @override
  int get currentRepeatCount => 0;

  @override
  bool get playOnce => _playOnce;

  @override
  int? get currentPlayingSurah => 1;

  @override
  int? get activeOrLoadingSurah => 1;

  @override
  int? get currentPlayingAyah => 2;

  @override
  bool get hasActiveVerseTimings => true;

  @override
  DateTime? get sleepTimerEndTime => null;

  @override
  Stream<DateTime?> get sleepTimerEndTimeStream => const Stream.empty();

  @override
  Future<void> close() {
    _notifier.dispose();
    return super.close();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('AyahRepeatRange entity', () {
    test('normalizes invalid bounds and supports contains/ayahCount', () {
      const raw = AyahRepeatRange(
        surahNumber: 1,
        startAyah: 5,
        endAyah: 2,
        repeatCount: 0,
      );
      final norm = raw.normalized();
      expect(norm.surahNumber, 1);
      expect(norm.startAyah, 5);
      expect(norm.endAyah, 5);
      expect(norm.repeatCount, 1);
      expect(norm.ayahCount, 1);
      expect(norm.contains(1, 5), isTrue);
      expect(norm.contains(1, 4), isFalse);
      expect(norm.contains(2, 5), isFalse);

      const inf = AyahRepeatRange(
        surahNumber: 1,
        startAyah: 2,
        endAyah: 99,
        repeatCount: -1,
      );
      final infNorm = inf.normalized();
      expect(infNorm.endAyah, 7);
      expect(infNorm.isInfinite, isTrue);
      expect(infNorm.ayahCount, 6);
    });
  });

  group('AudioBloc Ayah Range Repeat engine', () {
    late _MockPlatform platform;
    late _MockAudioHandler handler;
    late _MockPrefs prefs;
    late AudioBloc bloc;

    setUp(() {
      platform = _MockPlatform();
      JustAudioPlatform.instance = platform;
      handler = _MockAudioHandler();
      prefs = _MockPrefs();
      bloc = AudioBloc(
        handler,
        _MockDownloads(),
        prefs,
        timingService: _MockTimingService(_buildSurah1Timings()),
      );
    });

    tearDown(() async {
      await bloc.close();
      handler.dispose();
    });

    test(
      'loops ayahs 2..4 twice, updates progress notifier, and stops cleanly',
      () async {
        const range = AyahRepeatRange(
          surahNumber: 1,
          startAyah: 2,
          endAyah: 4,
          repeatCount: 2,
        );

        bloc.add(const SetAyahRepeatRange(range: range, startPlayback: true));
        await Future<void>.delayed(const Duration(milliseconds: 700));

        expect(bloc.state, isA<AudioPlaying>());
        expect(bloc.currentPlayingAyah, 2);
        expect(bloc.activeRepeatRange, equals(range));
        expect(bloc.repeatRangeProgressListenable.value?.currentCycle, 1);

        // Advance through Ayah 3 -> Ayah 4 -> end of Ayah 4 (20s)
        platform.player.broadcast(
          ProcessingStateMessage.ready,
          const Duration(seconds: 11),
        );
        await Future<void>.delayed(const Duration(milliseconds: 50));
        expect(bloc.currentPlayingAyah, 3);

        platform.player.broadcast(
          ProcessingStateMessage.ready,
          const Duration(seconds: 16),
        );
        await Future<void>.delayed(const Duration(milliseconds: 50));
        expect(bloc.currentPlayingAyah, 4);

        // Hit end boundary of Ayah 4 (19.95s) -> must loop back to Ayah 2 (5s + 50ms)
        platform.player.broadcast(
          ProcessingStateMessage.ready,
          const Duration(milliseconds: 19950),
        );
        await Future<void>.delayed(const Duration(milliseconds: 700));

        expect(bloc.currentPlayingAyah, 2);
        expect(bloc.repeatRangeProgressListenable.value?.currentCycle, 2);
        expect(
          platform.player.seeks.last,
          equals(const Duration(milliseconds: 5050)),
        );

        // Cycle 2 reaches end of Ayah 4 -> must stop cleanly and clear range
        platform.player.broadcast(
          ProcessingStateMessage.ready,
          const Duration(seconds: 16),
        );
        await Future<void>.delayed(const Duration(milliseconds: 50));
        platform.player.broadcast(
          ProcessingStateMessage.ready,
          const Duration(milliseconds: 19950),
        );
        await Future<void>.delayed(const Duration(milliseconds: 100));

        expect(bloc.state, isA<AudioIdle>());
        expect(bloc.activeRepeatRange, isNull);
        expect(bloc.repeatRangeProgressListenable.value, isNull);
      },
    );

    test('overshoot past endAyah loops back to startAyah without playing endAyah+1', () async {
      const range = AyahRepeatRange(
        surahNumber: 1,
        startAyah: 2,
        endAyah: 3,
        repeatCount: -1,
      );
      bloc.add(const SetAyahRepeatRange(range: range, startPlayback: true));
      await Future<void>.delayed(const Duration(milliseconds: 700));

      // Simulate coarse tick jumping straight into Ayah 4 (16s)
      platform.player.broadcast(
        ProcessingStateMessage.ready,
        const Duration(seconds: 16),
      );
      await Future<void>.delayed(const Duration(milliseconds: 100));

      expect(bloc.currentPlayingAyah, 2);
      expect(bloc.repeatRangeProgressListenable.value?.currentCycle, 2);
      expect(bloc.activeRepeatRange, equals(range));
    });

    test('ClearAyahRepeatRange preserves continuous playback and normal repeat preference', () async {
      await prefs.saveRepeatCount(0);
      const range = AyahRepeatRange(
        surahNumber: 1,
        startAyah: 2,
        endAyah: 4,
        repeatCount: 3,
      );
      bloc.add(
        const SetAyahRepeatRange(
          range: range,
          perAyahRepeatCount: 2,
          startPlayback: true,
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 700));

      expect(bloc.activeRepeatRange, equals(range));
      expect(bloc.rangePerAyahRepeatCount, 2);
      expect(bloc.currentRepeatCount, 0);

      // User clears range mid-playback -> audio keeps playing cleanly!
      bloc.add(const ClearAyahRepeatRange());
      await Future<void>.delayed(const Duration(milliseconds: 50));

      expect(bloc.activeRepeatRange, isNull);
      expect(bloc.repeatRangeProgressListenable.value, isNull);
      expect(bloc.state, isA<AudioPlaying>());
      expect(bloc.currentRepeatCount, 0);
    });

    test(
      'playing a verse outside active range automatically clears range mode',
      () async {
        const range = AyahRepeatRange(
          surahNumber: 1,
          startAyah: 1,
          endAyah: 3,
          repeatCount: 3,
        );
        bloc.add(const SetAyahRepeatRange(range: range, startPlayback: true));
        await Future<void>.delayed(const Duration(milliseconds: 700));
        expect(bloc.activeRepeatRange, equals(range));

        // User taps Ayah 6 directly in Mushaf -> range clears automatically
        bloc.add(const PlayVerse('', 1006));
        await Future<void>.delayed(const Duration(milliseconds: 100));

        expect(bloc.activeRepeatRange, isNull);
        expect(bloc.currentPlayingAyah, 6);
      },
    );

    test('NextAyah wraps cleanly at range end and PreviousAyah stays at range start', () async {
      const range = AyahRepeatRange(
        surahNumber: 1,
        startAyah: 2,
        endAyah: 3,
        repeatCount: 3,
      );
      bloc.add(const SetAyahRepeatRange(range: range, startPlayback: true));
      await Future<void>.delayed(const Duration(milliseconds: 700));
      expect(bloc.currentPlayingAyah, 2);

      // PreviousAyah at startAyah (2) stays at 2
      bloc.add(const PreviousAyah());
      await Future<void>.delayed(const Duration(milliseconds: 100));
      expect(bloc.currentPlayingAyah, 2);

      // NextAyah moves to 3
      bloc.add(const NextAyah());
      await Future<void>.delayed(const Duration(milliseconds: 100));
      expect(bloc.currentPlayingAyah, 3);

      // NextAyah at endAyah (3) wraps to startAyah (2)
      bloc.add(const NextAyah());
      await Future<void>.delayed(const Duration(milliseconds: 100));
      expect(bloc.currentPlayingAyah, 2);
    });
  });

  group('AudioRepeatModeSection & AudioRangeActivePill widgets', () {
    testWidgets(
      'switches cleanly between Continuous and Ayah Range without showing conflicting listen-once toggle',
      (tester) async {
        bool isRangeMode = false;

        await tester.pumpWidget(
          ScreenUtilInit(
            designSize: const Size(390, 844),
            builder: (_, _) => MaterialApp(
              locale: const Locale('ar'),
              supportedLocales: AppLocalizations.supportedLocales,
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              home: Scaffold(
                body: StatefulBuilder(
                  builder: (context, setState) => AudioRepeatModeSection(
                    supportsVerseTimings: true,
                    isRangeMode: isRangeMode,
                    surahNumber: 2,
                    totalAyahsInSurah: 286,
                    continuousRepeatCount: 0,
                    playOnce: false,
                    rangeStartAyah: 1,
                    rangeEndAyah: 5,
                    rangeRepeatCount: 3,
                    rangePerAyahRepeat: 0,
                    onModeChanged: (v) => setState(() => isRangeMode = v),
                    onContinuousRepeatChanged: (_) {},
                    onPlayOnceChanged: (_) {},
                    onRangeStartAyahChanged: (_) {},
                    onRangeEndAyahChanged: (_) {},
                    onRangeRepeatCountChanged: (_) {},
                    onRangePerAyahRepeatChanged: (_) {},
                    selectorHeight: 50,
                    itemHeight: 36,
                    maxMenuHeight: 140,
                    labelFontSize: 10,
                    valueFontSize: 14,
                    itemFontSize: 14,
                    iconSize: 18,
                    switchTitleFontSize: 14,
                    switchIconSize: 20,
                    switchPaddingH: 12,
                    switchPaddingV: 4,
                    cardRadius: 12,
                    spacing: 10,
                  ),
                ),
              ),
            ),
          ),
        );

        // Mode switcher matches selectorHeight (50) and Continuous mode shows Switch
        final modeBarSize = tester.getSize(
          find.byKey(const ValueKey('audio_mode_segment_bar')),
        );
        expect(modeBarSize.height, 50.0);
        expect(find.byType(Switch), findsOneWidget);
        expect(find.text('من آية'), findsNothing);

        // Tap Ayah Range segment -> hides Switch, shows unified Range panel with span badge
        await tester.tap(find.text('تكرار نطاق آيات'));
        await tester.pumpAndSettle();

        expect(find.byType(Switch), findsNothing);
        expect(find.text('من آية'), findsOneWidget);
        expect(find.text('إلى آية'), findsOneWidget);
        expect(find.text('تكرار النطاق'), findsOneWidget);
        expect(find.text('١ – ٥'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'AudioRangeActivePill is hidden normally and clears range on tap when active',
      (tester) async {
        final bloc = _StubRangeAudioBloc();
        addTearDown(bloc.close);

        await tester.pumpWidget(
          ScreenUtilInit(
            designSize: const Size(390, 844),
            builder: (_, _) => BlocProvider<AudioBloc>.value(
              value: bloc,
              child: const MaterialApp(
                locale: Locale('ar'),
                supportedLocales: AppLocalizations.supportedLocales,
                localizationsDelegates: AppLocalizations.localizationsDelegates,
                home: Scaffold(body: Center(child: AudioRangeActivePill())),
              ),
            ),
          ),
        );

        // Hidden during normal playback
        expect(find.byIcon(Icons.close_rounded), findsNothing);

        // Activate range -> pill appears
        bloc.add(
          const SetAyahRepeatRange(
            range: AyahRepeatRange(
              surahNumber: 1,
              startAyah: 2,
              endAyah: 5,
              repeatCount: 3,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('٢–٥  •  ١/٣'), findsOneWidget);

        // Tap close icon -> clears range and hides pill
        await tester.tap(find.byIcon(Icons.close_rounded));
        await tester.pumpAndSettle();
        expect(bloc.activeRepeatRange, isNull);
        expect(find.byIcon(Icons.close_rounded), findsNothing);
      },
    );

    testWidgets(
      'AudioSettingsSheetMobile keeps mode switcher aligned with selectors and CTA pinned in Range Mode without overflow',
      (tester) async {
        tester.view.physicalSize = const Size(412, 917);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(
              const MethodChannel('plugins.flutter.io/path_provider'),
              (methodCall) async => '.',
            );

        SharedPreferences.setMockInitialValues({});
        final audioPrefs = await AudioPreferencesService.create();
        final bloc = _StubRangeAudioBloc();
        addTearDown(bloc.close);

        await tester.pumpWidget(
          RepositoryProvider<AudioPreferencesService>.value(
            value: audioPrefs,
            child: BlocProvider<AudioBloc>.value(
              value: bloc,
              child: ScreenUtilInit(
                designSize: const Size(412, 917),
                minTextAdapt: true,
                splitScreenMode: true,
                child: MaterialApp(
                  locale: const Locale('ar'),
                  supportedLocales: AppLocalizations.supportedLocales,
                  localizationsDelegates:
                      AppLocalizations.localizationsDelegates,
                  home: Builder(
                    builder: (context) => Scaffold(
                      body: ElevatedButton(
                        onPressed: () =>
                            showAudioSettingsSheetMobile(context, verseId: 2017),
                        child: const Text('open-audio-sheet'),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('open-audio-sheet'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));

        // In Continuous mode: Type, Reciter, Mode Bar, Repeat, and Listen-Once
        // Switch card ALL share the exact same height (52.0)!
        final typeHeight = tester
            .getSize(find.byType(AudioSelectorButton<String>).first)
            .height;
        final reciterHeight = tester
            .getSize(find.byType(AudioSelectorButton<String>).last)
            .height;
        final modeBarHeight = tester
            .getSize(find.byKey(const ValueKey('audio_mode_segment_bar')))
            .height;
        final repeatHeight = tester
            .getSize(find.byType(AudioSelectorButton<int>).first)
            .height;
        final listenOnceHeight = tester
            .getSize(find.byKey(const ValueKey('audio_listen_once_card')))
            .height;
        expect(typeHeight, closeTo(52.0, 0.5));
        expect(reciterHeight, closeTo(typeHeight, 0.5));
        expect(modeBarHeight, closeTo(typeHeight, 0.5));
        expect(repeatHeight, closeTo(typeHeight, 0.5));
        expect(listenOnceHeight, closeTo(typeHeight, 0.5));

        // Listen-Once switch is scaled compactly (0.80x) and toggles cleanly
        // both when tapping the switch directly and when tapping the row label.
        final scaledTransform = tester.widget<Transform>(
          find.byKey(const ValueKey('audio_listen_once_switch_scale')),
        );
        expect(scaledTransform.transform.entry(0, 0), closeTo(0.80, 0.01));
        expect(scaledTransform.transform.entry(1, 1), closeTo(0.80, 0.01));
        expect(tester.widget<Switch>(find.byType(Switch)).value, isFalse);

        await tester.tap(find.byType(Switch));
        await tester.pump(const Duration(milliseconds: 250));
        expect(tester.widget<Switch>(find.byType(Switch)).value, isTrue);

        await tester.tap(find.text('الاستماع لهذه الآية فقط'));
        await tester.pump(const Duration(milliseconds: 250));
        expect(tester.widget<Switch>(find.byType(Switch)).value, isFalse);

        // Switch to Ayah Range mode
        await tester.tap(find.text('تكرار نطاق آيات'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));

        // Rapid round-trip toggle (Range -> Continuous -> Range) stays clean
        await tester.tap(find.text('تلاوة متواصلة'));
        await tester.pump(const Duration(milliseconds: 50));
        await tester.tap(find.text('تكرار نطاق آيات'));
        await tester.pump(const Duration(milliseconds: 250));

        // Primary CTA button remains pinned and visible inside the viewport
        final ctaRect = tester.getRect(find.text('ابدأ الاستماع'));
        expect(ctaRect.bottom, lessThanOrEqualTo(917.0));
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Mode bar labels keep identical fontSize and bold weight in both states and match other setting labels',
      (tester) async {
        bool isRangeMode = false;

        await tester.pumpWidget(
          ScreenUtilInit(
            designSize: const Size(390, 844),
            builder: (_, _) => MaterialApp(
              locale: const Locale('ar'),
              supportedLocales: AppLocalizations.supportedLocales,
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              home: Scaffold(
                body: StatefulBuilder(
                  builder: (context, setState) => AudioRepeatModeSection(
                    supportsVerseTimings: true,
                    isRangeMode: isRangeMode,
                    surahNumber: 2,
                    totalAyahsInSurah: 286,
                    continuousRepeatCount: 0,
                    playOnce: false,
                    rangeStartAyah: 1,
                    rangeEndAyah: 5,
                    rangeRepeatCount: 3,
                    rangePerAyahRepeat: 0,
                    onModeChanged: (v) => setState(() => isRangeMode = v),
                    onContinuousRepeatChanged: (_) {},
                    onPlayOnceChanged: (_) {},
                    onRangeStartAyahChanged: (_) {},
                    onRangeEndAyahChanged: (_) {},
                    onRangeRepeatCountChanged: (_) {},
                    onRangePerAyahRepeatChanged: (_) {},
                    selectorHeight: 50,
                    itemHeight: 38,
                    maxMenuHeight: 152,
                    labelFontSize: 10,
                    valueFontSize: 14,
                    itemFontSize: 14,
                    iconSize: 18,
                    switchTitleFontSize: 14,
                    switchIconSize: 20,
                    switchPaddingH: 12,
                    switchPaddingV: 4,
                    cardRadius: 12,
                    spacing: 10,
                  ),
                ),
              ),
            ),
          ),
        );

        void verifyIdenticalTypography() {
          final continuousText = tester.widget<Text>(find.text('تلاوة متواصلة'));
          final rangeText = tester.widget<Text>(find.text('تكرار نطاق آيات'));
          expect(continuousText.style?.fontSize, 14.0);
          expect(rangeText.style?.fontSize, 14.0);
          expect(continuousText.style?.fontWeight, FontWeight.w600);
          expect(rangeText.style?.fontWeight, FontWeight.w600);
        }

        // Continuous selected: matches 'بدون تكرار (استمرار)' and 'الاستماع لهذه الآية فقط'
        verifyIdenticalTypography();
        final repeatValueText = tester.widget<Text>(
          find.text('بدون تكرار (استمرار)'),
        );
        final listenOnceText = tester.widget<Text>(
          find.text('الاستماع لهذه الآية فقط'),
        );
        expect(repeatValueText.style?.fontSize, 14.0);
        expect(repeatValueText.style?.fontWeight, FontWeight.w600);
        expect(listenOnceText.style?.fontSize, 14.0);
        expect(listenOnceText.style?.fontWeight, FontWeight.w600);

        // Switch to Range mode -> neither label shrinks or drops weight
        await tester.tap(find.text('تكرار نطاق آيات'));
        await tester.pumpAndSettle();
        verifyIdenticalTypography();

        // Switch back to Continuous mode -> still identical
        await tester.tap(find.text('تلاوة متواصلة'));
        await tester.pumpAndSettle();
        verifyIdenticalTypography();
      },
    );

    testWidgets(
      'AudioSelectorButton opens a 286-ayah popup menu lazily via ListView.builder without building all rows',
      (tester) async {
        tester.view.physicalSize = const Size(412, 917);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final builtIndices = <int>{};
        int selectedAyah = 150;
        final ayahs = List<int>.generate(286, (i) => i + 1);

        await tester.pumpWidget(
          ScreenUtilInit(
            designSize: const Size(412, 917),
            builder: (_, _) => MaterialApp(
              locale: const Locale('ar'),
              supportedLocales: AppLocalizations.supportedLocales,
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              home: Scaffold(
                body: Padding(
                  padding: const EdgeInsets.all(20),
                  child: StatefulBuilder(
                    builder: (context, setState) => AudioSelectorButton<int>(
                      icon: Icons.start_rounded,
                      label: 'من آية',
                      value: selectedAyah,
                      items: ayahs,
                      height: 50,
                      itemHeight: 38,
                      maxHeight: 200,
                      onChanged: (v) => setState(() => selectedAyah = v),
                      labelBuilder: (ayah) {
                        builtIndices.add(ayah);
                        return 'الآية $ayah';
                      },
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Before opening menu, only the button's active value (150) is formatted.
        expect(builtIndices, {150});
        builtIndices.clear();

        // Open 286-item popup menu: must inflate lazily (< 30 rows, NOT all 286!)
        await tester.tap(find.byType(AudioSelectorButton<int>));
        await tester.pumpAndSettle();

        expect(find.byType(ListView), findsOneWidget);
        expect(builtIndices.length, lessThan(30));
        expect(find.text('الآية 151'), findsOneWidget);

        // Select Ayah 151 cleanly
        await tester.tap(find.text('الآية 151'));
        await tester.pumpAndSettle();
        expect(selectedAyah, 151);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
