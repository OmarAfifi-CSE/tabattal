import 'package:equatable/equatable.dart';

abstract class AudioState extends Equatable {
  const AudioState();

  /// Returns `true` when play/loading visual state changed between emissions.
  /// Prevents transport rows and play/pause buttons from rebuilding on every
  /// verse tick inside continuous `AudioPlaying`.
  static bool playbackStatusChanged(AudioState prev, AudioState curr) {
    return (prev is AudioPlaying) != (curr is AudioPlaying) ||
        (prev is AudioLoading) != (curr is AudioLoading);
  }

  /// Returns `true` when playback status or active surah changed between
  /// emissions, skipping verse-to-verse rebuilds within the same surah while
  /// always rebuilding on surah/reciter switches (`AudioLoading`/`AudioIdle`)
  /// and play/pause/error transitions.
  static bool playbackOrSurahChanged(AudioState prev, AudioState curr) {
    if (prev is AudioPlaying && curr is AudioPlaying) {
      return prev.currentVerseId ~/ 1000 != curr.currentVerseId ~/ 1000;
    }
    if (prev is AudioPaused && curr is AudioPaused) {
      return prev.currentVerseId ~/ 1000 != curr.currentVerseId ~/ 1000;
    }
    return prev != curr;
  }

  @override
  List<Object?> get props => [];
}

class AudioIdle extends AudioState {}

class AudioLoading extends AudioState {}

class AudioPlaying extends AudioState {
  final int currentVerseId;
  final bool isTimingUnavailable;

  const AudioPlaying(this.currentVerseId, {this.isTimingUnavailable = false});

  @override
  List<Object> get props => [currentVerseId, isTimingUnavailable];
}

class AudioPaused extends AudioState {
  final int currentVerseId;

  const AudioPaused(this.currentVerseId);

  @override
  List<Object> get props => [currentVerseId];
}

class AudioError extends AudioState {
  final String message;

  const AudioError(this.message);

  @override
  List<Object> get props => [message];
}
