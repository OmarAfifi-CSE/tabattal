import 'dart:math';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../../../quran_reader/data/models/verse_model.dart';
import '../../domain/entities/word_timing_segment.dart';

/// Provides millisecond-accurate word timing segments for Quran recitations.
/// Combines network fetching with offline memory caching and robust proportional fallback.
class WordTimingService {
  final Dio _dio;
  static final Map<String, Map<String, List<WordTimingSegment>>> _chapterCache =
      {};
  static final Map<String, List<WordTimingSegment>> _verseCache = {};

  WordTimingService({Dio? dio})
    : _dio =
          dio ??
          Dio(
            BaseOptions(
              connectTimeout: const Duration(seconds: 6),
              receiveTimeout: const Duration(seconds: 8),
              headers: {
                if (!kIsWeb) 'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36',
                'Accept': 'application/json',
              },
            ),
          );

  static final Map<String, Future<void>> _inFlightChapterRequests = {};

  /// Cache bounds (plan T-005): both caches are keyed by reciter, so
  /// entries from earlier reciters stay correct but would otherwise
  /// accumulate without limit across a long studio session. Bounded
  /// puts keep the most recent entries and evict the oldest.
  static const int _maxVerseCacheEntries = 60;
  static const int _maxChapterCacheEntries = 12;

  static void _putVerseCacheEntry(
    String key,
    List<WordTimingSegment> segments,
  ) {
    _verseCache.remove(key); // refresh recency order
    _verseCache[key] = segments;
    while (_verseCache.length > _maxVerseCacheEntries) {
      _verseCache.remove(_verseCache.keys.first);
    }
  }

  static void _putChapterCacheEntry(
    String key,
    Map<String, List<WordTimingSegment>> segments,
  ) {
    _chapterCache.remove(key); // refresh recency order
    _chapterCache[key] = segments;
    while (_chapterCache.length > _maxChapterCacheEntries) {
      _chapterCache.remove(_chapterCache.keys.first);
    }
  }

  /// Clears the in-memory timing caches
  static void clearCache() {
    _chapterCache.clear();
    _verseCache.clear();
    _inFlightChapterRequests.clear();
  }

  /// Clears only the chapter-level fetch cache — including negative results
  /// from failed/unusable downloads — so a new load genuinely re-attempts
  /// timing fetches (retry semantics), while keeping the verse-level positive
  /// cache (and test fixtures primed into it) intact.
  static void resetChapterFetches() {
    _chapterCache.clear();
    _inFlightChapterRequests.clear();
  }

  /// Populates the verse cache with pre-verified segments for testing or offline fixtures.
  @visibleForTesting
  static void primeVerseCacheForTesting(
    String reciterPath,
    String verseKey,
    List<WordTimingSegment> segments,
  ) {
    _verseCache['$reciterPath:$verseKey'] = segments;
  }

  /// Verified Quran.com API recitation IDs mapped directly to studio reciter paths
  static const Map<String, int> _verifiedReciterIdMap = {
    'Minshawy_Murattal_128kbps': 9,
    'Minshawy_Mujawwad_192kbps': 8,
    'Husary_128kbps': 6,
    'Husary_128kbps_Mujawwad': 12,
    'Abdul_Basit_Murattal_192kbps': 2,
    'Abdul_Basit_Mujawwad_128kbps': 1,
    'Abu_Bakr_Ash-Shaatree_128kbps': 4,
    'Saood_ash-Shuraym_128kbps': 10,
    'Yasser_Ad-Dussary_128kbps': 97,
    'Hani_Rifai_192kbps': 5,
  };

  /// Known Quran.com API recitation IDs mapped from reciter identifiers with verified word timings
  static int? getQuranDotComRecitationId(String reciterPath) {
    if (_verifiedReciterIdMap.containsKey(reciterPath)) {
      return _verifiedReciterIdMap[reciterPath];
    }
    final lower = reciterPath.toLowerCase();
    if (lower.contains('minshaw')) {
      return lower.contains('mujawwad') ? 8 : 9;
    }
    if (lower.contains('abdul_basit') || lower.contains('abdulbasit')) {
      return lower.contains('mujawwad') ? 1 : 2;
    }
    if (lower.contains('husar')) {
      if (lower.contains('mujawwad')) return 12;
      if (!lower.contains('muallim')) return 6;
    }
    if (lower.contains('shaatree') || lower.contains('shatri')) {
      return 4;
    }
    if (lower.contains('shuraym') || lower.contains('shuraim')) {
      return 10;
    }
    if (lower.contains('dussary') || lower.contains('dossari')) {
      return 97;
    }
    if (lower.contains('rifai') || lower.contains('rifa3i')) {
      return 5;
    }
    return null;
  }

