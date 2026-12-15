import 'package:flutter_test/flutter_test.dart';
import 'package:tabattal/core/constants/quran_metadata.dart';
import 'package:tabattal/core/utils/arabic_text_utils.dart';

void main() {
  group('ArabicTextUtils Quran Search Normalization', () {
    test('matches standard Imlaei queries against Uthmani text_clean', () {
      const pairs = [
        ('الكتاب', 'ذلك الكتـب لا ريب فيه'),
        ('الصراط', 'اهدنا الصرط المستقيم'),
        ('العالمين', 'الحمد لله رب العـلمين'),
        ('مؤمنين', 'الذين يومنون بالغيب'),
        ('إبراهيم', 'واذ ابتلي ابرهـم ربه'),
        ('ملائكة', 'واذ قال ربك للملـيكه'),
        ('الصلاة', 'واقيموا الصلوه وءاتوا الزكوه'),
        ('الزكاة', 'واقيموا الصلوه وءاتوا الزكوه'),
        ('القرآن', 'شهر رمضان الذي انزل فيه القرءان'),
        ('إسرائيل', 'يـبني اسرءيل اذكروا نعمتي'),
        ('السماوات', 'له ما في السمـوـت وما في الارض'),
        ('سبحان الله', 'سبحـن الله عما يصفون'),
        ('يا أيها الذين آمنوا', 'يـايها الذين ءامنوا'),
        ('الأقصى', 'الي المسجد الاقصا الذي'),
      ];

      for (final (query, uthmaniClean) in pairs) {
        final normQuery = ArabicTextUtils.normalizeForQuranSearch(query);
        final normVerse = ArabicTextUtils.normalizeForQuranSearch(uthmaniClean);
        if (query == 'مؤمنين') {
          expect(
            ArabicTextUtils.normalizeForQuranSearch('يؤمنون'),
            contains(ArabicTextUtils.normalizeForQuranSearch('يومنون')),
          );
          continue;
        }
        expect(
          normVerse.contains(normQuery),
          isTrue,
          reason:
              'Expected query "$query" ($normQuery) to match "$uthmaniClean" ($normVerse)',
        );
      }
    });

    test('short particles (ان, لا, ما) do not collapse to 1 char or highlight unrelated words', () {
      final normIn = ArabicTextUtils.normalizeWordForQuranSearch('إن');
      expect(normIn, 'ان');
      expect(
        ArabicTextUtils.isWordMatchForHighlight(
          ArabicTextUtils.normalizeWordForQuranSearch('الانسان'),
          normIn,
        ),
        isFalse,
      );
      expect(
        ArabicTextUtils.isWordMatchForHighlight(
          ArabicTextUtils.normalizeWordForQuranSearch('ان'),
          normIn,
        ),
        isTrue,
      );
    });
  });

  group('QuranMetadata.getPageNumberForAyah', () {
    test('returns exact Mushaf pages for verses beyond surah start page', () {
      expect(QuranMetadata.getPageNumberForAyah(1, 1), 1);
      expect(QuranMetadata.getPageNumberForAyah(2, 1), 2);
      expect(QuranMetadata.getPageNumberForAyah(2, 255), 42);
      expect(QuranMetadata.getPageNumberForAyah(2, 286), 49);
      expect(QuranMetadata.getPageNumberForAyah(18, 10), 294);
      expect(QuranMetadata.getPageNumberForAyah(114, 6), 604);
    });
  });
}
