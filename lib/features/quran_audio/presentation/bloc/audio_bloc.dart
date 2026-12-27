import 'dart:async';
import 'dart:io';

import 'package:audio_service/audio_service.dart';
import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:just_audio/just_audio.dart';
import 'package:path_provider/path_provider.dart';

import '../../../../core/constants/quran_metadata.dart';
import '../../../../core/constants/reciter_catalog.dart';
import '../../../../core/network/audio_download_manager.dart';
import '../../../../core/services/audio_preferences_service.dart';
import '../../../../core/services/quran_audio_handler.dart';
import '../../../../core/utils/arabic_text_utils.dart';
import '../../../../core/utils/reciter_localization.dart';
import '../../../../core/utils/verse_ref.dart';
import '../../data/models/surah_timing_model.dart';
import '../../data/services/surah_audio_timing_service.dart';
import '../../domain/entities/ayah_repeat_range.dart';
import 'audio_event.dart';
import 'audio_state.dart';

/// Unified 120 FPS Single-Track Continuous Surah Audio Engine.
///
/// Instead of stitching discrete per-ayah files together via fragile multi-file
/// concatenation or crash-prone player ping-pong handoffs on Windows, this engine
/// plays the continuous Surah audio stream with sub-millisecond timestamp seeking
/// and O(log N) binary search active verse synchronization.
class AudioBloc extends Bloc<AudioEvent, AudioState> {
  static final RegExp _explicitMissingOrFormatErrorRegex = RegExp(
    r'(response code:\s*(403|404|410)|status code[^\d]*(403|404|410)|http error (403|404|410)|\((403|404|410)\)|unrecognizedinputformatexception)',
  );

  final QuranAudioHandler _audioHandler;
  final AudioPlayer _audioPlayer;
  final AudioDownloadManager _downloadManager;
  final AudioPreferencesService _prefs;
  final SurahAudioTimingService _timingService;

  SurahTimings? _currentSurahTimings;
  int? _currentPlayingSurah;
  int? _currentPlayingAyah;
  int _playedCount = 0;
  AyahRepeatRange? _repeatRange;
  int _rangePerAyahRepeatCount = 0;
  int _rangePlayedCycles = 0;
  final ValueNotifier<AyahRepeatRangeProgress?> _repeatRangeProgressNotifier =
      ValueNotifier<AyahRepeatRangeProgress?>(null);
  int _playlistGeneration = 0;
  int _activePlaylistGeneration = 0;
  bool _isPlayingOnce = false;
  bool _isSeekingRepeat = false;
  bool _isRepeatSeekPending = false;
  int? _repeatingAyah;

  void _setRepeatRangeState(AyahRepeatRange? range, {int playedCycles = 0}) {
    _repeatRange = range;
    _rangePlayedCycles = playedCycles;
    _repeatRangeProgressNotifier.value = range == null
        ? null
        : AyahRepeatRangeProgress(range: range, currentCycle: playedCycles + 1);
  }

  void _clearRepeatRange() {
    _rangePerAyahRepeatCount = 0;
    _setRepeatRangeState(null);
  }

  void _clearRepeatSeekGuard() {
    _isSeekingRepeat = false;
    _isRepeatSeekPending = false;
    _repeatingAyah = null;
  }

  /// just_audio echoes the requested seek position as a local playback event
  /// the moment seek() is called — before the native pipeline has landed.
  /// Unlocking on that echo would release the guard while the seek is still in
  /// flight and let a late landing event flip the verse back. Block unlocks
  /// until at least this much time has passed since the seek was issued.
  static const Duration _seekEchoHold = Duration(milliseconds: 500);
  DateTime _seekIssuedAt = DateTime.fromMillisecondsSinceEpoch(0);

  /// Media pipelines (notably Windows/Media Foundation) may land a seek on the
  /// audio frame immediately before the requested timestamp. When a verse
  /// starts exactly where the previous verse ends, that landing maps to the
  /// previous verse, resets the repeat counter and can trigger a bogus repeat.
  /// A 50ms offset (the silence between verses, inaudible) keeps the landing
  /// inside the target verse.
  static const Duration _seekSafetyOffset = Duration(milliseconds: 50);

  Duration _safeSeekTarget(VerseTimestamp verse) =>
      verse.ayah > 1 ? verse.start + _seekSafetyOffset : verse.start;

  bool _isSingleVersePlayback = false;
  String? _currentAudioPath;

  late String _currentCategory;
  late String _currentReciter;
  late int _currentRepeatCount;
  late bool _playOnce;

  StreamSubscription? _playerStateSubscription;
  StreamSubscription? _playbackEventSubscription;
  StreamSubscription? _errorStreamSubscription;
  StreamSubscription? _positionSubscription;
  StreamSubscription? _actionSubscription;
  Timer? _sleepTimer;
  DateTime? _sleepTimerEndTime;
  final StreamController<DateTime?> _sleepTimerEndController =
      StreamController<DateTime?>.broadcast();
  int? _loadingSurah;

  static Uri? _cachedArtUri;

  String get currentReciter => _currentReciter;
  String get currentCategory => _currentCategory;
  int get currentRepeatCount => _currentRepeatCount;
  bool get playOnce => _playOnce;
  AyahRepeatRange? get activeRepeatRange => _repeatRange;
  int get rangePerAyahRepeatCount => _rangePerAyahRepeatCount;
  ValueListenable<AyahRepeatRangeProgress?> get repeatRangeProgressListenable =>
      _repeatRangeProgressNotifier;
  int? get currentPlayingSurah => _currentPlayingSurah;
  int? get activeOrLoadingSurah => _currentPlayingSurah ?? _loadingSurah;
  int? get currentPlayingAyah => _currentPlayingAyah;
  DateTime? get sleepTimerEndTime => _sleepTimerEndTime;
  Stream<DateTime?> get sleepTimerEndTimeStream =>
      _sleepTimerEndController.stream;
  bool get hasActiveVerseTimings =>
      _currentSurahTimings != null &&
      _currentSurahTimings!.verseTimings.isNotEmpty;

  AudioBloc(
    this._audioHandler,
    this._downloadManager,
    this._prefs, {
    SurahAudioTimingService? timingService,
  }) : _audioPlayer = _audioHandler.player,
       _timingService = timingService ?? SurahAudioTimingService(),
       super(AudioIdle()) {
    _currentCategory = _prefs.category;
    _currentReciter = _prefs.reciter;
    _currentRepeatCount = _prefs.repeatCount;
    _playOnce = _prefs.playOnce;

    on<PlayVerse>(_onPlayVerse, transformer: restartable());
    on<PlayPlaylist>(_onPlayPlaylist, transformer: restartable());
    on<PauseAudio>(_onPauseAudio);
    on<ResumeAudio>(_onResumeAudio);
    on<StopAudio>(_onStopAudio);
    on<NextAyah>(_onNextAyah);
    on<PreviousAyah>(_onPreviousAyah);
    on<NextSurah>(_onNextSurah);
    on<PreviousSurah>(_onPreviousSurah);
    on<AudioStateChanged>(_onStateChanged);
    on<ChangeReciter>(_onChangeReciter);
    on<ChangeRepeatCount>(_onChangeRepeatCount);
    on<ChangePlayOnce>(_onChangePlayOnce);
    on<SetAyahRepeatRange>(_onSetAyahRepeatRange);
    on<ClearAyahRepeatRange>(_onClearAyahRepeatRange);
    on<SetSleepTimer>(_onSetSleepTimer);
    on<CancelSleepTimer>(_onCancelSleepTimer);
    on<AudioErrorEvent>((event, emit) => emit(AudioError(event.message)));
    on<AudioPlatformError>(_onPlatformError);
    on<SurahDeletedEvent>(_onSurahDeleted);
    on<SurahDownloadedEvent>(_onSurahDownloaded);

    _initStreams();
  }

