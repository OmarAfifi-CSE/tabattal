import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tabattal/features/quran_verse_card/presentation/widgets/shared/widgets/surah_picker_modal.dart';
import 'package:tabattal/features/quran_verse_card/presentation/widgets/shared/widgets/verse_card_range_picker.dart';
import 'package:tabattal/features/quran_video_studio/presentation/widgets/mobile/video_range_picker_mobile.dart';
import 'package:tabattal/l10n/app_localizations.dart';

void main() {
  Widget buildApp(
    Widget child, {
    Locale locale = const Locale('ar', 'SA'),
    Size size = const Size(390, 844),
  }) {
    return ScreenUtilInit(
      designSize: size,
      minTextAdapt: true,
      splitScreenMode: false,
      child: MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: locale,
        home: Scaffold(body: child),
      ),
    );
  }

  group('SurahPickerModal.filterSurahs', () {
    test('returns all 114 surahs when query is empty or whitespace', () {
      expect(SurahPickerModal.filterSurahs('').length, 114);
      expect(SurahPickerModal.filterSurahs('   ').first, 1);
      expect(SurahPickerModal.filterSurahs('').last, 114);
    });

    test(
      'matches Arabic names with hamza, ta-marbuta, and prefix variations',
      () {
        expect(SurahPickerModal.filterSurahs('الكهف'), contains(18));
        expect(SurahPickerModal.filterSurahs('كهف'), contains(18));
        expect(SurahPickerModal.filterSurahs('الفاتحه'), contains(1));
        expect(SurahPickerModal.filterSurahs('ال عمران'), contains(3));
        expect(SurahPickerModal.filterSurahs('آل عمران'), contains(3));
        expect(SurahPickerModal.filterSurahs('سورة البقرة'), [2]);
        expect(SurahPickerModal.filterSurahs('سُورَةُ البَقَرَةِ'), [2]);
        expect(SurahPickerModal.filterSurahs('ابراهيم'), contains(14));
        expect(SurahPickerModal.filterSurahs('إبراهيم'), contains(14));
        expect(SurahPickerModal.filterSurahs('الرحمان'), contains(55));
      },
    );

    test(
      'matches English transliterations ignoring hyphens and apostrophes',
      () {
        expect(SurahPickerModal.filterSurahs('kahf'), contains(18));
        expect(SurahPickerModal.filterSurahs('Al-Kahf'), contains(18));
        expect(SurahPickerModal.filterSurahs('yasin'), contains(36));
        expect(SurahPickerModal.filterSurahs('Ya-Sin'), contains(36));
        expect(SurahPickerModal.filterSurahs('imran'), contains(3));
        expect(SurahPickerModal.filterSurahs('surah ikhlas'), [112]);
      },
    );

    test('matches Western and Arabic-Indic surah numbers with exact first', () {
      expect(SurahPickerModal.filterSurahs('18'), [18]);
      expect(SurahPickerModal.filterSurahs('018'), [18]);
      expect(SurahPickerModal.filterSurahs('١٨'), [18]);
      expect(SurahPickerModal.filterSurahs('٠٠٢'), [2]);
      expect(SurahPickerModal.filterSurahs('114'), [114]);
      expect(SurahPickerModal.filterSurahs('١١٤'), [114]);
      final ones = SurahPickerModal.filterSurahs('1');
      expect(ones.first, 1);
      expect(ones, containsAll([1, 10, 18, 114]));
    });

    test('returns empty list when no surah matches', () {
      expect(SurahPickerModal.filterSurahs('zzzznotfound'), isEmpty);
    });
  });

  group('SurahPickerModal widget behavior', () {
    testWidgets(
      'filters surahs via search field, shows empty state, and returns selected surah',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        int? selectedSurah;
        await tester.pumpWidget(
          buildApp(
            SizedBox(
              width: 390,
              height: 640,
              child: SurahPickerModal(
                currentSurahNumber: 1,
                onSurahSelected: (s) => selectedSurah = s,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('سورة الفاتحة'), findsOneWidget);

        // Search by Arabic name
        await tester.enterText(find.byType(TextField), 'الكهف');
        await tester.pump();
        expect(find.text('سورة الكهف'), findsOneWidget);
        expect(find.text('سورة الفاتحة'), findsNothing);

        // Tap matching surah
        await tester.tap(find.text('سورة الكهف'));
        await tester.pump();
        expect(selectedSurah, 18);

        // Search non-existent -> empty state
        await tester.enterText(find.byType(TextField), 'غيرموجود');
        await tester.pump();
        expect(find.text('لم يتم العثور على سور مطابقة'), findsOneWidget);

        // Clear search restores list
        await tester.tap(find.byIcon(Icons.cancel_rounded));
        await tester.pump();
        expect(find.text('سورة الفاتحة'), findsOneWidget);
      },
    );

    testWidgets(
      'VideoRangePickerMobile opens SurahPickerModal and propagates surah change',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        int? pickedSurah;
        await tester.pumpWidget(
          buildApp(
            Padding(
              padding: const EdgeInsets.all(16),
              child: VideoRangePickerMobile(
                surahNumber: 1,
                startAyah: 1,
                endAyah: 1,
                onSurahChanged: (s) => pickedSurah = s,
                onStartAyahChanged: (_) {},
                onEndAyahChanged: (_) {},
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Tap Surah selector row
        await tester.tap(find.byIcon(Icons.menu_book_rounded));
        await tester.pumpAndSettle();

        expect(find.text('اختر السورة'), findsOneWidget);

        await tester.enterText(find.byType(TextField), '١٨');
        await tester.pump();
        await tester.tap(find.text('سورة الكهف'));
        await tester.pumpAndSettle();

        expect(pickedSurah, 18);
        expect(find.text('اختر السورة'), findsNothing);
      },
    );

    testWidgets(
      'VerseCardRangePicker opens SurahPickerModal as dialog on wide screens',
      (tester) async {
        tester.view.physicalSize = const Size(900, 700);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        int? pickedSurah;
        await tester.pumpWidget(
          buildApp(
            Padding(
              padding: const EdgeInsets.all(16),
              child: VerseCardRangePicker(
                surahNumber: 2,
                startAyah: 1,
                endAyah: 1,
                totalAyahsInSurah: 286,
                onSurahChanged: (s) => pickedSurah = s,
                onStartAyahChanged: (_) {},
                onEndAyahChanged: (_) {},
              ),
            ),
            locale: const Locale('en', 'US'),
            size: const Size(900, 700),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byIcon(Icons.menu_book_rounded));
        await tester.pumpAndSettle();

        expect(find.byType(Dialog), findsOneWidget);
        expect(find.text('Select Surah'), findsOneWidget);

        await tester.enterText(find.byType(TextField), 'yasin');
        await tester.pump();
        await tester.tap(find.text('Surah Ya-Sin'));
        await tester.pumpAndSettle();

        expect(pickedSurah, 36);
        expect(find.byType(Dialog), findsNothing);
      },
    );

    testWidgets(
      'SurahPickerModal dialog renders without RenderFlex overflow on short landscape viewport with keyboard',
      (tester) async {
        tester.view.physicalSize = const Size(844, 390);
        tester.view.devicePixelRatio = 1.0;
        tester.view.viewInsets = const FakeViewPadding(bottom: 220);
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetViewInsets);

        await tester.pumpWidget(
          buildApp(
            Builder(
              builder: (ctx) => ElevatedButton(
                onPressed: () => SurahPickerModal.show(
                  context: ctx,
                  currentSurahNumber: 1,
                  onSurahSelected: (_) {},
                  useDialog: true,
                ),
                child: const Text('Open'),
              ),
            ),
            size: const Size(844, 390),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();

        expect(find.byType(Dialog), findsOneWidget);
        expect(tester.takeException(), isNull);

        await tester.enterText(find.byType(TextField), 'غيرموجود');
        await tester.pump();
        expect(tester.takeException(), isNull);
      },
    );
  });
}
