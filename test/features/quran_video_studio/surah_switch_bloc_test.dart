// ignore_for_file: depend_on_referenced_packages
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio_platform_interface/just_audio_platform_interface.dart';
import 'package:tabattal/core/constants/reciter_catalog.dart';
import 'package:tabattal/features/quran_reader/data/models/verse_model.dart';
import 'package:tabattal/features/quran_video_studio/domain/entities/video_enums.dart';
import 'package:tabattal/features/quran_video_studio/domain/entities/video_project_config.dart';
import 'package:tabattal/features/quran_video_studio/domain/repositories/i_video_studio_repository.dart';
import 'package:tabattal/features/quran_video_studio/presentation/bloc/video_studio_bloc.dart';
import 'package:tabattal/features/quran_video_studio/presentation/bloc/video_studio_event.dart';

class _SurahSwitchFakeRepository extends Fake
    implements IVideoStudioRepository {
  bool returnEmptyVerses = false;
  bool failAudioPrepare = false;
  Completer<void>? prepareGate;
  final List<({int surah, int start, int end, String reciterPath})>
  prepareCalls = [];

  @override
  Future<List<VerseModel>> loadVersesForSpan({
    required int surahNumber,
    required int startAyah,
    required int endAyah,
  }) async {
    if (returnEmptyVerses) return const [];
    return List.generate(
      endAyah - startAyah + 1,
      (i) => VerseModel(
        id: surahNumber * 1000 + startAyah + i,
        verseNumber: startAyah + i,
        verseKey: '$surahNumber:${startAyah + i}',
        textUthmani: 'verse $surahNumber:${startAyah + i}',
        juzNumber: 1,
        words: const [],
      ),
    );
  }

  @override
  Future<List<String>> prepareVerseAudioFiles({
    required String reciterPath,
    required int surahNumber,
    required int startAyah,
    required int endAyah,
    void Function(double)? onDownloadProgress,
  }) async {
    await prepareGate?.future;
    if (failAudioPrepare) {
      throw Exception('Simulated audio error');
    }
    prepareCalls.add((
      surah: surahNumber,
      start: startAyah,
      end: endAyah,
      reciterPath: reciterPath,
    ));
    return List.generate(
      endAyah - startAyah + 1,
      (i) => 'https://example.invalid/$surahNumber/${startAyah + i}.mp3',
    );
  }

  @override
  Future<List<Duration>> measureVerseDurations({
    required List<String> audioFilePaths,
    int? firstAyahNumber,
  }) async => List.filled(audioFilePaths.length, const Duration(seconds: 5));

  @override
  Future<String?> prepareMergedAudio({
    required List<String> audioFilePaths,
  }) async => null;

  @override
  void cancelAudioPreparation() {}
}

class _NoopJustAudioPlatform extends JustAudioPlatform {
  final _players = <_NoopAudioPlayer>[];

  @override
  Future<AudioPlayerPlatform> init(InitRequest request) async {
    final player = _NoopAudioPlayer(request.id);
    _players.add(player);
    return player;
  }

  @override
  Future<DisposePlayerResponse> disposePlayer(
    DisposePlayerRequest request,
  ) async {
    for (final p in _players) {
      if (p.id == request.id && !p.events.isClosed) {
        await p.events.close();
      }
    }
    return DisposePlayerResponse();
  }

  @override
  Future<DisposeAllPlayersResponse> disposeAllPlayers(
    DisposeAllPlayersRequest request,
  ) async {
    for (final p in _players) {
      if (!p.events.isClosed) {
        await p.events.close();
      }
    }
    return DisposeAllPlayersResponse();
  }
}

class _NoopAudioPlayer extends AudioPlayerPlatform {
  _NoopAudioPlayer(super.id);
  final events = StreamController<PlaybackEventMessage>.broadcast();

  @override
  Stream<PlaybackEventMessage> get playbackEventMessageStream => events.stream;

  @override
  Stream<PlayerDataMessage> get playerDataMessageStream => const Stream.empty();

  @override
  Future<LoadResponse> load(LoadRequest request) async {
    events.add(
      PlaybackEventMessage(
        processingState: ProcessingStateMessage.ready,
        updateTime: DateTime.now(),
        updatePosition: Duration.zero,
        bufferedPosition: const Duration(seconds: 5),
        duration: const Duration(seconds: 5),
        currentIndex: 0,
        icyMetadata: null,
        androidAudioSessionId: null,
      ),
    );
    return LoadResponse(duration: const Duration(seconds: 5));
  }

  @override
  Future<PlayResponse> play(PlayRequest request) async => PlayResponse();