  void _initStreams() {
    _actionSubscription = _audioHandler.actions.listen((action) {
      switch (action) {
        case QuranAudioAction.nextAyah:
          add(const NextAyah());
          break;
        case QuranAudioAction.prevAyah:
          add(const PreviousAyah());
          break;
        case QuranAudioAction.nextSurah:
          add(const NextSurah());
          break;
        case QuranAudioAction.prevSurah:
          add(const PreviousSurah());
          break;
        case QuranAudioAction.stop:
          add(const StopAudio());
          break;
        case QuranAudioAction.timer:
          // The notification's timer control acts as a cancel toggle
          // (plan T-011) — previously this branch was an empty no-op.
          add(const CancelSleepTimer());
          break;
      }
    });

    _bindPlayerStreams();
  }

  void _triggerRangeEnd(
    SurahTimings timings,
    AyahRepeatRange range, {
    bool resumeAfterSeek = false,
  }) {
    final bool hasMoreCycles =
        range.isInfinite || (_rangePlayedCycles + 1 < range.repeatCount);
    if (!hasMoreCycles) {
      add(const StopAudio());
      return;
    }

    final nextPlayed = _rangePlayedCycles + 1;
    _setRepeatRangeState(range, playedCycles: nextPlayed);
    final startVerse =
        timings.getVerse(range.startAyah) ?? timings.verseTimings.first;
    _currentPlayingAyah = startVerse.ayah;
    _playedCount = 0;
    _isSeekingRepeat = true;
    _isRepeatSeekPending = true;
    _seekIssuedAt = DateTime.now();
    _repeatingAyah = startVerse.ayah;
    add(
      AudioStateChanged(
        currentVerseId: startVerse.verseId,
        isPlaying: resumeAfterSeek || _audioPlayer.playing,
      ),
    );
    unawaited(_updateMediaItem(VerseRef(startVerse.surah, startVerse.ayah)));
    _audioPlayer.seek(_safeSeekTarget(startVerse)).whenComplete(() {
      if (resumeAfterSeek) {
        unawaited(_audioPlayer.play());
      }
      Future.delayed(const Duration(milliseconds: 600), () {
        if (_isSeekingRepeat && _repeatingAyah == startVerse.ayah) {
          _clearRepeatSeekGuard();
        }
      });
    });
  }

