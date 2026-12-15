// ignore_for_file: depend_on_referenced_packages
import 'dart:async';
import 'dart:io';

import 'package:audio_service/audio_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_platform_interface/just_audio_platform_interface.dart';
import 'package:tabattal/core/constants/quran_metadata.dart';
import 'package:tabattal/core/network/audio_download_manager.dart';
import 'package:tabattal/core/services/audio_preferences_service.dart';
import 'package:tabattal/core/services/quran_audio_handler.dart';
import 'package:tabattal/features/quran_audio/data/models/surah_timing_model.dart';
import 'package:tabattal/features/quran_audio/data/services/surah_audio_timing_service.dart';
import 'package:tabattal/features/quran_audio/presentation/bloc/audio_bloc.dart';
import 'package:tabattal/features/quran_audio/presentation/bloc/audio_event.dart';
import 'package:tabattal/features/quran_audio/presentation/bloc/audio_state.dart';

class _MockPlatform extends JustAudioPlatform {
  late _MockPlayer player;
  Object? loadException;

  @override
  Future<AudioPlayerPlatform> init(InitRequest request) async {
    player = _MockPlayer(request.id, this);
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
  _MockPlayer(super.id, this._platform);
  final _MockPlatform _platform;
  final events = StreamController<PlaybackEventMessage>.broadcast();
  final seeks = <Duration>[];

  /// Simulates a native pipeline landing a seek on an audio frame before the
  /// requested timestamp (e.g. Windows Media Foundation frame snapping).
  /// Positive/negative values shift the broadcast landing position.
  Duration seekLandingSkew = Duration.zero;

  @override
  Stream<PlaybackEventMessage> get playbackEventMessageStream => events.stream;

  Duration _currentPos = Duration.zero;
  int _currentIndex = 0;

  void broadcast([
    ProcessingStateMessage state = ProcessingStateMessage.ready,
    Duration position = Duration.zero,
    int? currentIndex,
  ]) {
    if (currentIndex != null) {
      _currentIndex = currentIndex;
    }
    events.add(
      PlaybackEventMessage(
        processingState: state,
        updateTime: DateTime.now(),
        updatePosition: position,
        bufferedPosition: const Duration(minutes: 5),
        duration: const Duration(minutes: 5),
        currentIndex: _currentIndex,
        icyMetadata: null,
        androidAudioSessionId: null,
      ),
    );
  }

  LoadRequest? lastLoadRequest;
  int loadCount = 0;
  LoopModeMessage? lastLoopMode;

  @override
  Future<LoadResponse> load(LoadRequest request) async {
    lastLoadRequest = request;
    loadCount++;
    final exception = _platform.loadException;
    if (exception != null) {
      throw exception;
    }
    _currentPos = request.initialPosition ?? Duration.zero;
    _currentIndex = request.initialIndex ?? 0;
    broadcast(ProcessingStateMessage.ready, _currentPos, _currentIndex);
    return LoadResponse(duration: const Duration(minutes: 5));
  }

  @override
  Future<PlayResponse> play(PlayRequest request) async {
    broadcast(ProcessingStateMessage.ready, _currentPos, _currentIndex);
    return PlayResponse();
  }

  @override
  Future<PauseResponse> pause(PauseRequest request) async {
    broadcast(ProcessingStateMessage.ready, _currentPos, _currentIndex);
    return PauseResponse();
  }

  @override
  Future<SeekResponse> seek(SeekRequest request) async {
    _currentPos = (request.position ?? Duration.zero) + seekLandingSkew;
    seeks.add(request.position ?? Duration.zero);
    if (request.index != null) {
      _currentIndex = request.index!;
    }
    broadcast(ProcessingStateMessage.ready, _currentPos, _currentIndex);
    return SeekResponse();
  }

  @override
  Future<SetVolumeResponse> setVolume(SetVolumeRequest request) async =>
      SetVolumeResponse();

  @override
  Future<SetSpeedResponse> setSpeed(SetSpeedRequest request) async =>
      SetSpeedResponse();

  @override
  Future<SetLoopModeResponse> setLoopMode(SetLoopModeRequest request) async {
    lastLoopMode = request.loopMode;
    return SetLoopModeResponse();
  }

  @override
  Future<SetShuffleModeResponse> setShuffleMode(
    SetShuffleModeRequest request,
  ) async => SetShuffleModeResponse();

  @override
  Future<SetPitchResponse> setPitch(SetPitchRequest request) async =>
      SetPitchResponse();
}

class _MockPreferencesService extends Fake implements AudioPreferencesService {
  String _cat = 'مرتل';
  String _rec = 'محمد صديق المنشاوي';
  int _repeat = 1;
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
  String appLocale = 'ar';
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

class _MockDownloadManager extends Fake implements AudioDownloadManager {
  bool throwError = false;
  String? mockLocalSurah;
  String? mockLocalVerse;

  @override
  Future<String> getReciterDirectory(
    String category,
    String reciterKey,
  ) async => '/mock/reciter';

  @override
  Future<String?> getLocalVersePath(
    String category,
    String reciterKey,
    int verseId,
  ) async => mockLocalVerse;