  @override
  Future<PauseResponse> pause(PauseRequest request) async => PauseResponse();

  @override
  Future<SeekResponse> seek(SeekRequest request) async => SeekResponse();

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
  Future<SetAutomaticallyWaitsToMinimizeStallingResponse>
  setAutomaticallyWaitsToMinimizeStalling(
    SetAutomaticallyWaitsToMinimizeStallingRequest request,
  ) async => SetAutomaticallyWaitsToMinimizeStallingResponse();

  @override
  Future<SetCanUseNetworkResourcesForLiveStreamingWhilePausedResponse>
  setCanUseNetworkResourcesForLiveStreamingWhilePaused(
    SetCanUseNetworkResourcesForLiveStreamingWhilePausedRequest request,
  ) async => SetCanUseNetworkResourcesForLiveStreamingWhilePausedResponse();

  @override
  Future<SetPreferredPeakBitRateResponse> setPreferredPeakBitRate(
    SetPreferredPeakBitRateRequest request,
  ) async => SetPreferredPeakBitRateResponse();

  @override
  Future<SetAndroidAudioAttributesResponse> setAndroidAudioAttributes(
    SetAndroidAudioAttributesRequest request,
  ) async => SetAndroidAudioAttributesResponse();

  @override
  Future<DisposeResponse> dispose(DisposeRequest request) async =>
      DisposeResponse();
}