  void _bindPlayerStreams() {
    _playerStateSubscription?.cancel();
    _playbackEventSubscription?.cancel();
    _errorStreamSubscription?.cancel();
    _positionSubscription?.cancel();

    // 1. Position Stream: Real-time verse tracking and repeat loop management
    _positionSubscription = _audioPlayer.positionStream.listen((pos) {
      if (_activePlaylistGeneration == 0) return;
      if (_currentSurahTimings != null &&
          _currentSurahTimings!.verseTimings.isNotEmpty) {
        final timings = _currentSurahTimings!;
        final verse = timings.findVerseAt(pos);
        if (verse == null) return;

        final activeRange =
            _repeatRange != null &&
                _currentPlayingSurah == _repeatRange!.surahNumber
            ? _repeatRange
            : null;

        // Active verse transition: notify UI for instant highlight and update media metadata
        if (_currentPlayingAyah != verse.ayah) {
          // Guard: While actively seeking to repeat the current verse, ignore transient
          // positions (e.g. overshooting past end before seek lands, or stale platform broadcasts).
          if (_isSeekingRepeat &&
              _repeatingAyah != null &&
              _repeatingAyah == _currentPlayingAyah) {
            return;
          }
          // Overshoot guard for Ayah Range Repeat: if a coarse position tick
          // jumped past activeRange.endAyah before the 120ms boundary fired,
          // handle range completion/loop right here without leaking into endAyah+1.
          if (activeRange != null &&
              verse.ayah > activeRange.endAyah &&
              !_isSeekingRepeat) {
            if (_rangePerAyahRepeatCount > 1 &&
                _playedCount + 1 < _rangePerAyahRepeatCount) {
              final endVerse = timings.getVerse(activeRange.endAyah);
              if (endVerse != null) {
                _isSeekingRepeat = true;
                _isRepeatSeekPending = true;
                _seekIssuedAt = DateTime.now();
                _repeatingAyah = endVerse.ayah;
                _playedCount++;
                _audioPlayer.seek(_safeSeekTarget(endVerse)).whenComplete(() {
                  Future.delayed(const Duration(milliseconds: 600), () {
                    if (_isSeekingRepeat && _repeatingAyah == endVerse.ayah) {
                      _clearRepeatSeekGuard();
                    }
                  });
                });
                return;
              }
            }
            _triggerRangeEnd(timings, activeRange);
            return;
          }
          _currentPlayingAyah = verse.ayah;
          _playedCount = 0;
          add(
            AudioStateChanged(
              currentVerseId: verse.verseId,
              isPlaying: _audioPlayer.playing,
            ),
          );
          unawaited(_updateMediaItem(VerseRef(verse.surah, verse.ayah)));
        }

        // If we were seeking for repeat, once pos arrives back inside the repeating verse, clear the lock.
        // The echo hold prevents just_audio's local seek-position echo from
        // releasing the lock while the native pipeline is still landing.
        if (_isSeekingRepeat &&
            _repeatingAyah != null &&
            verse.ayah == _repeatingAyah) {
          final offsetFromStart = (pos - verse.start).inMilliseconds;
          final holdElapsed = DateTime.now().difference(_seekIssuedAt);
          if (offsetFromStart >= -50 &&
              offsetFromStart < (verse.duration.inMilliseconds ~/ 2) + 500 &&
              holdElapsed >= _seekEchoHold) {
            _clearRepeatSeekGuard();
          }
        }

        // Repeat count & Play Once management at verse boundary
        final msRemaining = (verse.end - pos).inMilliseconds;
        if (msRemaining <= 120 && msRemaining >= -250 && !_isSeekingRepeat) {
          if (activeRange != null) {
            if (_rangePerAyahRepeatCount > 1 &&
                _playedCount + 1 < _rangePerAyahRepeatCount) {
              _isSeekingRepeat = true;
              _isRepeatSeekPending = true;
              _seekIssuedAt = DateTime.now();
              _repeatingAyah = verse.ayah;
              _playedCount++;
              _audioPlayer.seek(_safeSeekTarget(verse)).whenComplete(() {
                Future.delayed(const Duration(milliseconds: 600), () {
                  if (_isSeekingRepeat && _repeatingAyah == verse.ayah) {
                    _clearRepeatSeekGuard();
                  }
                });
              });
            } else if (verse.ayah >= activeRange.endAyah) {
              _triggerRangeEnd(timings, activeRange);
            }
          } else if (_currentRepeatCount == -1) {
            _isSeekingRepeat = true;
            _isRepeatSeekPending = true;
            _seekIssuedAt = DateTime.now();
            _repeatingAyah = verse.ayah;
            _audioPlayer.seek(_safeSeekTarget(verse)).whenComplete(() {
              Future.delayed(const Duration(milliseconds: 600), () {
                if (_isSeekingRepeat && _repeatingAyah == verse.ayah) {
                  _clearRepeatSeekGuard();
                }
              });
            });
          } else if (_currentRepeatCount > 1) {
            if (_playedCount + 1 < _currentRepeatCount) {
              _isSeekingRepeat = true;
              _isRepeatSeekPending = true;
              _seekIssuedAt = DateTime.now();
              _repeatingAyah = verse.ayah;
              _playedCount++;
              _audioPlayer.seek(_safeSeekTarget(verse)).whenComplete(() {
                Future.delayed(const Duration(milliseconds: 600), () {
                  if (_isSeekingRepeat && _repeatingAyah == verse.ayah) {
                    _clearRepeatSeekGuard();
                  }
                });
              });
            } else if (_isPlayingOnce) {
              add(const StopAudio());
            }
          } else if (_isPlayingOnce) {
            add(const StopAudio());
          }
        }
      }
    }, onError: (_) {});

    // 2. Player State Stream: Handles completion and transport play/pause updates
    _playerStateSubscription = _audioPlayer.playerStateStream.listen((state) {
      if (_activePlaylistGeneration == 0) return;
      if (state.processingState == ProcessingState.completed) {
        final activeRange =
            _repeatRange != null &&
                _currentPlayingSurah == _repeatRange!.surahNumber
            ? _repeatRange
            : null;

        if (activeRange != null) {
          if (_isRepeatSeekPending &&
              _currentSurahTimings != null &&
              _currentSurahTimings!.verseTimings.isNotEmpty &&
              (_repeatingAyah == activeRange.startAyah ||
                  _repeatingAyah == activeRange.endAyah)) {
            unawaited(_audioPlayer.play());
            return;
          }

          if (_isSingleVersePlayback) {
            if (_rangePerAyahRepeatCount > 1 &&
                _playedCount + 1 < _rangePerAyahRepeatCount) {
              _playedCount++;
              _audioPlayer.seek(Duration.zero).then((_) {
                _audioPlayer.play();
              });
              return;
            }
            final currentAyah = _currentPlayingAyah ?? activeRange.startAyah;
            if (currentAyah < activeRange.endAyah) {
              add(
                PlayVerse(
                  '',
                  VerseRef(activeRange.surahNumber, currentAyah + 1).verseId,
                ),
              );
            } else if (activeRange.isInfinite ||
                _rangePlayedCycles + 1 < activeRange.repeatCount) {
              _setRepeatRangeState(
                activeRange,
                playedCycles: _rangePlayedCycles + 1,
              );
              add(
                PlayVerse(
                  '',
                  VerseRef(
                    activeRange.surahNumber,
                    activeRange.startAyah,
                  ).verseId,
                ),
              );
            } else {
              add(const StopAudio());
            }
            return;
          }

          if (_currentSurahTimings != null &&
              _currentSurahTimings!.verseTimings.isNotEmpty) {
            final timings = _currentSurahTimings!;
            final lastVerse = timings.verseTimings.last;
            if (_rangePerAyahRepeatCount > 1 &&
                _playedCount + 1 < _rangePerAyahRepeatCount) {
              _playedCount++;
              _currentPlayingAyah = lastVerse.ayah;
              _isSeekingRepeat = true;
              _isRepeatSeekPending = true;
              _seekIssuedAt = DateTime.now();
              _repeatingAyah = lastVerse.ayah;
              _audioPlayer.seek(_safeSeekTarget(lastVerse)).then((_) {
                _audioPlayer.play();
              });
              Future.delayed(const Duration(milliseconds: 600), () {
                if (_isSeekingRepeat && _repeatingAyah == lastVerse.ayah) {
                  _clearRepeatSeekGuard();
                }
              });
              return;
            }
            _triggerRangeEnd(timings, activeRange, resumeAfterSeek: true);
            return;
          }
          add(const StopAudio());
          return;
        }

        if (_isPlayingOnce) {
          add(const StopAudio());
          return;
        }

        if (_isRepeatSeekPending &&
            _currentSurahTimings != null &&
            _currentSurahTimings!.verseTimings.isNotEmpty &&
            _repeatingAyah == _currentSurahTimings!.verseTimings.last.ayah) {
          // A repeat seek for the final ayah was already issued by positionStream
          // right before EOF; ensure playback resumes once the seek lands without
          // double-counting _playedCount or skipping to the next surah.
          unawaited(_audioPlayer.play());
          return;
        }

        if (_currentRepeatCount == -1) {
          if (_currentSurahTimings != null &&
              _currentSurahTimings!.verseTimings.isNotEmpty) {
            final lastVerse = _currentSurahTimings!.verseTimings.last;
            _currentPlayingAyah = lastVerse.ayah;
            _playedCount = 0;
            _isSeekingRepeat = true;
            _isRepeatSeekPending = true;
            _seekIssuedAt = DateTime.now();
            _repeatingAyah = lastVerse.ayah;
            _audioPlayer.seek(_safeSeekTarget(lastVerse)).then((_) {
              _audioPlayer.play();
            });
            Future.delayed(const Duration(milliseconds: 600), () {
              if (_isSeekingRepeat && _repeatingAyah == lastVerse.ayah) {
                _clearRepeatSeekGuard();
              }
            });
          } else {
            _audioPlayer.seek(Duration.zero).then((_) {
              _audioPlayer.play();
            });
          }
          return;
        }

        if (_isSingleVersePlayback) {
          if (_currentRepeatCount > 1 &&
              _playedCount + 1 < _currentRepeatCount) {
            _playedCount++;
            _audioPlayer.seek(Duration.zero).then((_) {
              _audioPlayer.play();
            });
            return;
          }
          if (_currentPlayingSurah != null && _currentPlayingAyah != null) {
            final surahLength = QuranMetadata.surahLengthOf(
              _currentPlayingSurah!,
            );
            if (_currentPlayingAyah! < surahLength) {
              add(
                PlayVerse(
                  '',
                  VerseRef(
                    _currentPlayingSurah!,
                    _currentPlayingAyah! + 1,
                  ).verseId,
                ),
              );
            } else if (_currentPlayingSurah! < 114) {
              add(
                PlayVerse('', VerseRef(_currentPlayingSurah! + 1, 1).verseId),
              );
            } else {
              add(const StopAudio());
            }
          }
          return;
        }

        if (_currentRepeatCount > 1 &&
            _playedCount + 1 < _currentRepeatCount &&
            _currentSurahTimings != null &&
            _currentSurahTimings!.verseTimings.isNotEmpty) {
          final lastVerse = _currentSurahTimings!.verseTimings.last;
          _playedCount++;
          _currentPlayingAyah = lastVerse.ayah;
          _isSeekingRepeat = true;
          _isRepeatSeekPending = true;
          _seekIssuedAt = DateTime.now();
          _repeatingAyah = lastVerse.ayah;
          _audioPlayer.seek(_safeSeekTarget(lastVerse)).then((_) {
            _audioPlayer.play();
          });
          Future.delayed(const Duration(milliseconds: 600), () {
            if (_isSeekingRepeat && _repeatingAyah == lastVerse.ayah) {
              _clearRepeatSeekGuard();
            }
          });
          return;
        }

        if (_currentPlayingSurah != null && _currentPlayingSurah! < 114) {
          final nextSurah = _currentPlayingSurah! + 1;
          add(PlayVerse('', VerseRef(nextSurah, 1).verseId));
        } else {
          add(const StopAudio());
        }
      } else {
        add(AudioStateChanged(isPlaying: state.playing));
      }
    }, onError: (_) {});

    // 3. Playback event stream error handling
    _playbackEventSubscription = _audioPlayer.playbackEventStream.listen(
      null,
      onError: (Object e, StackTrace stackTrace) async {
        final errStr = e.toString().toLowerCase();
        final isMissingFile =
            errStr.contains('filenotfound') ||
            errStr.contains('enoent') ||
            errStr.contains('no such file');
        if (isMissingFile && _currentPlayingSurah != null) {
          final s = _currentPlayingSurah!;
          final a = _currentPlayingAyah ?? 1;
          _currentAudioPath = null;
          add(PlayVerse('', VerseRef(s, a).verseId));
          return;
        }

        _playlistGeneration++;
        _activePlaylistGeneration = 0;
        _currentSurahTimings = null;
        _currentPlayingSurah = null;
        _loadingSurah = null;
        _currentPlayingAyah = null;
        _currentAudioPath = null;
        _playedCount = 0;
        _clearRepeatRange();
        _clearRepeatSeekGuard();
        _isSingleVersePlayback = false;

        try {
          await _audioPlayer.stop();
          await _audioHandler.stopQuietly();
        } catch (_) {}

        if (_isNetworkError(e)) {
          add(const AudioErrorEvent("audioErrorNoInternet"));
        } else if (e is PlayerException) {
          add(const AudioErrorEvent("audioErrorFileNotFound"));
        } else {
          add(const AudioErrorEvent("audioErrorPlayback"));
        }
      },
    );

    // 4. Native platform error stream (just_audio async errors)
    _errorStreamSubscription = _audioPlayer.errorStream.listen((e) {
      add(AudioPlatformError(e));
    }, onError: (_) {});
  }

