import 'package:flutter_test/flutter_test.dart';
import 'package:tabattal/core/constants/quran_metadata.dart';
import 'package:tabattal/core/constants/reciter_catalog.dart';
import 'package:tabattal/core/error/exceptions.dart';
import 'package:tabattal/features/quran_reader/data/models/verse_model.dart';
import 'package:tabattal/features/quran_verse_card/presentation/widgets/shared/helpers/verse_card_text_utils.dart';
import 'package:tabattal/features/quran_video_studio/data/services/word_timing_service.dart';
import 'package:tabattal/features/quran_video_studio/domain/entities/video_enums.dart';
import 'package:tabattal/features/quran_video_studio/domain/entities/word_timing_segment.dart';

void main() {
  group('QuranMetadata exact page lookup', () {
    test('resolves exact Mushaf page numbers across boundary verses', () {
      expect(QuranMetadata.getPageNumberForAyah(1, 1), 1);
      expect(QuranMetadata.getPageNumberForAyah(1, 7), 1);
      expect(QuranMetadata.getPageNumberForAyah(2, 1), 2);
      expect(QuranMetadata.getPageNumberForAyah(2, 255), 42);
      expect(QuranMetadata.getPageNumberForAyah(2, 286), 49);
      expect(QuranMetadata.getPageNumberForAyah(18, 1), 293);
      expect(QuranMetadata.getPageNumberForAyah(36, 1), 440);
      expect(QuranMetadata.getPageNumberForAyah(112, 1), 604);
      expect(QuranMetadata.getPageNumberForAyah(114, 6), 604);
    });
  });

  group('Exceptions human-readable toString', () {
    test('returns clean message instead of Instance of ...', () {
      expect(
        ServerException('HTTP 500').toString(),
        'ServerException: HTTP 500',
      );
      expect(
        NetworkException('No internet').toString(),
        'NetworkException: No internet',
      );
      expect(
        CacheException('Missing key').toString(),
        'CacheException: Missing key',
      );
    });
  });

  group('ReciterCatalog lineByLine filtering', () {
    test(
      'excludes untimed and non-timed MP3Quran reciters from lineByLine category lists',
      () {
        final byCategory = ReciterCatalog.getVideoRecitersByCategory(
          VideoTextDisplayMode.lineByLine,
          surahNumber: 1,
        );
        for (final entry in byCategory.entries) {
          for (final reciter in entry.value) {
            final reciterPath = reciter['path']!;
            expect(
              ReciterCatalog.isReciterSupportedForMode(
                reciterPath,
                VideoTextDisplayMode.lineByLine,
                surahNumber: 1,
              ),
              isTrue,
              reason: 'Reciter $reciterPath in ${entry.key} must support lineByLine',
            );
          }
        }
      },
    );
  });

  group('WordTimingService.groupIntoLineSegments', () {
    test(
      'maps spoken word positions cleanly and never rewinds startMs to 0 on short timing arrays',
      () {
        final words = <WordModel>[
          for (int i = 1; i <= 10; i++)
            WordModel(
              id: i,
              textUthmani: 'كلمة$i',
              codeV2: 'g$i',
              lineNumber: 1,
              charTypeName: 'word',
              verseKey: '2:1',
            ),
          const WordModel(
            id: 11,
            textUthmani: '١',
            codeV2: 'end',
            lineNumber: 1,
            charTypeName: 'end',
            verseKey: '2:1',
          ),
        ];

        final verse = VerseModel(
          id: 2001,
          verseNumber: 1,
          verseKey: '2:1',
          textUthmani: 'test',
          words: words,
          juzNumber: 1,
        );

        // Intentionally provide only 6 spoken word timings for 10 spoken words + 1 end marker.
        final timings = [
          for (int i = 1; i <= 6; i++)
            WordTimingSegment(
              wordPosition: i,
              startMs: (i - 1) * 500,
              endMs: i * 500,
            ),
        ];

        final lines = WordTimingService.groupIntoLineSegments(
          verse: verse,
          wordTimings: timings,
          totalAyahDurationMs: 6000,
        );

        expect(lines.length, greaterThanOrEqualTo(2));
        expect(lines.first.startMs, 0);
        for (int i = 1; i < lines.length; i++) {
          expect(
            lines[i].startMs,
            greaterThanOrEqualTo(lines[i - 1].endMs),
            reason: 'Line $i must not rewind before previous line end',
          );
          expect(lines[i].endMs, greaterThan(lines[i].startMs));
        }
      },
    );
  });

  group('VerseCardTextUtils.buildQcfSpans', () {
    test('splits consecutive page runs into separate QCF_Pxxx spans', () {
      final spans = VerseCardTextUtils.buildQcfSpans(
        entries: const [
          (glyph: 'A', page: 48),
          (glyph: 'B', page: 48),
          (glyph: 'C', page: 49),
          (glyph: 'D', page: 49),
        ],
      );

      expect(spans.length, 3); // span(48), space, span(49)
      expect(spans[0].text, 'A B');
      expect(spans[0].style?.fontFamily, 'QCF_P048');
      expect(spans[1].text, ' ');
      expect(spans[2].text, 'C D');
      expect(spans[2].style?.fontFamily, 'QCF_P049');
    });
  });
}
