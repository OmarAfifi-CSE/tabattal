import 'package:equatable/equatable.dart';
import 'package:just_audio/just_audio.dart' show PlayerException;

import '../../domain/entities/ayah_repeat_range.dart';

abstract class AudioEvent extends Equatable {
  const AudioEvent();

  @override
  List<Object> get props => [];
}

class PlayVerse extends AudioEvent {
  final String audioUrl;
  final int verseId; // Used for highlighting
  final bool skipBasmalah;

  const PlayVerse(this.audioUrl, this.verseId, {this.skipBasmalah = false});

  @override
  List<Object> get props => [audioUrl, verseId, skipBasmalah];
}

class PlayPlaylist extends AudioEvent {
  final List<String> audioUrls;
  final List<int> verseIds;
  final int startIndex;

  const PlayPlaylist({
    required this.audioUrls,
    required this.verseIds,
    this.startIndex = 0,
  });

  @override
  List<Object> get props => [audioUrls, verseIds, startIndex];
}

class PauseAudio extends AudioEvent {
  const PauseAudio();
}

class ResumeAudio extends AudioEvent {
  const ResumeAudio();
}

class StopAudio extends AudioEvent {
  const StopAudio();
}

// Internal event for state updates from player stream
class AudioStateChanged extends AudioEvent {
  final int? currentVerseId;
  final bool isPlaying;

  const AudioStateChanged({this.currentVerseId, required this.isPlaying});

  @override
  List<Object> get props => [currentVerseId ?? -1, isPlaying];
}

class AudioErrorEvent extends AudioEvent {
  final String message;

  const AudioErrorEvent(this.message);

  @override
  List<Object> get props => [message];
}

/// Async native playback failure surfaced via [AudioPlayer.errorStream].
/// Unlike method-call errors (thrown synchronously from load/play/seek and
/// handled with generation checks in _onPlayVerse), these arrive detached
/// from any request, so the handler must re-validate generation and state
/// before touching shared playback state.
class AudioPlatformError extends AudioEvent {
  final PlayerException error;

  const AudioPlatformError(this.error);

  @override
  List<Object> get props => [
    error.code,
    error.message ?? '',
    error.index ?? -1,
  ];
}

class ChangeReciter extends AudioEvent {
  final String categoryName;
  final String reciterName;
  final bool restartPlayback;

  const ChangeReciter(
    this.categoryName,
    this.reciterName, {
    this.restartPlayback = true,
  });

  @override
  List<Object> get props => [categoryName, reciterName, restartPlayback];
}

class ChangeRepeatCount extends AudioEvent {
  final int repeatCount;
  const ChangeRepeatCount(this.repeatCount);
  @override
  List<Object> get props => [repeatCount];
}

class ChangePlayOnce extends AudioEvent {
  final bool playOnce;
  const ChangePlayOnce(this.playOnce);
  @override
  List<Object> get props => [playOnce];
}

class SetAyahRepeatRange extends AudioEvent {
  final AyahRepeatRange range;

  /// Optional per-ayah repeat count inside this range (`0` = once, `2`, `3`, `5`).
  /// Kept isolated from the user's continuous-listening repeat preference.
  final int perAyahRepeatCount;

  /// When `true`, immediately starts (or seeks) playback at `range.startAyah`.
  final bool startPlayback;

  const SetAyahRepeatRange({
    required this.range,
    this.perAyahRepeatCount = 0,
    this.startPlayback = false,
  });

  @override
  List<Object> get props => [range, perAyahRepeatCount, startPlayback];
}

class ClearAyahRepeatRange extends AudioEvent {
  const ClearAyahRepeatRange();
}

class SetSleepTimer extends AudioEvent {
  final Duration duration;
  const SetSleepTimer(this.duration);
  @override
  List<Object> get props => [duration];
}

class CancelSleepTimer extends AudioEvent {
  const CancelSleepTimer();
  @override
  List<Object> get props => [];
}

class NextAyah extends AudioEvent {
  const NextAyah();
}

class PreviousAyah extends AudioEvent {
  const PreviousAyah();
}

class NextSurah extends AudioEvent {
  const NextSurah();
}

class PreviousSurah extends AudioEvent {
  const PreviousSurah();
}

class SurahDeletedEvent extends AudioEvent {
  final int surahNumber;
  final String category;
  final String reciterKey;

  const SurahDeletedEvent({
    required this.surahNumber,
    required this.category,
    required this.reciterKey,
  });

  @override
  List<Object> get props => [surahNumber, category, reciterKey];
}

class SurahDownloadedEvent extends AudioEvent {
  final int surahNumber;
  final String category;
  final String reciterKey;

  const SurahDownloadedEvent({
    required this.surahNumber,
    required this.category,
    required this.reciterKey,
  });

  @override
  List<Object> get props => [surahNumber, category, reciterKey];
}