  Future<void> _onPlayVerse(PlayVerse event, Emitter<AudioState> emit) async {
    final verse = VerseRef.fromId(event.verseId);
    final int myGen = ++_playlistGeneration;
    _isPlayingOnce = _playOnce;

    // If the user explicitly starts playing a verse outside the active repeat
    // range (or in another surah), clear range mode automatically so they are
    // never unexpectedly trapped inside an old loop.
    if (_repeatRange != null &&
        !_repeatRange!.contains(verse.surah, verse.ayah)) {
      _clearRepeatRange();
    }

    // Case 1: Same surah already active — sub-millisecond instant seek
    if (_currentPlayingSurah == verse.surah && _activePlaylistGeneration > 0) {
      final bool isLocalFileGone =
          !kIsWeb &&
          _currentAudioPath != null &&
          !_currentAudioPath!.startsWith('http') &&
          !File(_currentAudioPath!).existsSync();

      if (!isLocalFileGone) {
        try {
          if (_currentSurahTimings != null &&
              _currentSurahTimings!.verseTimings.isNotEmpty) {
            final targetVerse =
                _currentSurahTimings!.getVerse(verse.ayah) ??
                _currentSurahTimings!.verseTimings.first;
            _currentPlayingAyah = targetVerse.ayah;
            _playedCount = 0;
            _isSeekingRepeat = true;
            _seekIssuedAt = DateTime.now();
            _repeatingAyah = targetVerse.ayah;

            await _audioPlayer.seek(_safeSeekTarget(targetVerse));
            Future.delayed(const Duration(milliseconds: 600), () {
              if (_isSeekingRepeat && _repeatingAyah == targetVerse.ayah) {
                _clearRepeatSeekGuard();
              }
            });
          } else {
            _currentPlayingAyah = verse.ayah;
            _playedCount = 0;
          }

          if (!_audioPlayer.playing) {
            unawaited(_audioPlayer.play());
          }
          final effectiveAyah = _currentPlayingAyah ?? verse.ayah;
          final effectiveVerseRef = VerseRef(verse.surah, effectiveAyah);
          emit(
            AudioPlaying(
              effectiveVerseRef.verseId,
              isTimingUnavailable: !hasActiveVerseTimings,
            ),
          );
          unawaited(_updateMediaItem(effectiveVerseRef));
          return;
        } catch (_) {
          // File might have been deleted mid-playback or seek failed; fall through to Case 2 reload!
        }
      }
    }

    // Case 2: New Surah or fresh playback (Full Surah Stream or Offline Files)
    _activePlaylistGeneration = 0;
    _currentSurahTimings = null;
    _currentPlayingSurah = null;
    _loadingSurah = verse.surah;
    _currentPlayingAyah = null;
    _currentAudioPath = null;
    _playedCount = 0;
    emit(AudioLoading());

    try {
      final reciterPath = AudioDownloadManager.getReciterPath(
        _currentCategory,
        _currentReciter,
      );

      // 1. Check for local full surah audio file on disk first
      String? localPath = await _downloadManager.getLocalSurahPath(
        _currentCategory,
        _currentReciter,
        verse.surah,
      );

      // 2. Attempt to load surah timings (from memory cache, local SharedPreferences, or remote API)
      SurahTimings? timings;
      try {
        timings = await _timingService.getSurahTimings(
          reciterPath: reciterPath,
          surahNumber: verse.surah,
        );
      } catch (_) {
        timings = null;
      }

      if (_playlistGeneration != myGen) return;

      // 3. Fast Streaming Cache: For short surahs (e.g. Surah 1, 90-114), pre-cache into local file
      // to eliminate ExoPlayer EOF timeline discontinuity and AudioTrack restart stutter.
      if ((localPath == null || localPath.isEmpty) &&
          timings != null &&
          timings.audioUrl.isNotEmpty) {
        final cachedStreamingPath = await _downloadManager
            .getOrPrecacheStreamingSurah(
              category: _currentCategory,
              reciterKey: _currentReciter,
              surahNumber: verse.surah,
              remoteUrl: timings.audioUrl,
            );
        if (cachedStreamingPath != null && cachedStreamingPath.isNotEmpty) {
          localPath = cachedStreamingPath;
        }
      }

      if (_playlistGeneration != myGen) return;

      // 4. Fallback to local individual ayah file if neither full surah nor remote stream is available
      String? localVersePath;
      if ((localPath == null || localPath.isEmpty) &&
          (timings == null || timings.audioUrl.isEmpty)) {
        localVersePath = await _downloadManager.getLocalVersePath(
          _currentCategory,
          _currentReciter,
          verse.verseId,
        );
      }

      if (_playlistGeneration != myGen) return;

      // 5. If no local file on disk and no remote stream available, report no internet
      if ((localPath == null || localPath.isEmpty) &&
          (timings == null || timings.audioUrl.isEmpty) &&
          (localVersePath == null || localVersePath.isEmpty)) {
        _loadingSurah = null;
        emit(const AudioError("audioErrorNoInternet"));
        return;
      }

      final Duration initialPosition;
      final int targetAyah;
      final String audioPath;
      final bool isStartOfSurah;

      final bool isTimingUnavailable =
          timings == null || timings.verseTimings.isEmpty;

      if (localPath != null && localPath.isNotEmpty) {
        audioPath = localPath;
        _isSingleVersePlayback = false;
        if (!isTimingUnavailable) {
          final targetVerse =
              timings.getVerse(verse.ayah) ?? timings.verseTimings.first;
          initialPosition = _safeSeekTarget(targetVerse);
          targetAyah = targetVerse.ayah;
          isStartOfSurah =
              targetAyah == 1 || targetVerse == timings.verseTimings.first;
        } else {
          initialPosition = Duration.zero;
          targetAyah = 1;
          isStartOfSurah = true;
          timings ??= SurahTimings(
            surah: verse.surah,
            audioUrl: localPath,
            verseTimings: const [],
          );
        }
      } else if (timings != null && timings.audioUrl.isNotEmpty) {
        audioPath = timings.audioUrl;
        _isSingleVersePlayback = false;
        if (!isTimingUnavailable) {
          final targetVerse =
              timings.getVerse(verse.ayah) ?? timings.verseTimings.first;
          initialPosition = _safeSeekTarget(targetVerse);
          targetAyah = targetVerse.ayah;
          isStartOfSurah =
              targetAyah == 1 || targetVerse == timings.verseTimings.first;
        } else {
          initialPosition = Duration.zero;
          targetAyah = 1;
          isStartOfSurah = true;
        }
      } else {
        audioPath = localVersePath!;
        _isSingleVersePlayback = true;
        initialPosition = Duration.zero;
        targetAyah = verse.ayah;
        isStartOfSurah = true;
        timings = SurahTimings(
          surah: verse.surah,
          audioUrl: localVersePath,
          verseTimings: const [],
        );
      }

      final AudioSource source = _createAudioSource(audioPath);

      // CRITICAL: When playing from the beginning of the surah or offset is 0,
      // never pass an explicit initialPosition (Duration.zero).
      // Passing non-null Duration.zero causes ExoPlayer (Android), AVPlayer (iOS),
      // and WinRT MediaPlayer (Windows) to schedule an explicit seek-to-0 operation.
      // On remote HTTP audio streams, this seek flushes the decoded audio pipeline
      // after ~300ms has already played, causing the reciter to speak two letters,
      // cut out, and repeat from the beginning.
      final Duration? effectiveInitialPosition =
          (!isStartOfSurah && initialPosition > Duration.zero)
          ? initialPosition
          : null;

      // HARDENED DEFENSE: Stop previous playback before binding a new audio source.
      // Calling pause() instead of stop() leaves WinRT MediaPlayer / IMFMediaSource
      // pipeline active on Windows, causing access violation (0xC0000005) in Windows.Media.dll
      // when setAudioSource abruptly replaces the active media source.
      try {
        await _audioPlayer.stop();
      } catch (_) {}

      await _audioPlayer.setAudioSource(
        source,
        initialPosition: effectiveInitialPosition,
      );
      if (_playlistGeneration != myGen) return;

      if (isTimingUnavailable) {
        _clearRepeatRange();
      }

      if (_repeatRange == null &&
          _currentRepeatCount == -1 &&
          isTimingUnavailable) {
        await _audioPlayer.setLoopMode(LoopMode.one);
      } else {
        await _audioPlayer.setLoopMode(LoopMode.off);
      }

      _currentSurahTimings = timings;
      _currentPlayingSurah = verse.surah;
      _loadingSurah = null;
      _currentPlayingAyah = targetAyah;
      _currentAudioPath = audioPath;
      _playedCount = 0;
      _isSeekingRepeat = true;
      _seekIssuedAt = DateTime.now();
      _repeatingAyah = targetAyah;
      _activePlaylistGeneration = myGen;

      emit(
        AudioPlaying(
          VerseRef(verse.surah, targetAyah).verseId,
          isTimingUnavailable: isTimingUnavailable,
        ),
      );
      unawaited(_updateMediaItem(VerseRef(verse.surah, targetAyah)));
      unawaited(_audioPlayer.play());
      Future.delayed(const Duration(milliseconds: 600), () {
        if (_activePlaylistGeneration == myGen &&
            _isSeekingRepeat &&
            _repeatingAyah == targetAyah) {
          _clearRepeatSeekGuard();
        }
      });
    } on PlayerException catch (e) {
      if (_playlistGeneration != myGen) return;
      _loadingSurah = null;
      final defaultKey = _isNetworkError(e)
          ? "audioErrorNoInternet"
          : "audioErrorFileNotFound";
      await _handleAudioError(e, emit, defaultErrorKey: defaultKey);
    } on PlayerInterruptedException catch (_) {
      if (_playlistGeneration == myGen) {
        _loadingSurah = null;
      }
      // Handled cleanly when a newer request interrupts
    } catch (e) {
      if (_playlistGeneration != myGen) return;
      _loadingSurah = null;
      final defaultKey = _isNetworkError(e)
          ? "audioErrorNoInternet"
          : "audioErrorPlayback";
      await _handleAudioError(e, emit, defaultErrorKey: defaultKey);
    }
  }

