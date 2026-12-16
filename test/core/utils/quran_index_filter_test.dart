import 'package:flutter_test/flutter_test.dart';
import 'package:tabattal/core/utils/quran_index_filter.dart';

void main() {
  group('QuranIndexFilter.filterSurahs', () {
    test('handles empty, whitespace, and bare prefix queries', () {
      expect(QuranIndexFilter.filterSurahs('').length, 114);
      expect(QuranIndexFilter.filterSurahs('   ').first, 1);
      expect(QuranIndexFilter.filterSurahs('').last, 114);
      expect(
        QuranIndexFilter.filterSurahs('', emptyReturnsAll: false),
        isEmpty,
      );
      expect(
        QuranIndexFilter.filterSurahs('   ', emptyReturnsAll: false),
        isEmpty,
      );

      // Bare prefix words keep all results visible in pickers/index while
      // returning empty in full-text verse search.
      expect(QuranIndexFilter.filterSurahs('سورة').length, 114);
      expect(QuranIndexFilter.filterSurahs('سوره ').length, 114);
      expect(QuranIndexFilter.filterSurahs('surah').length, 114);
      expect(
        QuranIndexFilter.filterSurahs('سورة', emptyReturnsAll: false),
        isEmpty,
      );
      expect(
        QuranIndexFilter.filterSurahs('surah', emptyReturnsAll: false),
        isEmpty,
      );
    });

    test('matches Arabic names with diacritics, hamza, and prefix forms', () {
      expect(QuranIndexFilter.filterSurahs('الكهف'), [18]);
      expect(QuranIndexFilter.filterSurahs('كهف'), [18]);
      expect(QuranIndexFilter.filterSurahs('الفاتحه'), [1]);
      expect(QuranIndexFilter.filterSurahs('آل عمران'), [3]);
      expect(QuranIndexFilter.filterSurahs('ال عمران'), [3]);
      expect(QuranIndexFilter.filterSurahs('سورة البقرة'), [2]);
      expect(QuranIndexFilter.filterSurahs('سورةالبقرة'), [2]);
      expect(QuranIndexFilter.filterSurahs('سُورَةُ البَقَرَةِ'), [2]);
      expect(QuranIndexFilter.filterSurahs('إبراهيم'), [14]);
      expect(QuranIndexFilter.filterSurahs('ابراهيم'), [14]);
      expect(QuranIndexFilter.filterSurahs('الرحمان'), [55]);
      expect(QuranIndexFilter.filterSurahs('الفتح').first, 48);
    });

    test('matches English transliterations ignoring punctuation', () {
      expect(QuranIndexFilter.filterSurahs('Al-Kahf'), [18]);
      expect(QuranIndexFilter.filterSurahs('kahf'), [18]);
      expect(QuranIndexFilter.filterSurahs('Ya-Sin'), [36]);
      expect(QuranIndexFilter.filterSurahs('yasin'), [36]);
      expect(QuranIndexFilter.filterSurahs('surah ikhlas'), [112]);
      expect(QuranIndexFilter.filterSurahs('surat al-kahf'), [18]);
      expect(QuranIndexFilter.filterSurahs('Surat 18'), [18]);
      expect(QuranIndexFilter.filterSurahs('surat').length, 114);
      expect(QuranIndexFilter.filterSurahs('imran'), [3]);
    });

    test(
      'matches Western, Arabic-Indic, and zero-padded numbers with exact first',
      () {
        expect(QuranIndexFilter.filterSurahs('18'), [18]);
        expect(QuranIndexFilter.filterSurahs('١٨'), [18]);
        expect(QuranIndexFilter.filterSurahs('018'), [18]);
        expect(QuranIndexFilter.filterSurahs('٠٠٢'), [2]);
        expect(QuranIndexFilter.filterSurahs('سورة 18'), [18]);
        expect(QuranIndexFilter.filterSurahs('سورة18'), [18]);
        expect(QuranIndexFilter.filterSurahs('سورة ١٨'), [18]);

        final ones = QuranIndexFilter.filterSurahs('1');
        expect(ones.first, 1);
        expect(ones, containsAll([1, 10, 18, 100, 114]));

        expect(QuranIndexFilter.filterSurahs('0'), isEmpty);
        expect(QuranIndexFilter.filterSurahs('00'), isEmpty);
        expect(QuranIndexFilter.filterSurahs('115'), isEmpty);

        expect(
          QuranIndexFilter.filterSurahs('18', allowNumberSearch: false),
          isEmpty,
        );
        expect(
          QuranIndexFilter.filterSurahs('١٨', allowNumberSearch: false),
          isEmpty,
        );
      },
    );
  });

  group('QuranIndexFilter.filterJuzs', () {
    test('handles empty, whitespace, and bare prefix queries', () {
      expect(QuranIndexFilter.filterJuzs('').length, 30);
      expect(QuranIndexFilter.filterJuzs('').first, 1);
      expect(QuranIndexFilter.filterJuzs('').last, 30);
      expect(QuranIndexFilter.filterJuzs('', emptyReturnsAll: false), isEmpty);

      expect(QuranIndexFilter.filterJuzs('الجزء').length, 30);
      expect(QuranIndexFilter.filterJuzs('جزء ').length, 30);
      expect(QuranIndexFilter.filterJuzs('ٱلجزء').length, 30);
      expect(QuranIndexFilter.filterJuzs('juz').length, 30);
      expect(QuranIndexFilter.filterJuzs('part').length, 30);
      expect(
        QuranIndexFilter.filterJuzs('الجزء', emptyReturnsAll: false),
        isEmpty,
      );
    });

    test('matches Arabic ordinal names including accusative forms', () {
      expect(QuranIndexFilter.filterJuzs('الأول'), [1]);
      expect(QuranIndexFilter.filterJuzs('الاول'), [1]);
      expect(QuranIndexFilter.filterJuzs('الجزء الأول'), [1]);
      expect(QuranIndexFilter.filterJuzs('الجزءالأول'), [1]);
      expect(QuranIndexFilter.filterJuzs('ٱلجزء الثاني'), [2, 12, 22]);
      expect(QuranIndexFilter.filterJuzs('الحادي عشر'), [11]);
      expect(QuranIndexFilter.filterJuzs('العشرون').first, 20);
      expect(QuranIndexFilter.filterJuzs('العشرين').first, 20);
      expect(QuranIndexFilter.filterJuzs('الحادي والعشرون'), [21]);
      expect(QuranIndexFilter.filterJuzs('الحادي والعشرين'), [21]);
      expect(QuranIndexFilter.filterJuzs('الثلاثون'), [30]);
      expect(QuranIndexFilter.filterJuzs('الثلاثين'), [30]);
      expect(QuranIndexFilter.filterJuzs('الجزء الثلاثين'), [30]);
    });

    test('matches famous traditional Arabic Juz nicknames safely', () {
      expect(QuranIndexFilter.filterJuzs('عم'), [30]);
      expect(QuranIndexFilter.filterJuzs('جزء عم'), [30]);
      expect(QuranIndexFilter.filterJuzs('جزءعم'), [30]);
      expect(QuranIndexFilter.filterJuzs('تبارك'), [29]);
      expect(QuranIndexFilter.filterJuzs('جزء تبارك'), [29]);
      expect(QuranIndexFilter.filterJuzs('قد سمع'), [28]);
      expect(QuranIndexFilter.filterJuzs('الذاريات'), [27]);
      expect(QuranIndexFilter.filterJuzs('حم'), [26]);
      expect(QuranIndexFilter.filterJuzs('سيقول'), [2]);
      expect(QuranIndexFilter.filterJuzs('الم').first, 1);

      // Single-letter 'ع' must not falsely match 2-letter alias 'عم' (30).
      expect(QuranIndexFilter.filterJuzs('ع'), isNot(contains(30)));
    });

    test('matches English ordinals, nicknames, and numbers', () {
      expect(QuranIndexFilter.filterJuzs('first').first, 1);
      expect(QuranIndexFilter.filterJuzs('twenty').first, 20);
      expect(QuranIndexFilter.filterJuzs('thirty'), [30]);
      expect(QuranIndexFilter.filterJuzs('thirtieth'), [30]);
      expect(QuranIndexFilter.filterJuzs('amma'), [30, 20]);
      expect(QuranIndexFilter.filterJuzs("juz' amma"), [30, 20]);
      expect(QuranIndexFilter.filterJuzs("juz' 30"), [30]);
      expect(QuranIndexFilter.filterJuzs("juz'").length, 30);
      expect(QuranIndexFilter.filterJuzs('juz2').first, 2);
      expect(QuranIndexFilter.filterJuzs('juz2'), containsAll([2, 20, 29]));
      expect(QuranIndexFilter.filterJuzs('tabarak'), [29]);
      expect(QuranIndexFilter.filterJuzs('juz 30'), [30]);
      expect(QuranIndexFilter.filterJuzs('juz30'), [30]);
      expect(QuranIndexFilter.filterJuzs('الجزء٣٠'), [30]);

      final twos = QuranIndexFilter.filterJuzs('part 2');
      expect(twos.first, 2);
      expect(twos, containsAll([2, 20, 25, 29]));
    });

    test('matches Western, Arabic-Indic, and zero-padded Juz numbers', () {
      expect(QuranIndexFilter.filterJuzs('30'), [30]);
      expect(QuranIndexFilter.filterJuzs('٣٠'), [30]);
      expect(QuranIndexFilter.filterJuzs('02'), [2]);
      expect(QuranIndexFilter.filterJuzs('٠٠٢'), [2]);

      final ones = QuranIndexFilter.filterJuzs('1');
      expect(ones.first, 1);
      expect(ones, containsAll([1, 10, 11, 19]));

      expect(QuranIndexFilter.filterJuzs('0'), isEmpty);
      expect(QuranIndexFilter.filterJuzs('00'), isEmpty);
      expect(QuranIndexFilter.filterJuzs('31'), isEmpty);
      expect(QuranIndexFilter.filterJuzs('zzzznotfound'), isEmpty);
    });
  });

  group('QuranSearchLogicMixin delegation mode compatibility', () {
    test('returns empty for empty, bare prefix, or pure numbers', () {
      List<int> matchForSearch(String q) => QuranIndexFilter.filterSurahs(
        q,
        emptyReturnsAll: false,
        allowNumberSearch: false,
      );
      expect(matchForSearch(''), isEmpty);
      expect(matchForSearch('سورة'), isEmpty);
      expect(matchForSearch('18'), isEmpty);
      expect(matchForSearch('الكهف'), [18]);
      expect(matchForSearch('سورة البقرة'), [2]);
    });
  });
}