  @override
  Future<String?> getLocalSurahPath(
    String category,
    String reciterKey,
    int surah,
  ) async => mockLocalSurah;

  @override
  Future<void> autoCacheSurah(
    String category,
    String reciterKey,
    int surah,
  ) async {}

  @override
  Future<String?> getOrPrecacheStreamingSurah({
    required String category,
    required String reciterKey,
    required int surahNumber,
    required String remoteUrl,
    Duration timeout = const Duration(seconds: 4),
  }) async => null;

  @override
  Future<String> getVerseAudioPath(
    String category,
    String reciterKey,
    int surah,
    int ayah,
  ) async {
    if (throwError) {
      throw Exception("Network error loading ayah");
    }
    final surahStr = surah.toString().padLeft(3, '0');
    final ayahStr = ayah.toString().padLeft(3, '0');
    return 'https://everyayah.com/data/$reciterKey/$surahStr$ayahStr.mp3';
  }
}

class _MockAudioHandler extends Fake implements QuranAudioHandler {
  final _actionSubject = StreamController<QuranAudioAction>.broadcast();
  late AudioPlayer _player;
  MediaItem? lastUpdatedItem;
  String? lastStoppedTitle;
  String? lastStoppedSubtitle;

  _MockAudioHandler() {
    _player = AudioPlayer();
  }

  @override
  Stream<QuranAudioAction> get actions => _actionSubject.stream;

  @override
  AudioPlayer get player => _player;

  @override
  Future<void> updateItem(MediaItem item) async {
    lastUpdatedItem = item;
  }

  @override
  Future<void> showStoppedNotification({
    required String title,
    required String subtitle,
  }) async {
    lastStoppedTitle = title;
    lastStoppedSubtitle = subtitle;
  }

  int stopCalls = 0;
  int stopQuietlyCalls = 0;

  @override
  Future<void> stop() async {
    stopCalls++;
    _actionSubject.add(QuranAudioAction.stop);
    await _player.stop();
  }

  @override
  Future<void> stopQuietly() async {
    stopQuietlyCalls++;
    await _player.stop();
  }
}

class _MockTimingService extends Fake implements SurahAudioTimingService {
  bool returnNull = false;
  bool returnDirectNoTimings = false;