  Future<void> _onPlayPlaylist(
    PlayPlaylist event,
    Emitter<AudioState> emit,
  ) async {
    if (event.verseIds.isEmpty) return;
    final startVerseId =
        event.verseIds[event.startIndex.clamp(0, event.verseIds.length - 1)];
    add(PlayVerse('', startVerseId));
  }

  Future<void> _onPauseAudio(PauseAudio event, Emitter<AudioState> emit) async {
    await _audioPlayer.pause();
    if (_currentPlayingSurah != null && _currentPlayingAyah != null) {
      emit(
        AudioPaused(
          VerseRef(_currentPlayingSurah!, _currentPlayingAyah!).verseId,
        ),
      );
    } else {
      emit(AudioIdle());
    }
  }

  Future<void> _onResumeAudio(
    ResumeAudio event,
    Emitter<AudioState> emit,
  ) async {
    _audioPlayer.play();
    if (_currentPlayingSurah != null && _currentPlayingAyah != null) {
      emit(
        AudioPlaying(
          VerseRef(_currentPlayingSurah!, _currentPlayingAyah!).verseId,
          isTimingUnavailable: !hasActiveVerseTimings,
        ),
      );
    }
  }

  Future<void> _onStopAudio(StopAudio event, Emitter<AudioState> emit) async {
    _playlistGeneration++;
    _activePlaylistGeneration = 0;
    _currentSurahTimings = null;
    _currentPlayingSurah = null;
    _loadingSurah = null;
    _currentPlayingAyah = null;
    _currentAudioPath = null;
    _playedCount = 0;
    _clearRepeatRange();
    _clearRepeatSeekGuard();
    _isSingleVersePlayback = false;
    _sleepTimer?.cancel();
    _sleepTimer = null;
    _setSleepTimerEndTime(null);
    try {
      await _audioPlayer.stop();
    } catch (_) {}
    await _audioHandler.stopQuietly();
    emit(AudioIdle());
  }

  Future<void> _onNextAyah(NextAyah event, Emitter<AudioState> emit) async {
    if (_currentPlayingSurah == null || _currentPlayingAyah == null) return;
    final surahLength = QuranMetadata.surahLengthOf(_currentPlayingSurah!);

    if (_currentSurahTimings != null &&
        _currentSurahTimings!.verseTimings.isNotEmpty) {
      final activeRange =
          _repeatRange != null &&
              _currentPlayingSurah == _repeatRange!.surahNumber
          ? _repeatRange
          : null;
      final int? nextAyah = activeRange != null
          ? (_currentPlayingAyah! < activeRange.endAyah
                ? _currentPlayingAyah! + 1
                : activeRange.startAyah)
          : (_currentPlayingAyah! < surahLength
                ? _currentPlayingAyah! + 1
                : null);

      if (nextAyah != null) {
        final nextVerse = _currentSurahTimings!.getVerse(nextAyah);
        if (nextVerse != null) {
          _currentPlayingAyah = nextAyah;
          _playedCount = 0;
          _isSeekingRepeat = true;
          _seekIssuedAt = DateTime.now();
          _repeatingAyah = nextAyah;
          emit(
            AudioPlaying(
              nextVerse.verseId,
              isTimingUnavailable: !hasActiveVerseTimings,
            ),
          );
          unawaited(
            _updateMediaItem(VerseRef(_currentPlayingSurah!, nextAyah)),
          );
          try {
            await _audioPlayer.seek(_safeSeekTarget(nextVerse));
            if (!_audioPlayer.playing) unawaited(_audioPlayer.play());
            Future.delayed(const Duration(milliseconds: 600), () {
              if (_isSeekingRepeat && _repeatingAyah == nextAyah) {
                _clearRepeatSeekGuard();
              }
            });
            return;
          } catch (_) {
            _clearRepeatSeekGuard();
            add(PlayVerse('', nextVerse.verseId));
            return;
          }
        }
      }
    } else {
      // Direct full surah stream without verse timestamps: forward 15 seconds
      final currentPos = _audioPlayer.position;
      final dur = _audioPlayer.duration ?? Duration.zero;
      final newPos = currentPos + const Duration(seconds: 15);
      if (newPos < dur) {
        try {
          await _audioPlayer.seek(newPos);
          return;
        } catch (_) {
          add(
            PlayVerse(
              '',
              VerseRef(_currentPlayingSurah!, _currentPlayingAyah ?? 1).verseId,
            ),
          );
          return;
        }
      }
    }

    if (_currentPlayingSurah! < 114) {
      add(PlayVerse('', VerseRef(_currentPlayingSurah! + 1, 1).verseId));
    }
  }

