// ignore_for_file: depend_on_referenced_packages
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_platform_interface/just_audio_platform_interface.dart';
import 'package:tabattal/core/services/quran_audio_handler.dart';

class _TestJustAudioPlatform extends JustAudioPlatform {
  late _TestAudioPlayerPlatform player;

  @override
  Future<AudioPlayerPlatform> init(InitRequest request) async {
    player = _TestAudioPlayerPlatform(request.id);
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

class _TestAudioPlayerPlatform extends AudioPlayerPlatform {
  _TestAudioPlayerPlatform(super.id);

  final _events = StreamController<PlaybackEventMessage>.broadcast();

  @override
  Stream<PlaybackEventMessage> get playbackEventMessageStream => _events.stream;

  void emitEvent({
    required DateTime updateTime,
    required Duration updatePosition,
    Duration bufferedPosition = const Duration(seconds: 60),
    Duration duration = const Duration(seconds: 60),
  }) {
    _events.add(
      PlaybackEventMessage(
        processingState: ProcessingStateMessage.ready,
        updateTime: updateTime,
        updatePosition: updatePosition,
        bufferedPosition: bufferedPosition,
        duration: duration,
        currentIndex: 0,
        icyMetadata: null,
        androidAudioSessionId: null,
      ),
    );
  }

  @override
  Future<LoadResponse> load(LoadRequest request) async {
    emitEvent(
      updateTime: DateTime.now(),
      updatePosition: request.initialPosition ?? Duration.zero,
    );
    return LoadResponse(duration: const Duration(seconds: 60));
  }

  @override
  Future<PlayResponse> play(PlayRequest request) async => PlayResponse();

  @override
  Future<PauseResponse> pause(PauseRequest request) async => PauseResponse();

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
  Future<DisposeResponse> dispose(DisposeRequest request) async {
    await _events.close();
    return DisposeResponse();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('QuranAudioHandler resets updateTime to DateTime.now() so extrapolated position is not double-counted by OS notifications', () async {
    final platform = _TestJustAudioPlatform();
    JustAudioPlatform.instance = platform;

    final handler = QuranAudioHandler();
    addTearDown(() async {
      await handler.dispose();
    });

    await handler.player.setAudioSource(
      AudioSource.uri(Uri.parse('https://example.com/003.mp3')),
    );
    unawaited(handler.play());
    await pumpEventQueue();

    // Simulate ExoPlayer bufferWatcher emitting a PlaybackEvent 25s into
    // playback where updatePosition & updateTime remained anchored at t0 = 25s ago.
    final pastAnchor = DateTime.now().subtract(const Duration(seconds: 25));
    platform.player.emitEvent(
      updateTime: pastAnchor,
      updatePosition: Duration.zero,
      duration: const Duration(seconds: 60),
    );
    await pumpEventQueue();

    final playbackState = handler.playbackState.value;

    // Position should be ~25s (halfway through 60s track), NEVER doubled to 50s+.
    expect(playbackState.updatePosition.inSeconds, inInclusiveRange(24, 28));
    // updateTime must reflect the clock at which updatePosition was computed (now),
    // never the stale 25s-old event.updateTime.
    final lagFromNow = DateTime.now().difference(playbackState.updateTime);
    expect(lagFromNow.inSeconds.abs(), lessThanOrEqualTo(2));
    expect(playbackState.position.inSeconds, inInclusiveRange(24, 28));

    // Verify speed != 1.0 still pairs _player.position with current updateTime
    await handler.setSpeed(1.5);
    platform.player.emitEvent(
      updateTime: DateTime.now().subtract(const Duration(seconds: 10)),
      updatePosition: const Duration(seconds: 10),
      duration: const Duration(seconds: 60),
    );
    await pumpEventQueue();
    final fastState = handler.playbackState.value;
    expect(fastState.speed, 1.5);
    expect(fastState.updatePosition.inSeconds, inInclusiveRange(24, 27));
    expect(
      DateTime.now().difference(fastState.updateTime).inSeconds.abs(),
      lessThanOrEqualTo(2),
    );
  });

  test('QuranAudioHandler.stop emits stop action while stopQuietly does not loop back to AudioBloc', () async {
    final platform = _TestJustAudioPlatform();
    JustAudioPlatform.instance = platform;

    final handler = QuranAudioHandler();
    addTearDown(() async {
      await handler.dispose();
    });

    final actions = <QuranAudioAction>[];
    final sub = handler.actions.listen(actions.add);
    addTearDown(sub.cancel);

    await handler.stopQuietly();
    await pumpEventQueue();
    expect(actions, isEmpty);

    await handler.stop();
    await pumpEventQueue();
    expect(actions, [QuranAudioAction.stop]);
  });
}