  /// Retrieves verified, millisecond-accurate word timing segments for a verse and reciter.
  /// Strictly requires authentic timing from the recitation API; when verified data is
  /// unavailable (unknown reciter, network failure, or missing segments), throws an
  /// explicit exception so the user is informed without any fake or guessed timings.
  Future<List<WordTimingSegment>> getWordTimings({
    required int surahNumber,
    required VerseModel verse,
    required String reciterPath,
    required Duration totalAyahDuration,
  }) async {
    final verseKey = verse.verseKey;
    final directCacheKey = '$reciterPath:$verseKey';
    if (_verseCache.containsKey(directCacheKey) &&
        _verseCache[directCacheKey]!.isNotEmpty) {
      return _verseCache[directCacheKey]!;
    }

    final recitationId = getQuranDotComRecitationId(reciterPath);

    if (recitationId == null) {
      throw Exception(
        'لا تتوفر بيانات توقيت حقيقية لكلمات الآيات بصوت هذا القارئ على خادم التوقيت. يُرجى اختيار قارئ آخر تتوفر له توقيتات دقيقة.',
      );
    }

    final chapterKey = '$recitationId:$surahNumber';

    // Check if entire chapter is already cached or in-flight
    if (!_chapterCache.containsKey(chapterKey)) {
      if (_inFlightChapterRequests.containsKey(chapterKey)) {
        await _inFlightChapterRequests[chapterKey];
      } else {
        final completerFuture = () async {
          Map<String, List<WordTimingSegment>>? fetched;
          try {
            final url =
                'https://api.quran.com/api/v4/chapter_recitations/$recitationId/$surahNumber?segments=true';
            final response = await _dio.get(url);
            if (response.statusCode == 200 &&
                response.data is Map<String, dynamic>) {
              final audioFile =
                  response.data['audio_file'] as Map<String, dynamic>?;
              final timestamps = audioFile?['timestamps'] as List<dynamic>?;
              if (timestamps != null && timestamps.isNotEmpty) {
                final chapterMap = <String, List<WordTimingSegment>>{};
                for (final t in timestamps) {
                  final vMap = t as Map<String, dynamic>;
                  final vKey = vMap['verse_key'] as String? ?? '';
                  final rawSegments = vMap['segments'] as List<dynamic>?;
                  if (rawSegments != null && rawSegments.isNotEmpty) {
                    double? firstSegStart;
                    for (final s in rawSegments) {
                      if (s is List && s.length >= 3) {
                        firstSegStart = (s[1] as num).toDouble();
                        break;
                      }
                    }
                    final baseStart =
                        firstSegStart ??
                        (vMap['timestamp_from'] as num?)?.toDouble() ??
                        0.0;

                    final segments = <WordTimingSegment>[];
                    for (int i = 0; i < rawSegments.length; i++) {
                      if (rawSegments[i] is! List) continue;
                      final list = rawSegments[i] as List<dynamic>;
                      if (list.length < 3) continue;

                      final wordPos = (list[0] as num).toInt();
                      final double segStart = (list[1] as num).toDouble();
                      final double segEnd = (list[2] as num).toDouble();
                      final int rawStart = (segStart - baseStart).round();
                      final int rawEnd = (segEnd - baseStart).round();

                      segments.add(
                        WordTimingSegment(
                          wordPosition: wordPos,
                          startMs: max(0, rawStart),
                          endMs: max(max(0, rawStart), rawEnd),
                        ),
                      );
                    }

                    if (segments.isNotEmpty) {
                      chapterMap[vKey] = segments;
                    }
                  }
                }
                if (chapterMap.isNotEmpty) {
                  fetched = chapterMap;
                }
              }
            }
          } catch (e) {
            if (kDebugMode) {
              debugPrint(
                'WordTimingService error fetching segments for $chapterKey: $e',
              );
            }
          } finally {
            _inFlightChapterRequests.remove(chapterKey);
          }
          // ALWAYS resolve the chapter key — an empty map marks a failed or
          // unusable fetch so the remaining verses of this load fail FAST
          // instead of re-downloading the whole chapter once per verse.
          _putChapterCacheEntry(chapterKey, fetched ?? const {});
        }();
        _inFlightChapterRequests[chapterKey] = completerFuture;
        await completerFuture;
      }
    }

    if (_chapterCache.containsKey(chapterKey) &&
        _chapterCache[chapterKey]!.containsKey(verseKey)) {
      final segments = _chapterCache[chapterKey]![verseKey]!;
      if (segments.isNotEmpty) {
        _putVerseCacheEntry(directCacheKey, segments);
        return segments;
      }
    }

    throw Exception(
      'تعذر جلب التوقيت الحقيقي الدقيق لآية $verseKey بصوت القارئ المختار من الخادم. يُرجى التحقق من الاتصال بالإنترنت.',
    );
  }