  Future<void> _onPreviousAyah(
    PreviousAyah event,
    Emitter<AudioState> emit,
  ) async {
    if (_currentPlayingSurah == null || _currentPlayingAyah == null) return;

    if (_currentSurahTimings != null &&
        _currentSurahTimings!.verseTimings.isNotEmpty) {
      final activeRange =
          _repeatRange != null &&
              _currentPlayingSurah == _repeatRange!.surahNumber
          ? _repeatRange
          : null;
      if (activeRange != null) {
        final targetAyah = _currentPlayingAyah! > activeRange.startAyah
            ? _currentPlayingAyah! - 1
            : activeRange.startAyah;
        final targetVerse = _currentSurahTimings!.getVerse(targetAyah);
        if (targetVerse != null) {
          _currentPlayingAyah = targetAyah;
          _playedCount = 0;
          _isSeekingRepeat = true;
          _seekIssuedAt = DateTime.now();
          _repeatingAyah = targetAyah;
          emit(
            AudioPlaying(
              targetVerse.verseId,
              isTimingUnavailable: !hasActiveVerseTimings,
            ),
          );
          unawaited(
            _updateMediaItem(VerseRef(_currentPlayingSurah!, targetAyah)),
          );
          try {
            await _audioPlayer.seek(_safeSeekTarget(targetVerse));
            if (!_audioPlayer.playing) unawaited(_audioPlayer.play());
            Future.delayed(const Duration(milliseconds: 600), () {
              if (_isSeekingRepeat && _repeatingAyah == targetAyah) {
                _clearRepeatSeekGuard();
              }
            });
            return;
          } catch (_) {
            _clearRepeatSeekGuard();
            add(PlayVerse('', targetVerse.verseId));
            return;
          }
        }
      }
      if (_currentPlayingAyah! > 1) {
        final prevAyah = _currentPlayingAyah! - 1;
        final prevVerse = _currentSurahTimings!.getVerse(prevAyah);
        if (prevVerse != null) {
          _currentPlayingAyah = prevAyah;
          _playedCount = 0;
          _isSeekingRepeat = true;
          _seekIssuedAt = DateTime.now();
          _repeatingAyah = prevAyah;
          emit(
            AudioPlaying(
              prevVerse.verseId,
              isTimingUnavailable: !hasActiveVerseTimings,
            ),
          );
          unawaited(
            _updateMediaItem(VerseRef(_currentPlayingSurah!, prevAyah)),
          );
          try {
            await _audioPlayer.seek(_safeSeekTarget(prevVerse));
            if (!_audioPlayer.playing) unawaited(_audioPlayer.play());
            Future.delayed(const Duration(milliseconds: 600), () {
              if (_isSeekingRepeat && _repeatingAyah == prevAyah) {
                _clearRepeatSeekGuard();
              }
            });
            return;
          } catch (_) {
            _clearRepeatSeekGuard();
            add(PlayVerse('', prevVerse.verseId));
            return;
          }
        }
      } else {
        // At first ayah of the surah: jump to previous surah if already near
        // the start of ayah 1, otherwise rewind to the start of ayah 1.
        final firstVerse = _currentSurahTimings!.getVerse(1);
        final nearStartOfFirstVerse =
            firstVerse == null ||
            (_audioPlayer.position - firstVerse.start).inSeconds <= 5;
        if (!nearStartOfFirstVerse || _currentPlayingSurah! == 1) {
          if (firstVerse != null) {
            _playedCount = 0;
            _isSeekingRepeat = true;
            _seekIssuedAt = DateTime.now();
            _repeatingAyah = 1;
            emit(
              AudioPlaying(
                firstVerse.verseId,
                isTimingUnavailable: !hasActiveVerseTimings,
              ),
            );
            try {
              await _audioPlayer.seek(_safeSeekTarget(firstVerse));
              if (!_audioPlayer.playing) unawaited(_audioPlayer.play());
              Future.delayed(const Duration(milliseconds: 600), () {
                if (_isSeekingRepeat && _repeatingAyah == 1) {
                  _clearRepeatSeekGuard();
                }
              });
              return;
            } catch (_) {
              _clearRepeatSeekGuard();
              add(PlayVerse('', firstVerse.verseId));
              return;
            }
          }
        }
      }
    } else {
      // Direct full surah stream without verse timestamps:
      final pos = _audioPlayer.position;
      if (pos.inSeconds > 5 || _currentPlayingSurah! == 1) {
        try {
          await _audioPlayer.seek(Duration.zero);
          return;
        } catch (_) {
          add(
            PlayVerse(
              '',
              VerseRef(_currentPlayingSurah!, _currentPlayingAyah ?? 1).verseId,
            ),
          );
          return;
        }
      }
      // If within first 5 seconds, fall through to previous surah below
    }

    if (_currentPlayingSurah! > 1) {
      final prevSurah = _currentPlayingSurah! - 1;
      final prevSurahLength = QuranMetadata.surahLengthOf(prevSurah);
      add(PlayVerse('', VerseRef(prevSurah, prevSurahLength).verseId));
    }
  }

  Future<void> _onNextSurah(NextSurah event, Emitter<AudioState> emit) async {
    final s = _currentPlayingSurah ?? _loadingSurah ?? 1;
    if (s < 114) {
      add(PlayVerse('', VerseRef(s + 1, 1).verseId));
    }
  }

  Future<void> _onPreviousSurah(
    PreviousSurah event,
    Emitter<AudioState> emit,
  ) async {
    final s = _currentPlayingSurah ?? _loadingSurah ?? 1;
    if (s > 1) {
      add(PlayVerse('', VerseRef(s - 1, 1).verseId));
    }
  }

  void _onStateChanged(AudioStateChanged event, Emitter<AudioState> emit) {
    if ((state is AudioLoading || _activePlaylistGeneration == 0) &&
        event.currentVerseId == null) {
      return;
    }

    final verseId =
        event.currentVerseId ??
        (_currentPlayingSurah != null && _currentPlayingAyah != null
            ? VerseRef(_currentPlayingSurah!, _currentPlayingAyah!).verseId
            : null);

    if (verseId == null) {
      if (_activePlaylistGeneration == 0) {
        emit(AudioIdle());
      }
      return;
    }

    if (event.isPlaying) {
      emit(AudioPlaying(verseId, isTimingUnavailable: !hasActiveVerseTimings));
    } else {
      if (_audioPlayer.processingState == ProcessingState.completed) {
        _activePlaylistGeneration = 0;
        _currentPlayingSurah = null;
        _currentPlayingAyah = null;
        _currentAudioPath = null;
        _currentSurahTimings = null;
        _clearRepeatRange();
        emit(AudioIdle());
      } else {
        emit(AudioPaused(verseId));
      }
    }
  }

  void _onChangeReciter(ChangeReciter event, Emitter<AudioState> emit) {
    final hasChanged =
        _currentCategory != event.categoryName ||
        _currentReciter != event.reciterName;
    _currentCategory = event.categoryName;
    _currentReciter = event.reciterName;
    _prefs.saveCategory(event.categoryName);
    _prefs.saveReciter(event.reciterName);

    if (hasChanged) {
      final prevSurah = _currentPlayingSurah ?? _loadingSurah;
      final prevAyah = _currentPlayingAyah ?? 1;
      final wasLoading = state is AudioLoading;
      _playlistGeneration++;
      _currentSurahTimings = null;
      _currentPlayingSurah = null;
      _loadingSurah = null;
      _currentPlayingAyah = null;
      _playedCount = 0;
      _clearRepeatSeekGuard();
      _activePlaylistGeneration = 0;

      if (event.restartPlayback &&
          (state is AudioPlaying || state is AudioPaused || wasLoading)) {
        if (prevSurah != null) {
          final targetVerseId = VerseRef(prevSurah, prevAyah).verseId;
          add(PlayVerse('', targetVerseId));
        } else if (wasLoading) {
          emit(AudioIdle());
        }
      } else if (wasLoading) {
        emit(AudioIdle());
      }
    }
  }

  Future<void> _onChangeRepeatCount(
    ChangeRepeatCount event,
    Emitter<AudioState> emit,
  ) async {
    _currentRepeatCount = event.repeatCount;
    await _prefs.saveRepeatCount(event.repeatCount);
    if (_repeatRange == null &&
        _currentRepeatCount == -1 &&
        (_currentSurahTimings == null ||
            _currentSurahTimings!.verseTimings.isEmpty)) {
      await _audioPlayer.setLoopMode(LoopMode.one);
    } else {
      await _audioPlayer.setLoopMode(LoopMode.off);
    }
    if (_currentPlayingSurah != null && _currentPlayingAyah != null) {
      final verseId = VerseRef(
        _currentPlayingSurah!,
        _currentPlayingAyah!,
      ).verseId;
      if (state is AudioPlaying) {
        emit(
          AudioPlaying(verseId, isTimingUnavailable: !hasActiveVerseTimings),
        );
      }
      if (state is AudioPaused) emit(AudioPaused(verseId));
    }
  }

  void _onChangePlayOnce(ChangePlayOnce event, Emitter<AudioState> emit) {
    _playOnce = event.playOnce;
    _isPlayingOnce = event.playOnce;
    _prefs.savePlayOnce(event.playOnce);
  }

  Future<void> _onSetAyahRepeatRange(
    SetAyahRepeatRange event,
    Emitter<AudioState> emit,
  ) async {
    final normalized = event.range.normalized();
    final safePerAyah = event.perAyahRepeatCount == -1
        ? 0
        : (event.perAyahRepeatCount < 0 ? 0 : event.perAyahRepeatCount);
    _rangePerAyahRepeatCount = safePerAyah;
    _setRepeatRangeState(normalized, playedCycles: 0);
    await _audioPlayer.setLoopMode(LoopMode.off);

    if (event.startPlayback) {
      add(
        PlayVerse(
          '',
          VerseRef(normalized.surahNumber, normalized.startAyah).verseId,
        ),
      );
    } else if (_currentPlayingSurah != null &&
        _currentPlayingAyah != null &&
        !normalized.contains(_currentPlayingSurah!, _currentPlayingAyah!)) {
      add(
        PlayVerse(
          '',
          VerseRef(normalized.surahNumber, normalized.startAyah).verseId,
        ),
      );
    }
  }