  @override
  Future<SurahTimings?> getSurahTimings({
    required String reciterPath,
    required int surahNumber,
  }) async {
    if (returnNull || surahNumber == 999) return null;
    if (returnDirectNoTimings) {
      return const SurahTimings(
        surah: 1,
        audioUrl: 'https://download.quranicaudio.com/quran/huthayfi/001.mp3',
        verseTimings: [],
      );
    }
    if (surahNumber == 1) {
      return const SurahTimings(
        surah: 1,
        audioUrl: 'https://download.quranicaudio.com/quran/minshawi/001.mp3',
        verseTimings: [
          VerseTimestamp(
            surah: 1,
            ayah: 1,
            start: Duration.zero,
            end: Duration(seconds: 5),
          ),
          VerseTimestamp(
            surah: 1,
            ayah: 2,
            start: Duration(seconds: 5),
            end: Duration(seconds: 11),
          ),
          VerseTimestamp(
            surah: 1,
            ayah: 3,
            start: Duration(seconds: 11),
            end: Duration(seconds: 16),
          ),
          VerseTimestamp(
            surah: 1,
            ayah: 4,
            start: Duration(seconds: 16),
            end: Duration(seconds: 21),
          ),
          VerseTimestamp(
            surah: 1,
            ayah: 5,
            start: Duration(seconds: 21),
            end: Duration(seconds: 28),
          ),
          VerseTimestamp(
            surah: 1,
            ayah: 6,
            start: Duration(seconds: 28),
            end: Duration(seconds: 35),
          ),
          VerseTimestamp(
            surah: 1,
            ayah: 7,
            start: Duration(seconds: 35),
            end: Duration(seconds: 48),
          ),
        ],
      );
    }
    return const SurahTimings(
      surah: 2,
      audioUrl: 'https://download.quranicaudio.com/quran/minshawi/002.mp3',
      verseTimings: [
        VerseTimestamp(
          surah: 2,
          ayah: 1,
          start: Duration.zero,
          end: Duration(seconds: 8),
        ),
        VerseTimestamp(
          surah: 2,
          ayah: 2,
          start: Duration(seconds: 8),
          end: Duration(seconds: 18),
        ),
      ],
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late _MockPlatform mockPlatform;
  late _MockAudioHandler mockHandler;
  late _MockPreferencesService mockPrefs;
  late _MockDownloadManager mockDownload;
  late _MockTimingService mockTiming;
  late AudioBloc bloc;

  setUpAll(() {
    mockPlatform = _MockPlatform();
    JustAudioPlatform.instance = mockPlatform;
  });

  setUp(() {
    mockHandler = _MockAudioHandler();
    mockPrefs = _MockPreferencesService();
    mockDownload = _MockDownloadManager();
    mockTiming = _MockTimingService();

    bloc = AudioBloc(
      mockHandler,
      mockDownload,
      mockPrefs,
      timingService: mockTiming,
    );
  });

  tearDown(() async {
    await bloc.close();
  });

  group('Continuous Surah Audio Engine - AudioBloc Tests', () {
    test('Initial state is AudioIdle', () {
      expect(bloc.state, isA<AudioIdle>());
      expect(bloc.currentReciter, 'محمد صديق المنشاوي');
      expect(bloc.currentRepeatCount, 1);
    });

    test(
      'PlayVerse emits AudioLoading then AudioPlaying with correct verseId',
      () async {
        final states = <AudioState>[];
        final sub = bloc.stream.listen(states.add);

        bloc.add(const PlayVerse('', 1001));
        await Future.delayed(const Duration(milliseconds: 100));

        expect(states, [
          isA<AudioLoading>(),
          isA<AudioPlaying>().having(
            (s) => s.currentVerseId,
            'currentVerseId',
            1001,
          ),
        ]);

        await sub.cancel();
      },
    );

    test(
      'NextAyah within same surah advances ayah via sub-millisecond seek',
      () async {
        final states = <AudioState>[];
        final sub = bloc.stream.listen(states.add);

        // Play 1:1 first
        bloc.add(const PlayVerse('', 1001));
        await Future.delayed(const Duration(milliseconds: 50));

        // Advance to 1:2
        bloc.add(const NextAyah());
        await Future.delayed(const Duration(milliseconds: 50));

        expect(
          states.last,
          isA<AudioPlaying>().having(
            (s) => s.currentVerseId,
            'currentVerseId',
            1002,
          ),
        );

        await sub.cancel();
      },
    );

    test('PreviousAyah within same surah rewinds to previous ayah', () async {
      final states = <AudioState>[];
      final sub = bloc.stream.listen(states.add);

      // Play 1:2 first
      bloc.add(const PlayVerse('', 1002));
      await Future.delayed(const Duration(milliseconds: 50));

      // Rewind to 1:1
      bloc.add(const PreviousAyah());
      await Future.delayed(const Duration(milliseconds: 50));

      expect(
        states.last,
        isA<AudioPlaying>().having(
          (s) => s.currentVerseId,
          'currentVerseId',
          1001,
        ),
      );

      await sub.cancel();
    });

    test('PauseAudio and ResumeAudio transition state faithfully', () async {
      final states = <AudioState>[];
      final sub = bloc.stream.listen(states.add);

      bloc.add(const PlayVerse('', 1003));
      await Future.delayed(const Duration(milliseconds: 50));

      bloc.add(const PauseAudio());
      await Future.delayed(const Duration(milliseconds: 50));
      expect(
        states.last,
        isA<AudioPaused>().having(
          (s) => s.currentVerseId,
          'currentVerseId',
          1003,
        ),
      );

      bloc.add(const ResumeAudio());
      await Future.delayed(const Duration(milliseconds: 50));
      expect(
        states.last,
        isA<AudioPlaying>().having(
          (s) => s.currentVerseId,
          'currentVerseId',
          1003,
        ),
      );

      await sub.cancel();
    });

    test('StopAudio resets state to AudioIdle', () async {
      final states = <AudioState>[];
      final sub = bloc.stream.listen(states.add);

      bloc.add(const PlayVerse('', 1001));
      await Future.delayed(const Duration(milliseconds: 50));

      bloc.add(const StopAudio());
      await Future.delayed(const Duration(milliseconds: 50));

      expect(states.last, isA<AudioIdle>());

      await sub.cancel();
    });

    test(
      'ChangeRepeatCount saves to preferences and updates active state',
      () async {
        bloc.add(const PlayVerse('', 1001));
        await Future.delayed(const Duration(milliseconds: 50));

        bloc.add(const ChangeRepeatCount(3));
        await Future.delayed(const Duration(milliseconds: 50));

        expect(bloc.currentRepeatCount, 3);
        expect(mockPrefs.repeatCount, 3);
      },
    );

    test('PlayVerse with same surah performs instant seek without re-loading audio', () async {
      final states = <AudioState>[];
      final sub = bloc.stream.listen(states.add);

      bloc.add(const PlayVerse('', 1001));
      await Future.delayed(const Duration(milliseconds: 50));

      // Direct tap on Ayah 5 within same Surah
      bloc.add(const PlayVerse('', 1005));
      await Future.delayed(const Duration(milliseconds: 50));

      // Notice NO second AudioLoading() is emitted because the surah is already loaded!
      final loadingCount = states.whereType<AudioLoading>().length;
      expect(loadingCount, 1);
      expect(
        states.last,
        isA<AudioPlaying>().having(
          (s) => s.currentVerseId,
          'currentVerseId',
          1005,
        ),
      );

      await sub.cancel();
    });

    test('PlayVerse emits AudioError when stream cannot be loaded', () async {
      mockTiming.returnNull = true;
      mockDownload.throwError = true;

      final states = <AudioState>[];
      final sub = bloc.stream.listen(states.add);

      bloc.add(const PlayVerse('', 1001));
      await Future.delayed(const Duration(milliseconds: 50));

      expect(states.any((s) => s is AudioError), isTrue);

      await sub.cancel();
    });

    test('Direct full surah stream without verse timestamps plays continuously and supports skip/seek', () async {
      mockTiming.returnDirectNoTimings = true;

      final states = <AudioState>[];
      final sub = bloc.stream.listen(states.add);

      bloc.add(const PlayVerse('', 1001));
      await Future.delayed(const Duration(milliseconds: 50));

      expect(
        states.any((s) => s is AudioPlaying && s.currentVerseId == 1001),
        isTrue,
      );

      // Next Ayah in direct stream skips 15 seconds forward
      bloc.add(const NextAyah());
      await Future.delayed(const Duration(milliseconds: 50));

      // Direct tap within same surah preserves continuous playback
      bloc.add(const PlayVerse('', 1005));
      await Future.delayed(const Duration(milliseconds: 50));

      final loadingCount = states.whereType<AudioLoading>().length;
      expect(loadingCount, 1);
      expect(
        states.last,
        isA<AudioPlaying>().having(
          (s) => s.currentVerseId,
          'currentVerseId',
          1005,
        ),
      );

      // Previous Ayah rewinds
      bloc.add(const PreviousAyah());
      await Future.delayed(const Duration(milliseconds: 50));

      await sub.cancel();
    });

    test('Switching reciter or playing surah without verse timings resets to ayah 1, emits isTimingUnavailable: true, and clears active timings', () async {
      mockTiming.returnDirectNoTimings = true;

      final states = <AudioState>[];
      final sub = bloc.stream.listen(states.add);

      // Play ayah 50 of Surah 27 (27050) with a reciter that lacks verse timings
      bloc.add(const PlayVerse('', 27050));
      await Future.delayed(const Duration(milliseconds: 50));

      final playState = states.whereType<AudioPlaying>().firstOrNull;
      expect(playState, isNotNull);
      expect(playState!.currentVerseId, 27001);
      expect(playState.isTimingUnavailable, isTrue);
      expect(bloc.hasActiveVerseTimings, isFalse);

      await sub.cancel();
    });

    test('Direct full surah stream repeat count change updates preferences and active state', () async {
      mockTiming.returnDirectNoTimings = true;

      bloc.add(const PlayVerse('', 1001));
      await Future.delayed(const Duration(milliseconds: 50));

      bloc.add(const ChangeRepeatCount(-1));
      await Future.delayed(const Duration(milliseconds: 50));

      expect(bloc.currentRepeatCount, -1);
      expect(mockPrefs.repeatCount, -1);
    });

    test('ChangeReciter with restartPlayback: false does not emit duplicate play events', () async {
      final states = <AudioState>[];
      final sub = bloc.stream.listen(states.add);

      // 1. Start playback on ayah 1001
      bloc.add(const PlayVerse('', 1001));
      await Future.delayed(const Duration(milliseconds: 60));

      final playStateCountBefore = states.whereType<AudioPlaying>().length;
      expect(playStateCountBefore, 1);

      // 2. Change reciter with restartPlayback: false (e.g. from bottom sheet)
      bloc.add(
        const ChangeReciter(
          'مرتل',
          'محمود خليل الحصري',
          restartPlayback: false,
        ),
      );
      await Future.delayed(const Duration(milliseconds: 60));

      // Notice reciter is saved without triggering duplicate PlayVerse!
      expect(bloc.currentReciter, 'محمود خليل الحصري');
      final playStateCountAfter = states.whereType<AudioPlaying>().length;
      expect(playStateCountAfter, playStateCountBefore);

      await sub.cancel();
    });

    test('PlayVerse offline falls back to local full surah file', () async {
      mockTiming.returnNull = true; // Simulating offline - no timing service
      mockDownload.mockLocalSurah = '/local/surahs/001.mp3';

      final states = <AudioState>[];
      final sub = bloc.stream.listen(states.add);

      bloc.add(const PlayVerse('', 1001));
      await Future.delayed(const Duration(milliseconds: 60));

      expect(
        states.any((s) => s is AudioPlaying && s.currentVerseId == 1001),
        isTrue,
      );

      await sub.cancel();
    });

    test('PlayVerse offline falls back to local verse file when full surah is unavailable', () async {
      mockTiming.returnNull = true; // Offline
      mockDownload.mockLocalSurah = null;
      mockDownload.mockLocalVerse = '/local/verses/1001.mp3';

      final states = <AudioState>[];
      final sub = bloc.stream.listen(states.add);

      bloc.add(const PlayVerse('', 1001));
      await Future.delayed(const Duration(milliseconds: 60));

      expect(
        states.any((s) => s is AudioPlaying && s.currentVerseId == 1001),
        isTrue,
      );

      await sub.cancel();
    });

    test(
      'PlayVerse offline emits audioErrorNoInternet when no local files exist',
      () async {
        mockTiming.returnNull = true; // Offline
        mockDownload.mockLocalSurah = null;
        mockDownload.mockLocalVerse = null;

        final states = <AudioState>[];
        final sub = bloc.stream.listen(states.add);

        bloc.add(const PlayVerse('', 1001));
        await Future.delayed(const Duration(milliseconds: 60));

        expect(
          states.any(
            (s) => s is AudioError && s.message == 'audioErrorNoInternet',
          ),
          isTrue,
        );

        await sub.cancel();
      },
    );

    test('SurahDeletedEvent hot-swaps active playing local surah to remote stream without error', () async {
      mockDownload.mockLocalSurah = '/local/surahs/001.mp3';

      final states = <AudioState>[];
      final sub = bloc.stream.listen(states.add);

      // Start playing local surah 1
      bloc.add(const PlayVerse('', 1001));
      await Future.delayed(const Duration(milliseconds: 60));

      expect(
        states.any((s) => s is AudioPlaying && s.currentVerseId == 1001),
        isTrue,
      );

      // Now user deletes surah 1
      bloc.add(
        const SurahDeletedEvent(
          surahNumber: 1,
          category: 'murattal',
          reciterKey: 'abdul_basit',
        ),
      );
      await Future.delayed(const Duration(milliseconds: 60));

      // Playback remains in AudioPlaying state without throwing AudioError
      expect(
        states.last,
        isA<AudioPlaying>().having(
          (s) => s.currentVerseId,
          'currentVerseId',
          1001,
        ),
      );
      expect(states.any((s) => s is AudioError), isFalse);

      await sub.cancel();
    });

    test('PlayVerse within same surah falls back to remote stream if local file was deleted', () async {
      mockDownload.mockLocalSurah = '/local/surahs/non_existent_001.mp3';

      final states = <AudioState>[];
      final sub = bloc.stream.listen(states.add);

      // Start playing
      bloc.add(const PlayVerse('', 1001));
      await Future.delayed(const Duration(milliseconds: 60));

      expect(
        states.any((s) => s is AudioPlaying && s.currentVerseId == 1001),
        isTrue,
      );

      // Now mock that the local file is no longer on disk / deleted
      mockDownload.mockLocalSurah = null;

      // User jumps to ayah 3 within the same surah
      bloc.add(const PlayVerse('', 1003));
      await Future.delayed(const Duration(milliseconds: 60));

      // Successfully transitioned to ayah 3 via remote stream without error
      expect(
        states.last,
        isA<AudioPlaying>().having(
          (s) => s.currentVerseId,
          'currentVerseId',
          1003,
        ),
      );
      expect(states.any((s) => s is AudioError), isFalse);

      await sub.cancel();
    });

    test('SurahDownloadedEvent auto-promotes active stream to local offline file without error', () async {
      mockDownload.mockLocalSurah = null; // Start with streaming

      final states = <AudioState>[];
      final sub = bloc.stream.listen(states.add);

      // Start playing via stream
      bloc.add(const PlayVerse('', 1001));
      await Future.delayed(const Duration(milliseconds: 60));

      expect(
        states.any((s) => s is AudioPlaying && s.currentVerseId == 1001),
        isTrue,
      );

      // Now surah finishes downloading
      mockDownload.mockLocalSurah = '/local/surahs/001.mp3';
      bloc.add(
        const SurahDownloadedEvent(
          surahNumber: 1,
          category: 'murattal',
          reciterKey: 'abdul_basit',
        ),
      );
      await Future.delayed(const Duration(milliseconds: 60));

      // Playback continues playing smoothly as local file
      expect(
        states.last,
        isA<AudioPlaying>().having(
          (s) => s.currentVerseId,
          'currentVerseId',
          1001,
        ),
      );
      expect(states.any((s) => s is AudioError), isFalse);

      await sub.cancel();
    });

    test('Streaming mode: playing ayah 1 does not send explicit initialPosition to setAudioSource avoiding native seek-to-0 buffer flush stutter', () async {
      mockDownload.mockLocalSurah = null; // Streaming mode

      bloc.add(const PlayVerse('', 1001));
      await Future.delayed(const Duration(milliseconds: 60));

      expect(
        bloc.state,
        isA<AudioPlaying>().having(
          (s) => s.currentVerseId,
          'currentVerseId',
          1001,
        ),
      );
      // Must be null to avoid scheduling an explicit seek-to-0 in ExoPlayer/AVPlayer/WinRT
      expect(mockPlatform.player.lastLoadRequest?.initialPosition, isNull);
    });

    test('Streaming mode: playing ayah > 1 passes initialPosition with 50ms safety offset', () async {
      mockDownload.mockLocalSurah = null; // Streaming mode

      bloc.add(const PlayVerse('', 1002));
      await Future.delayed(const Duration(milliseconds: 60));

      expect(
        bloc.state,
        isA<AudioPlaying>().having(
          (s) => s.currentVerseId,
          'currentVerseId',
          1002,
        ),
      );
      // Ayah 2 starts at 5 seconds; +50ms keeps the native landing inside ayah 2
      expect(
        mockPlatform.player.lastLoadRequest?.initialPosition,
        equals(const Duration(milliseconds: 5050)),
      );
    });

    test(
      'Media notification title includes Ayah for reciters with verse tracking',
      () async {
        mockPrefs.appLocale = 'ar';
        bloc.add(const PlayVerse('', 1001));
        await Future.delayed(const Duration(milliseconds: 60));

        expect(mockHandler.lastUpdatedItem?.title, contains('آية'));
        expect(
          mockHandler.lastUpdatedItem?.title,
          equals('${QuranMetadata.getSurahNameWithTashkeel(1)} • آية ١'),
        );

        // Test English locale
        mockPrefs.appLocale = 'en';
        bloc.add(const PlayVerse('', 1002));
        await Future.delayed(const Duration(milliseconds: 60));

        expect(mockHandler.lastUpdatedItem?.title, contains('Ayah'));
        expect(
          mockHandler.lastUpdatedItem?.title,
          equals('Surah ${QuranMetadata.getSurahNameEnglish(1)} • Ayah 2'),
        );
      },
    );

    test('Media notification title omits Ayah for untimed reciters without verse tracking', () async {
      mockTiming.returnDirectNoTimings = true;

      // Arabic locale
      mockPrefs.appLocale = 'ar';
      bloc.add(const PlayVerse('', 1001));
      await Future.delayed(const Duration(milliseconds: 60));

      expect(mockHandler.lastUpdatedItem?.title, isNot(contains('آية')));
      expect(
        mockHandler.lastUpdatedItem?.title,
        equals(QuranMetadata.getSurahNameWithTashkeel(1)),
      );

      // English locale
      mockPrefs.appLocale = 'en';
      bloc.add(const PlayVerse('', 1001));
      await Future.delayed(const Duration(milliseconds: 60));

      expect(mockHandler.lastUpdatedItem?.title, isNot(contains('Ayah')));
      expect(
        mockHandler.lastUpdatedItem?.title,
        equals('Surah ${QuranMetadata.getSurahNameEnglish(1)}'),
      );
    });

    test('Stopped notification omits Ayah and customizes subtitle for untimed reciters', () async {
      mockTiming.returnDirectNoTimings = true;
      mockPrefs.appLocale = 'ar';

      bloc.add(const PlayVerse('', 1001));
      await Future.delayed(const Duration(milliseconds: 60));

      bloc.add(
        AudioPlatformError(
          PlayerException(0, 'Failed host lookup socketexception', 0),
        ),
      );
      await Future.delayed(const Duration(milliseconds: 60));

      expect(
        mockHandler.lastStoppedTitle,
        equals('${QuranMetadata.getSurahNameWithTashkeel(1)} (توقفت)'),
      );
      expect(mockHandler.lastStoppedTitle, isNot(contains('آية')));
      expect(
        mockHandler.lastStoppedSubtitle,
        equals('يلزم الإنترنت لتشغيل السور غير المحملة'),
      );
    });

    test('Switching to untimed reciter emits AudioPlaying with isTimingUnavailable=true and preserves flag on resume and state change', () async {
      // 1. Play initially with timed reciter
      mockTiming.returnDirectNoTimings = false;
      bloc.add(const PlayVerse('', 1001));
      await Future.delayed(const Duration(milliseconds: 60));
      expect(bloc.state, isA<AudioPlaying>());
      expect((bloc.state as AudioPlaying).isTimingUnavailable, isFalse);

      // 2. Switch to untimed reciter
      mockTiming.returnDirectNoTimings = true;
      bloc.add(
        const ChangeReciter(
          'famousReciters',
          'ماهر المعيقلي',
          restartPlayback: true,
        ),
      );
      await Future.delayed(const Duration(milliseconds: 100));

      expect(bloc.state, isA<AudioPlaying>());
      expect((bloc.state as AudioPlaying).isTimingUnavailable, isTrue);

      // 3. Pause and Resume - should preserve isTimingUnavailable=true
      bloc.add(const PauseAudio());
      await Future.delayed(const Duration(milliseconds: 40));
      expect(bloc.state, isA<AudioPaused>());

      bloc.add(const ResumeAudio());
      await Future.delayed(const Duration(milliseconds: 40));
      expect(bloc.state, isA<AudioPlaying>());
      expect((bloc.state as AudioPlaying).isTimingUnavailable, isTrue);

      // 4. AudioStateChanged event from player stream - should preserve isTimingUnavailable=true
      bloc.add(const AudioStateChanged(isPlaying: true));
      await Future.delayed(const Duration(milliseconds: 40));
      expect(bloc.state, isA<AudioPlaying>());
      expect((bloc.state as AudioPlaying).isTimingUnavailable, isTrue);
    });

    test('NextAyah seeks to verse start + 50ms safety offset', () async {
      bloc.add(const PlayVerse('', 1001));
      await Future.delayed(const Duration(milliseconds: 60));

      bloc.add(const NextAyah());
      await Future.delayed(const Duration(milliseconds: 60));

      // Ayah 2 starts at 5 seconds; the +50ms offset guarantees the native
      // pipeline lands inside ayah 2 instead of on ayah 1's trailing frame.
      expect(
        mockPlatform.player.seeks.last,
        equals(const Duration(milliseconds: 5050)),
      );
    });

    test('Seek landing at previous verse tail after NextAyah is guarded and repeat logic stays intact', () async {
      bloc.add(const ChangeRepeatCount(2));
      bloc.add(const PlayVerse('', 1001));
      await Future.delayed(const Duration(milliseconds: 60));

      // Simulate a slow seek that lands on ayah 1's trailing frame
      // (13ms before ayah 2's start at 5s), like Windows Media Foundation.
      mockPlatform.player.seekLandingSkew = const Duration(milliseconds: -63);
      bloc.add(const NextAyah());
      await Future.delayed(const Duration(milliseconds: 350));

      // The transient landing must not rewind verse tracking nor re-trigger
      // a bogus repeat of ayah 1 (the old symptom-2 bug).
      expect(bloc.currentPlayingAyah, 2);
      expect(
        mockPlatform.player.seeks.where((p) => p == Duration.zero),
        isEmpty,
      );
      expect(
        bloc.state,
        isA<AudioPlaying>().having(
          (s) => s.currentVerseId,
          'currentVerseId',
          1002,
        ),
      );

      // Once the corrected position arrives inside ayah 2, the lock releases
      // and normal repeat tracking resumes: end of ayah 2 triggers its repeat.
      mockPlatform.player.seekLandingSkew = Duration.zero;
      mockPlatform.player.broadcast(
        ProcessingStateMessage.ready,
        const Duration(milliseconds: 5050),
      );
      await Future.delayed(const Duration(milliseconds: 350));
      mockPlatform.player.broadcast(
        ProcessingStateMessage.ready,
        const Duration(milliseconds: 10950),
      );
      await Future.delayed(const Duration(milliseconds: 350));

      expect(mockPlatform.player.seeks.length, 2);
      expect(
        mockPlatform.player.seeks.last,
        equals(const Duration(milliseconds: 5050)),
      );
      expect(bloc.currentPlayingAyah, 2);
    });

    test(
      'Repeat twice replays the verse exactly once more without counter reset',
      () async {
        bloc.add(const ChangeRepeatCount(2));
        bloc.add(const PlayVerse('', 1001));
        // Let the seek echo hold expire so the initial-load lock releases.
        await Future.delayed(const Duration(milliseconds: 700));
        expect(mockPlatform.player.seeks, isEmpty);

        // End of ayah 1 -> repeat seek #1 back to its start.
        mockPlatform.player.broadcast(
          ProcessingStateMessage.ready,
          const Duration(milliseconds: 4950),
        );
        await Future.delayed(const Duration(milliseconds: 700));
        expect(mockPlatform.player.seeks, [Duration.zero]);

        // Second pass through the end: repeat count exhausted -> no more seeks.
        mockPlatform.player.broadcast(
          ProcessingStateMessage.ready,
          const Duration(milliseconds: 4950),
        );
        await Future.delayed(const Duration(milliseconds: 700));

        expect(mockPlatform.player.seeks, [Duration.zero]);
      },
    );

    test('Play once stops after completing all repeats instead of advancing to next ayah', () async {
      bloc.add(const ChangeRepeatCount(2));
      bloc.add(const ChangePlayOnce(true));
      bloc.add(const PlayVerse('', 1001));
      await Future.delayed(const Duration(milliseconds: 700));

      // First pass ends -> repeat seek #1.
      mockPlatform.player.broadcast(
        ProcessingStateMessage.ready,
        const Duration(milliseconds: 4950),
      );
      await Future.delayed(const Duration(milliseconds: 700));
      expect(mockPlatform.player.seeks, [Duration.zero]);

      // Second pass ends -> repeats exhausted -> must stop, not advance.
      mockPlatform.player.broadcast(
        ProcessingStateMessage.ready,
        const Duration(milliseconds: 4950),
      );
      await Future.delayed(const Duration(milliseconds: 700));

      expect(bloc.state, isA<AudioIdle>());
    });

    test('HTTP 404 PlayerException (without verbose text) emits audioErrorFileNotFound instead of audioErrorNoInternet', () async {
      mockPlatform.loadException = PlayerException(404, 'Source error', null);
      addTearDown(() => mockPlatform.loadException = null);

      bloc.add(const PlayVerse('', 3001));
      await Future.delayed(const Duration(milliseconds: 100));

      expect(bloc.state, const AudioError('audioErrorFileNotFound'));
      expect(bloc.activeOrLoadingSurah, isNull);
    });

    test('Network connectivity PlayerException still emits audioErrorNoInternet and clears activeOrLoadingSurah', () async {
      mockPlatform.loadException = PlayerException(
        -1,
        'Source error: Failed host lookup',
        null,
      );
      addTearDown(() => mockPlatform.loadException = null);

      bloc.add(const PlayVerse('', 3001));
      await Future.delayed(const Duration(milliseconds: 100));

      expect(bloc.state, const AudioError('audioErrorNoInternet'));
      expect(bloc.activeOrLoadingSurah, isNull);
    });

    test('ChangeReciter clears activeOrLoadingSurah and invalidates stale in-flight SurahDownloadedEvent swaps', () async {
      bloc.add(const PlayVerse('', 1001));
      await Future.delayed(const Duration(milliseconds: 100));
      expect(bloc.currentPlayingSurah, 1);

      final localFile = File(
        '${Directory.systemTemp.path}/tabattal_race_001.mp3',
      );
      localFile.writeAsBytesSync([1, 2, 3]);
      addTearDown(() {
        if (localFile.existsSync()) localFile.deleteSync();
      });

      final loadsBefore = mockPlatform.player.loadCount;
      final subsequentStates = <AudioState>[];
      final sub = bloc.stream.listen(subsequentStates.add);
      addTearDown(sub.cancel);

      mockDownload.mockLocalSurah = localFile.path;
      bloc.add(
        const SurahDownloadedEvent(
          surahNumber: 1,
          category: 'مرتل',
          reciterKey: 'محمد صديق المنشاوي',
        ),
      );
      bloc.add(
        const ChangeReciter('مرتل', 'أحمد النفيس', restartPlayback: false),
      );
      await Future.delayed(const Duration(milliseconds: 120));

      expect(bloc.currentReciter, 'أحمد النفيس');
      expect(bloc.activeOrLoadingSurah, isNull);
      expect(bloc.currentPlayingSurah, isNull);
      expect(mockPlatform.player.loadCount, loadsBefore);
      expect(subsequentStates, isEmpty);
    });

    test(
      'SurahDownloadedEvent keeps AudioPaused when player is paused',
      () async {
        bloc.add(const PlayVerse('', 1001));
        await Future.delayed(const Duration(milliseconds: 100));
        bloc.add(const PauseAudio());
        await Future.delayed(const Duration(milliseconds: 60));
        expect(bloc.state, isA<AudioPaused>());

        final localFile = File(
          '${Directory.systemTemp.path}/tabattal_pause_001.mp3',
        );
        localFile.writeAsBytesSync([1, 2, 3]);
        addTearDown(() {
          if (localFile.existsSync()) localFile.deleteSync();
        });
        mockDownload.mockLocalSurah = localFile.path;

        bloc.add(
          const SurahDownloadedEvent(
            surahNumber: 1,
            category: 'مرتل',
            reciterKey: 'محمد صديق المنشاوي',
          ),
        );
        await Future.delayed(const Duration(milliseconds: 120));

        expect(bloc.state, isA<AudioPaused>());
      },
    );

    test('HTTP audio source disables constantBitrateSeekingAlwaysEnabled so VBR seek headers are respected', () async {
      bloc.add(const PlayVerse('', 1001));
      await Future.delayed(const Duration(milliseconds: 100));

      final rawMsg = mockPlatform.player.lastLoadRequest?.audioSourceMessage;
      final msg = rawMsg is ConcatenatingAudioSourceMessage
          ? rawMsg.children.first as ProgressiveAudioSourceMessage
          : rawMsg as ProgressiveAudioSourceMessage;
      expect(
        msg.options?.androidExtractorOptions?.constantBitrateSeekingEnabled,
        isTrue,
      );
      expect(
        msg
            .options
            ?.androidExtractorOptions
            ?.constantBitrateSeekingAlwaysEnabled,
        isFalse,
      );
    });

    test('Continuous repeat (-1) does not set LoopMode.one when timed reciter is active', () async {
      bloc.add(const ChangeRepeatCount(-1));
      bloc.add(const PlayVerse('', 1001));
      await Future.delayed(const Duration(milliseconds: 100));

      expect(mockPlatform.player.lastLoopMode, LoopModeMessage.off);
    });

    test('StopAudio clears sleepTimerEndTime cleanly', () async {
      bloc.add(const SetSleepTimer(Duration(minutes: 5)));
      await Future.delayed(const Duration(milliseconds: 50));
      expect(bloc.sleepTimerEndTime, isNotNull);

      bloc.add(const StopAudio());
      await Future.delayed(const Duration(milliseconds: 50));
      expect(bloc.sleepTimerEndTime, isNull);
    });

    test('StopAudio calls stopQuietly once and does not trigger an infinite stop loop', () async {
      bloc.add(const PlayVerse('', 1001));
      await Future.delayed(const Duration(milliseconds: 100));
      expect(bloc.state, isA<AudioPlaying>());

      bloc.add(const StopAudio());
      await Future.delayed(const Duration(milliseconds: 120));

      expect(bloc.state, isA<AudioIdle>());
      expect(mockHandler.stopCalls, 0);
      expect(mockHandler.stopQuietlyCalls, 1);
    });

    test('Error during playback emits AudioError and is not clobbered back to AudioIdle by stopQuietly', () async {
      mockTiming.returnNull = true;
      final emitted = <AudioState>[];
      final sub = bloc.stream.listen(emitted.add);
      addTearDown(sub.cancel);

      bloc.add(const PlayVerse('', 1001));
      await Future.delayed(const Duration(milliseconds: 120));

      expect(bloc.state, isA<AudioError>());
      expect(mockHandler.stopCalls, 0);
      expect(emitted.whereType<AudioIdle>(), isEmpty);
    });
  });
}