Future<void> _waitForAudioReady(VideoStudioBloc bloc) async {
  await Future<void>.delayed(const Duration(milliseconds: 30));
  if (!bloc.state.isPreparingAudio) return;
  await bloc.stream.firstWhere((s) => !s.isPreparingAudio);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _NoopJustAudioPlatform audioPlatform;

  setUp(() {
    audioPlatform = _NoopJustAudioPlatform();
    JustAudioPlatform.instance = audioPlatform;
  });

  group('VideoStudioBloc Surah switching', () {
    test('switches surahNumber, reloads verses & audio, and keeps new surah on range changes', () async {
      final repo = _SurahSwitchFakeRepository();
      final bloc = VideoStudioBloc(
        repository: repo,
        initialConfig: const VideoProjectConfig(
          surahNumber: 1,
          startAyah: 1,
          endAyah: 1,
          textDisplayMode: VideoTextDisplayMode.staticFull,
        ),
      );
      addTearDown(bloc.close);

      bloc.add(
        const VideoStudioInitRequested(
          surahNumber: 1,
          startAyah: 1,
          endAyah: 1,
          verses: [],
        ),
      );
      await _waitForAudioReady(bloc);
      expect(bloc.state.config.surahNumber, 1);
      expect(bloc.state.verses.first.verseKey, '1:1');

      // Switch to Surah 18 (Al-Kahf), Ayahs 1..3
      bloc.add(
        const VideoStudioVerseRangeChanged(
          surahNumber: 18,
          startAyah: 1,
          endAyah: 3,
        ),
      );
      await _waitForAudioReady(bloc);

      expect(bloc.state.errorMessage, isNull);
      expect(bloc.state.config.surahNumber, 18);
      expect(bloc.state.config.startAyah, 1);
      expect(bloc.state.config.endAyah, 3);
      expect(bloc.state.verses.map((v) => v.verseKey), [
        '18:1',
        '18:2',
        '18:3',
      ]);
      expect(bloc.state.loadedAudioKey, startsWith('18:1-3:'));

      // Follow-up range change without surahNumber stays on Surah 18
      bloc.add(const VideoStudioVerseRangeChanged(startAyah: 2, endAyah: 4));
      await _waitForAudioReady(bloc);

      expect(bloc.state.errorMessage, isNull);
      expect(bloc.state.config.surahNumber, 18);
      expect(bloc.state.loadedAudioKey, startsWith('18:2-4:'));
      expect(bloc.state.verses.map((v) => v.verseKey), [
        '18:2',
        '18:3',
        '18:4',
      ]);
    });

    test('clamps out-of-range ayahs when switching to a shorter surah (Al-Kawthar)', () async {
      final repo = _SurahSwitchFakeRepository();
      final bloc = VideoStudioBloc(
        repository: repo,
        initialConfig: const VideoProjectConfig(
          surahNumber: 2,
          startAyah: 1,
          endAyah: 10,
          textDisplayMode: VideoTextDisplayMode.staticFull,
        ),
      );
      addTearDown(bloc.close);

      // Surah 108 (Al-Kawthar) has only 3 ayahs
      bloc.add(
        const VideoStudioVerseRangeChanged(
          surahNumber: 108,
          startAyah: 10,
          endAyah: 20,
        ),
      );
      await _waitForAudioReady(bloc);

      expect(bloc.state.config.surahNumber, 108);
      expect(bloc.state.config.startAyah, 3);
      expect(bloc.state.config.endAyah, 3);
      expect(bloc.state.verses.single.verseKey, '108:3');
    });

    test('falls back to default reciter when switching to a surah unsupported by current reciter', () async {
      final repo = _SurahSwitchFakeRepository();
      final bloc = VideoStudioBloc(
        repository: repo,
        initialConfig: const VideoProjectConfig(
          surahNumber: 1,
          startAyah: 1,
          endAyah: 1,
          reciterName: 'نبيل الرفاعي',
          reciterCategory: 'مرتل',
          reciterPath: 'Nabil_Rifa3i_48kbps',
          textDisplayMode: VideoTextDisplayMode.staticFull,
        ),
      );
      addTearDown(bloc.close);

      // Nabil_Rifa3i_48kbps lacks timings for Surah 27 (An-Naml)
      bloc.add(
        const VideoStudioVerseRangeChanged(
          surahNumber: 27,
          startAyah: 1,
          endAyah: 1,
        ),
      );
      await _waitForAudioReady(bloc);

      expect(bloc.state.config.surahNumber, 27);
      expect(bloc.state.config.reciterPath, ReciterCatalog.defaultReciterPath);
      expect(bloc.state.config.reciterName, ReciterCatalog.defaultReciter);
      expect(bloc.state.config.reciterCategory, ReciterCatalog.defaultCategory);
      expect(
        repo.prepareCalls.last.reciterPath,
        ReciterCatalog.defaultReciterPath,
      );
    });

    test('clears stale verses when switching surah and repository returns empty list', () async {
      final repo = _SurahSwitchFakeRepository();
      final bloc = VideoStudioBloc(
        repository: repo,
        initialConfig: const VideoProjectConfig(
          surahNumber: 1,
          startAyah: 1,
          endAyah: 1,
          textDisplayMode: VideoTextDisplayMode.staticFull,
        ),
      );
      addTearDown(bloc.close);

      bloc.add(
        const VideoStudioInitRequested(
          surahNumber: 1,
          startAyah: 1,
          endAyah: 1,
          verses: [],
        ),
      );
      await _waitForAudioReady(bloc);
      expect(bloc.state.verses.single.verseKey, '1:1');

      repo.returnEmptyVerses = true;
      bloc.add(
        const VideoStudioVerseRangeChanged(
          surahNumber: 36,
          startAyah: 1,
          endAyah: 1,
        ),
      );
      await _waitForAudioReady(bloc);

      expect(bloc.state.config.surahNumber, 36);
      expect(bloc.state.verses, isEmpty);
    });

    test('clears stale error immediately on first Surah switch emit and cancels queued play intent', () async {
      final repo = _SurahSwitchFakeRepository()..failAudioPrepare = true;
      final bloc = VideoStudioBloc(
        repository: repo,
        initialConfig: const VideoProjectConfig(
          surahNumber: 1,
          startAyah: 1,
          endAyah: 1,
          textDisplayMode: VideoTextDisplayMode.staticFull,
        ),
      );
      addTearDown(bloc.close);

      bloc.add(
        const VideoStudioInitRequested(
          surahNumber: 1,
          startAyah: 1,
          endAyah: 1,
          verses: [],
        ),
      );
      await _waitForAudioReady(bloc);
      expect(bloc.state.errorMessage, isNotNull);

      final emittedErrorsDuringSwitch = <String?>[];
      final sub = bloc.stream.listen(
        (s) => emittedErrorsDuringSwitch.add(s.errorMessage),
      );
      addTearDown(sub.cancel);

      repo.failAudioPrepare = false;
      final gate = Completer<void>();
      repo.prepareGate = gate;

      bloc.add(
        const VideoStudioVerseRangeChanged(
          surahNumber: 18,
          startAyah: 1,
          endAyah: 1,
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 20));

      // Queue a play tap while Surah 18 is preparing, then switch to Surah 19
      bloc.add(const VideoStudioPlaybackToggled());
      await Future<void>.delayed(const Duration(milliseconds: 10));

      repo.prepareGate = null;
      gate.complete();

      bloc.add(
        const VideoStudioVerseRangeChanged(
          surahNumber: 19,
          startAyah: 1,
          endAyah: 1,
        ),
      );
      await _waitForAudioReady(bloc);

      expect(emittedErrorsDuringSwitch.every((e) => e == null), isTrue);
      expect(bloc.state.config.surahNumber, 19);
      expect(bloc.state.isPlaying, isFalse);
    });
  });
}