  Future<void> _onClearAyahRepeatRange(
    ClearAyahRepeatRange event,
    Emitter<AudioState> emit,
  ) async {
    _clearRepeatRange();
    if (_currentRepeatCount == -1 && !hasActiveVerseTimings) {
      await _audioPlayer.setLoopMode(LoopMode.one);
    }
  }

  void _setSleepTimerEndTime(DateTime? value) {
    _sleepTimerEndTime = value;
    if (!_sleepTimerEndController.isClosed) {
      _sleepTimerEndController.add(value);
    }
  }

  void _onSetSleepTimer(SetSleepTimer event, Emitter<AudioState> emit) {
    _sleepTimer?.cancel();
    _setSleepTimerEndTime(DateTime.now().add(event.duration));
    _sleepTimer = Timer(event.duration, () {
      _setSleepTimerEndTime(null);
      add(const StopAudio());
    });
  }

  void _onCancelSleepTimer(CancelSleepTimer event, Emitter<AudioState> emit) {
    _sleepTimer?.cancel();
    _sleepTimer = null;
    _setSleepTimerEndTime(null);
  }

  Future<void> _onPlatformError(
    AudioPlatformError event,
    Emitter<AudioState> emit,
  ) async {
    if (_playlistGeneration != _activePlaylistGeneration) return;
    if (state is! AudioPlaying && state is! AudioLoading) return;
    final e = event.error;
    final errStr = e.toString().toLowerCase();
    final isMissingFile =
        errStr.contains('filenotfound') ||
        errStr.contains('enoent') ||
        errStr.contains('no such file');
    if (isMissingFile && _currentPlayingSurah != null) {
      final s = _currentPlayingSurah!;
      final a = _currentPlayingAyah ?? 1;
      _currentAudioPath = null;
      add(PlayVerse('', VerseRef(s, a).verseId));
      return;
    }
    if (_isNetworkError(e)) {
      await _handleAudioError(e, emit, defaultErrorKey: "audioErrorNoInternet");
    } else {
      await _handleAudioError(
        e,
        emit,
        defaultErrorKey: "audioErrorFileNotFound",
      );
    }
  }

  Future<void> _updateMediaItem(VerseRef verse) async {
    final langCode = _prefs.appLocale;
    final isAr = langCode == 'ar';
    final isId = langCode == 'id';
    final reciterPath = AudioDownloadManager.getReciterPath(
      _currentCategory,
      _currentReciter,
    );
    final isUntimed =
        !hasActiveVerseTimings ||
        ReciterCatalog.globallyUntimedReciterPaths.contains(reciterPath) ||
        !ReciterCatalog.hasTimingForSurah(reciterPath, verse.surah);

    final surahName = isAr
        ? QuranMetadata.getSurahNameWithTashkeel(verse.surah)
        : QuranMetadata.getSurahNameForLocale(langCode, verse.surah);
    final ayahLabel = isId ? 'Ayat' : 'Ayah';

    final String title = isAr
        ? (isUntimed
              ? surahName
              : '$surahName • آية ${verse.ayah.toArabicDigits}')
        : (isUntimed
              ? 'Surah $surahName'
              : 'Surah $surahName • $ayahLabel ${verse.ayah}');

    try {
      final artUri = await _getArtUri();

      await _audioHandler.updateItem(
        MediaItem(
          id: verse.verseId.toString(),
          title: title,
          artist: ReciterLocalization.localizeForLocale(
            langCode,
            _currentReciter,
          ),
          duration:
              _audioPlayer.duration ??
              _currentSurahTimings?.verseTimings.lastOrNull?.end,
          artUri: artUri,
        ),
      );
    } catch (_) {}
  }

  Future<Uri> _getArtUri() async {
    if (_cachedArtUri != null) return _cachedArtUri!;
    if (kIsWeb) {
      _cachedArtUri = Uri.base.resolve('icons/Icon-512.png');
      return _cachedArtUri!;
    }
    try {
      final dir = await getTemporaryDirectory();
      // Guard: Never write to the workspace root or current directory in tests/CLI
      if (dir.path == '.' || dir.path.isEmpty) {
        _cachedArtUri = Uri.parse('asset:///assets/images/app_icon.png');
        return _cachedArtUri!;
      }
      final file = File('${dir.path}/app_icon.png');
      if (!await file.exists()) {
        final byteData = await rootBundle.load('assets/images/app_icon.png');
        await file.writeAsBytes(
          byteData.buffer.asUint8List(
            byteData.offsetInBytes,
            byteData.lengthInBytes,
          ),
          flush: true,
        );
      }
      _cachedArtUri = Uri.file(file.path);
    } catch (_) {
      _cachedArtUri = Uri.parse('asset:///assets/images/app_icon.png');
    }
    return _cachedArtUri!;
  }

  bool _isNetworkError(Object error) {
    if (error is SocketException ||
        error is TimeoutException ||
        error is HttpException) {
      return true;
    }
    if (error is PlayerException &&
        const {403, 404, 410}.contains(error.code)) {
      final msgLower = (error.message ?? '').toLowerCase();
      if (!msgLower.contains('socketexception') &&
          !msgLower.contains('failed host lookup') &&
          !msgLower.contains('unknownhostexception')) {
        return false;
      }
    }
    if (error is DioException) {
      final statusCode = error.response?.statusCode;
      if (statusCode != null && statusCode >= 400 && statusCode < 500) {
        return false;
      }
      if (error.type == DioExceptionType.connectionTimeout ||
          error.type == DioExceptionType.sendTimeout ||
          error.type == DioExceptionType.receiveTimeout ||
          error.type == DioExceptionType.connectionError) {
        return true;
      }
    }
    final errStr = error.toString().toLowerCase();
    // Distinguish server-side 4xx missing files / invalid formats from client connectivity loss
    // BEFORE checking generic transport keywords like 'httpdatasource' or 'source error'.
    final isExplicitMissingOrFormatError = _explicitMissingOrFormatErrorRegex
        .hasMatch(errStr);
    if (isExplicitMissingOrFormatError &&
        !errStr.contains('socketexception') &&
        !errStr.contains('failed host lookup')) {
      return false;
    }
    return errStr.contains('socketexception') ||
        errStr.contains('failed host lookup') ||
        errStr.contains('no internet') ||
        errStr.contains('connection refused') ||
        errStr.contains('connection closed') ||
        errStr.contains('clientexception') ||
        errStr.contains('network') ||
        errStr.contains('offline') ||
        errStr.contains('connection timed out') ||
        errStr.contains('software caused connection abort') ||
        errStr.contains('unknownhostexception') ||
        errStr.contains('httpdatasource') ||
        errStr.contains('unable to connect') ||
        errStr.contains('unresolvedaddress') ||
        errStr.contains('ioexception') ||
        errStr.contains('source error') ||
        errStr.contains('behindlivewindowexception') ||
        errStr.contains('handshake') ||
        errStr.contains('unreachable') ||
        (errStr.contains('response code:') && !errStr.contains('404')) ||
        errStr.contains('failed to connect');
  }