  /// Groups verse words and their timing segments into cohesive line-level slices.
  static List<LineTimingSegment> groupIntoLineSegments({
    required VerseModel verse,
    required List<WordTimingSegment> wordTimings,
    int? totalAyahDurationMs,
  }) {
    final words = verse.words;
    if (words.isEmpty) {
      final endMs =
          totalAyahDurationMs ??
          (wordTimings.isNotEmpty ? wordTimings.last.endMs : 3000);
      return [
        LineTimingSegment(
          lineNumber: 1,
          startWordIndex: 0,
          endWordIndex: 0,
          startMs: 0,
          endMs: endMs,
        ),
      ];
    }

    final totalWords = words.length;
    List<List<int>> wordIndexChunks = [];
    if (totalWords <= 6) {
      wordIndexChunks = [List.generate(totalWords, (i) => i)];
    } else {
      // Balanced distribution: calculate optimal number of lines so every line has balanced word counts (3-5 words)
      final int numLines = (totalWords / 4.8).ceil();
      final int baseWordsPerLine = totalWords ~/ numLines;
      final int remainder = totalWords % numLines;

      wordIndexChunks = [];
      int currentIdx = 0;
      for (int l = 0; l < numLines; l++) {
        final chunkSize = baseWordsPerLine + (l < remainder ? 1 : 0);
        wordIndexChunks.add(List.generate(chunkSize, (k) => currentIdx + k));
        currentIdx += chunkSize;
      }
    }

    // Map spoken words (excluding ayah-end symbols) to their 1-based position
    // so timing lookups use wordPosition instead of raw index into verse.words.
    final spokenPositionByWordIdx = <int, int>{};
    int spokenPos = 0;
    for (int i = 0; i < words.length; i++) {
      if (words[i].charTypeName != 'end') {
        spokenPos++;
        spokenPositionByWordIdx[i] = spokenPos;
      }
    }

    final timingByPosition = <int, WordTimingSegment>{};
    for (final seg in wordTimings) {
      final existing = timingByPosition[seg.wordPosition];
      if (existing == null) {
        timingByPosition[seg.wordPosition] = seg;
      } else {
        timingByPosition[seg.wordPosition] = WordTimingSegment(
          wordPosition: seg.wordPosition,
          startMs: min(existing.startMs, seg.startMs),
          endMs: max(existing.endMs, seg.endMs),
        );
      }
    }

    WordTimingSegment? timingForWordIndex(int wordIdx) {
      final pos = spokenPositionByWordIdx[wordIdx];
      if (pos != null) {
        final byPos = timingByPosition[pos];
        if (byPos != null) return byPos;
        final fallbackIdx = pos - 1;
        if (fallbackIdx >= 0 && fallbackIdx < wordTimings.length) {
          return wordTimings[fallbackIdx];
        }
      }
      return null;
    }

    WordTimingSegment? firstTimingInChunk(List<int> chunk) {
      for (final idx in chunk) {
        final seg = timingForWordIndex(idx);
        if (seg != null) return seg;
      }
      return null;
    }

    WordTimingSegment? lastTimingInChunk(List<int> chunk) {
      for (int i = chunk.length - 1; i >= 0; i--) {
        final seg = timingForWordIndex(chunk[i]);
        if (seg != null) return seg;
      }
      return null;
    }

    final lineSegments = <LineTimingSegment>[];
    for (int lineIdx = 0; lineIdx < wordIndexChunks.length; lineIdx++) {
      final indices = wordIndexChunks[lineIdx];
      final firstWordIdx = indices.first;
      final lastWordIdx = indices.last;

      // First line starts at 0ms to cover intro audio; subsequent lines start
      // at their first spoken word onset and never rewind before the prior line.
      final int prevEndMs = lineSegments.isNotEmpty
          ? lineSegments.last.endMs
          : 0;
      final int startMs;
      if (lineIdx == 0) {
        startMs = 0;
      } else {
        final firstSeg = firstTimingInChunk(indices);
        startMs = firstSeg != null
            ? max(prevEndMs, firstSeg.startMs)
            : prevEndMs;
      }

      // End of line: chained cleanly to the next line's first spoken word onset.
      final int endMs;
      if (lineIdx + 1 < wordIndexChunks.length) {
        final nextFirstSeg = firstTimingInChunk(wordIndexChunks[lineIdx + 1]);
        final lastSeg = lastTimingInChunk(indices);
        endMs = nextFirstSeg != null
            ? nextFirstSeg.startMs
            : (lastSeg != null ? lastSeg.endMs : startMs + 2000);
      } else {
        // Final line in verse stays active until the very end of the ayah audio file
        final lastSegEnd = wordTimings.isNotEmpty
            ? wordTimings.last.endMs
            : (startMs + 2000);
        endMs = totalAyahDurationMs != null
            ? max(totalAyahDurationMs, lastSegEnd)
            : lastSegEnd;
      }

      lineSegments.add(
        LineTimingSegment(
          lineNumber: lineIdx + 1,
          startWordIndex: firstWordIdx,
          endWordIndex: lastWordIdx,
          startMs: startMs,
          endMs: max(startMs + 300, endMs),
        ),
      );
    }

    return lineSegments;
  }
}