  Future<void> _handleAudioError(
    Object error,
    Emitter<AudioState> emit, {
    String defaultErrorKey = "audioErrorPlayback",
  }) async {
    final VerseRef? stoppedVerse =
        _currentPlayingSurah != null && _currentPlayingAyah != null
        ? VerseRef(_currentPlayingSurah!, _currentPlayingAyah!)
        : null;

    final errStr = error.toString().toLowerCase();
    final isMissingFile =
        errStr.contains('filenotfound') ||
        errStr.contains('enoent') ||
        errStr.contains('no such file');
    if (isMissingFile && stoppedVerse != null) {
      _currentAudioPath = null;
      add(PlayVerse('', stoppedVerse.verseId));
      return;
    }

    final reciterPath = AudioDownloadManager.getReciterPath(
      _currentCategory,
      _currentReciter,
    );
    final isUntimed =
        !hasActiveVerseTimings ||
        ReciterCatalog.globallyUntimedReciterPaths.contains(reciterPath) ||
        (stoppedVerse != null &&
            !ReciterCatalog.hasTimingForSurah(reciterPath, stoppedVerse.surah));

    _playlistGeneration++;
    _activePlaylistGeneration = 0;
    _currentSurahTimings = null;
    _currentPlayingSurah = null;
    _loadingSurah = null;
    _currentPlayingAyah = null;
    _currentAudioPath = null;
    _playedCount = 0;
    _clearRepeatSeekGuard();

    final isNetwork = _isNetworkError(error);

    if (isNetwork && stoppedVerse != null && stoppedVerse.ayah > 0) {
      try {
        final langCode = _prefs.appLocale;
        final isAr = langCode == 'ar';
        final isId = langCode == 'id';
        final surahName = isAr
            ? QuranMetadata.getSurahNameWithTashkeel(stoppedVerse.surah)
            : QuranMetadata.getSurahNameForLocale(langCode, stoppedVerse.surah);
        final ayahStr = isAr
            ? stoppedVerse.ayah.toArabicDigits
            : stoppedVerse.ayah.toString();
        final ayahLabel = isId ? 'Ayat' : 'Ayah';

        final title = isAr
            ? (isUntimed
                  ? '$surahName (توقفت)'
                  : '$surahName • آية $ayahStr (توقفت)')
            : (isId
                  ? (isUntimed
                        ? 'Surah $surahName (Terhenti)'
                        : 'Surah $surahName • $ayahLabel $ayahStr (Terhenti)')
                  : (isUntimed
                        ? 'Surah $surahName (Stopped)'
                        : 'Surah $surahName • $ayahLabel $ayahStr (Stopped)'));
        final subtitle = isAr
            ? (isUntimed
                  ? 'يلزم الإنترنت لتشغيل السور غير المحملة'
                  : 'يلزم الإنترنت لتشغيل الآيات غير المحملة')
            : (isId
                  ? (isUntimed
                        ? 'Memerlukan internet untuk memutar surah yang belum diunduh'
                        : 'Memerlukan internet untuk memutar ayat yang belum diunduh')
                  : (isUntimed
                        ? 'Internet required for non-downloaded surahs'
                        : 'Internet required for non-downloaded ayahs'));

        await _audioHandler.showStoppedNotification(
          title: title,
          subtitle: subtitle,
        );
      } catch (_) {
        try {
          await _audioPlayer.stop();
          await _audioHandler.stopQuietly();
        } catch (_) {}
      }
    } else {
      try {
        await _audioPlayer.stop();
        await _audioHandler.stopQuietly();
      } catch (_) {}
    }

    if (isNetwork) {
      emit(const AudioError("audioErrorNoInternet"));
    } else if (error is PlayerException) {
      emit(const AudioError("audioErrorFileNotFound"));
    } else {
      emit(AudioError(defaultErrorKey));
    }
  }

  Future<void> _onSurahDeleted(
    SurahDeletedEvent event,
    Emitter<AudioState> emit,
  ) async {
    if (_currentPlayingSurah == event.surahNumber &&
        _currentCategory == event.category &&
        _currentReciter == event.reciterKey) {
      if (_currentAudioPath != null && !_currentAudioPath!.startsWith('http')) {
        final myGen = _playlistGeneration;
        final currentPos = _audioPlayer.position;
        final isPlaying = _audioPlayer.playing;
        final targetAyah = _currentPlayingAyah ?? 1;

        final reciterPath = AudioDownloadManager.getReciterPath(
          _currentCategory,
          _currentReciter,
        );
        // Stop the local player BEFORE awaiting remote metadata so Windows
        // Media Foundation immediately releases the file lock on the .mp3
        // being deleted by the caller.
        try {
          await _audioPlayer.stop();
        } catch (_) {}
        if (_playlistGeneration != myGen) return;

        try {
          final timings = await _timingService.getSurahTimings(
            reciterPath: reciterPath,
            surahNumber: event.surahNumber,
          );
          if (_playlistGeneration != myGen) return;
          if (timings != null && timings.audioUrl.isNotEmpty) {
            final source = _createAudioSource(timings.audioUrl);
            final Duration? effectivePos = (currentPos > Duration.zero)
                ? currentPos
                : null;
            await _audioPlayer.setAudioSource(
              source,
              initialPosition: effectivePos,
            );
            if (_playlistGeneration != myGen) return;
            _currentSurahTimings = timings;
            _currentAudioPath = timings.audioUrl;
            if (isPlaying) {
              unawaited(_audioPlayer.play());
              emit(
                AudioPlaying(
                  VerseRef(event.surahNumber, targetAyah).verseId,
                  isTimingUnavailable: !hasActiveVerseTimings,
                ),
              );
            } else {
              emit(
                AudioPaused(VerseRef(event.surahNumber, targetAyah).verseId),
              );
            }
            return;
          }
        } catch (_) {}
        if (_playlistGeneration == myGen) {
          _currentSurahTimings = null;
          _currentAudioPath = null;
          _activePlaylistGeneration = 0;
          _currentPlayingSurah = null;
          _currentPlayingAyah = null;
          _playedCount = 0;
          _clearRepeatSeekGuard();
          try {
            await _audioHandler.stopQuietly();
          } catch (_) {}
          emit(const AudioError('audioErrorNoInternet'));
        }
      }
    }
  }

  Future<void> _onSurahDownloaded(
    SurahDownloadedEvent event,
    Emitter<AudioState> emit,
  ) async {
    if (_currentPlayingSurah == event.surahNumber &&
        _currentCategory == event.category &&
        _currentReciter == event.reciterKey) {
      if (_currentAudioPath == null ||
          _currentAudioPath!.startsWith('http') ||
          _currentAudioPath!.contains('streaming_cache')) {
        final myGen = _playlistGeneration;
        try {
          final localPath = await _downloadManager.getLocalSurahPath(
            event.category,
            event.reciterKey,
            event.surahNumber,
          );
          if (_playlistGeneration != myGen) return;
          if (localPath != null &&
              localPath.isNotEmpty &&
              localPath != _currentAudioPath) {
            final currentPos = _audioPlayer.position;
            final isPlaying = _audioPlayer.playing;
            final targetAyah = _currentPlayingAyah ?? 1;

            final source = _createAudioSource(localPath);
            final Duration? effectivePos = (currentPos > Duration.zero)
                ? currentPos
                : null;
            try {
              await _audioPlayer.stop();
            } catch (_) {}
            if (_playlistGeneration != myGen) return;
            await _audioPlayer.setAudioSource(
              source,
              initialPosition: effectivePos,
            );
            if (_playlistGeneration != myGen) return;
            _currentAudioPath = localPath;
            if (isPlaying) {
              unawaited(_audioPlayer.play());
              emit(
                AudioPlaying(
                  VerseRef(event.surahNumber, targetAyah).verseId,
                  isTimingUnavailable: !hasActiveVerseTimings,
                ),
              );
            } else {
              emit(
                AudioPaused(VerseRef(event.surahNumber, targetAyah).verseId),
              );
            }
          }
        } catch (_) {}
      }
    }
  }

  AudioSource _createAudioSource(String path) {
    if (path.isEmpty) {
      throw ArgumentError("Audio path cannot be empty");
    }
    if (path.startsWith('http://') || path.startsWith('https://')) {
      return ProgressiveAudioSource(
        Uri.parse(path),
        options: const ProgressiveAudioSourceOptions(
          androidExtractorOptions: AndroidExtractorOptions(
            constantBitrateSeekingEnabled: true,
            constantBitrateSeekingAlwaysEnabled: false,
          ),
        ),
      );
    } else {
      return AudioSource.file(path);
    }
  }

  @override
  Future<void> close() {
    _playerStateSubscription?.cancel();
    _playbackEventSubscription?.cancel();
    _errorStreamSubscription?.cancel();
    _positionSubscription?.cancel();
    _actionSubscription?.cancel();
    _sleepTimer?.cancel();
    _sleepTimerEndController.close();
    _repeatRangeProgressNotifier.dispose();
    _audioPlayer.dispose();
    return super.close();
  }
}
