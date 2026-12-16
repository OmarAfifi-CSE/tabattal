import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tabattal/core/constants/reciter_catalog.dart';
import 'package:tabattal/features/quran_reader/presentation/widgets/drawer/desktop/quran_index_view_desktop.dart';
import 'package:tabattal/features/quran_reader/presentation/widgets/drawer/mobile/quran_index_view_mobile.dart';
import 'package:tabattal/features/quran_reader/presentation/widgets/drawer/tablet/quran_index_view_tablet.dart';
import 'package:tabattal/features/quran_reader/presentation/widgets/drawer/web/quran_index_view_web.dart';
import 'package:tabattal/features/quran_video_studio/domain/entities/video_enums.dart';
import 'package:tabattal/features/quran_video_studio/presentation/widgets/mobile/video_reciter_selector_mobile.dart';
import 'package:tabattal/features/quran_video_studio/presentation/widgets/web/video_reciter_selector_web.dart';
import 'package:tabattal/l10n/app_localizations.dart';

void main() {
  Widget buildApp(
    Widget home, {
    Locale locale = const Locale('ar', 'SA'),
    Size designSize = const Size(390, 844),
  }) {
    return ScreenUtilInit(
      designSize: designSize,
      minTextAdapt: true,
      splitScreenMode: false,
      child: MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: locale,
        home: home,
      ),
    );
  }

  group('QuranIndexViewMobile search', () {
    testWidgets(
      'searches Surahs and Juzs independently, preserves per-tab queries, and returns selected start page',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        int? poppedPage;
        await tester.pumpWidget(
          buildApp(
            Builder(
              builder: (context) => Scaffold(
                body: ElevatedButton(
                  onPressed: () async {
                    poppedPage = await Navigator.push<int>(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const QuranIndexViewMobile(),
                      ),
                    );
                  },
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('open'));
        await tester.pumpAndSettle();

        // Initially on Surahs tab with Surah hint
        expect(find.text('سورة الفاتحة'), findsOneWidget);
        expect(find.text('ابحث باسم السورة أو رقمها...'), findsOneWidget);

        // Search Surah by Arabic name
        await tester.enterText(find.byType(TextField), 'الكهف');
        await tester.pump();
        expect(find.text('سورة الكهف'), findsOneWidget);
        expect(find.text('سورة الفاتحة'), findsNothing);

        // Switch to Juzs tab: search bar clears to Juz query (empty) and hint updates
        await tester.tap(find.text('الأجزاء'));
        await tester.pumpAndSettle();
        expect(find.text('ابحث باسم الجزء أو رقمه...'), findsOneWidget);
        expect(find.text('الجزء الأول'), findsOneWidget);

        // Search Juz by famous nickname ('عم')
        await tester.enterText(find.byType(TextField), 'عم');
        await tester.pump();
        expect(find.text('الجزء الثلاثون'), findsOneWidget);
        expect(find.text('الجزء الأول'), findsNothing);

        // Switch back to Surahs tab: Surah query ('الكهف') is preserved
        await tester.tap(find.text('السور'));
        await tester.pumpAndSettle();
        expect(find.text('سورة الكهف'), findsOneWidget);
        expect(find.text('سورة الفاتحة'), findsNothing);

        // Clear search button restores full list
        await tester.tap(find.byIcon(Icons.cancel_rounded));
        await tester.pump();
        expect(find.text('سورة الفاتحة'), findsOneWidget);

        // Non-matching Surah query shows empty state
        await tester.enterText(find.byType(TextField), 'غيرموجود');
        await tester.pump();
        expect(find.text('لم يتم العثور على سور مطابقة'), findsOneWidget);

        // Search by Arabic-Indic digits and tap result -> pops page 293 (Al-Kahf)
        await tester.enterText(find.byType(TextField), '١٨');
        await tester.pump();
        expect(find.text('سورة الكهف'), findsOneWidget);
        await tester.tap(find.text('سورة الكهف'));
        await tester.pumpAndSettle();
        expect(poppedPage, 293);
      },
    );

    testWidgets(
      'opens directly on Juzs tab, shows empty state, and pops Juz 30 start page',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        int? poppedPage;
        await tester.pumpWidget(
          buildApp(
            Builder(
              builder: (context) => Scaffold(
                body: ElevatedButton(
                  onPressed: () async {
                    poppedPage = await Navigator.push<int>(
                      context,
                      MaterialPageRoute(
                        builder: (_) =>
                            const QuranIndexViewMobile(initialIndex: 1),
                      ),
                    );
                  },
                  child: const Text('open-juz'),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('open-juz'));
        await tester.pumpAndSettle();

        expect(find.text('ابحث باسم الجزء أو رقمه...'), findsOneWidget);

        // Non-existent Juz shows Juz empty state
        await tester.enterText(find.byType(TextField), 'غيرموجود');
        await tester.pump();
        expect(find.text('لم يتم العثور على أجزاء مطابقة'), findsOneWidget);

        // Search Juz 30 by accusative Arabic form and tap -> pops page 582
        await tester.enterText(find.byType(TextField), 'الجزء الثلاثين');
        await tester.pump();
        expect(find.text('الجزء الثلاثون'), findsOneWidget);
        await tester.tap(find.text('الجزء الثلاثون'));
        await tester.pumpAndSettle();
        expect(poppedPage, 582);
      },
    );

    testWidgets(
      'resets scroll position to top when filtering a scrolled Surah list',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(buildApp(const QuranIndexViewMobile()));
        await tester.pumpAndSettle();

        // Scroll far down so Surah Al-Fatihah is offscreen
        await tester.drag(find.byType(ListView), const Offset(0, -1500));
        await tester.pumpAndSettle();
        expect(find.text('سورة الفاتحة'), findsNothing);

        // Filter by '1' (16 matching Surahs, #1 Al-Fatihah first): must snap to top
        await tester.enterText(find.byType(TextField), '1');
        await tester.pumpAndSettle();
        expect(find.text('سورة الفاتحة'), findsOneWidget);
      },
    );
  });

  group('QuranIndexView Tablet, Desktop, and Web search', () {
    testWidgets(
      'QuranIndexViewWeb filters Surahs and Juzs in landscape GridView and English locale',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        int? poppedPage;
        await tester.pumpWidget(
          buildApp(
            Builder(
              builder: (context) => Scaffold(
                body: ElevatedButton(
                  onPressed: () async {
                    poppedPage = await Navigator.push<int>(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const QuranIndexViewWeb(),
                      ),
                    );
                  },
                  child: const Text('open-web'),
                ),
              ),
            ),
            locale: const Locale('en', 'US'),
            designSize: const Size(1280, 800),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('open-web'));
        await tester.pumpAndSettle();

        expect(find.byType(GridView), findsOneWidget);
        expect(find.text('Search by surah name or number...'), findsOneWidget);

        await tester.enterText(find.byType(TextField), 'yasin');
        await tester.pump();
        expect(find.text('Surah Ya-Sin'), findsOneWidget);

        await tester.tap(find.text('Juzs'));
        await tester.pumpAndSettle();
        expect(find.text('Search by juz name or number...'), findsOneWidget);

        await tester.enterText(find.byType(TextField), "juz' amma");
        await tester.pump();
        expect(find.text("Juz' 30"), findsOneWidget);
        await tester.tap(find.text("Juz' 30"));
        await tester.pumpAndSettle();
        expect(poppedPage, 582);
      },
    );

    testWidgets(
      'QuranIndexViewTablet portrait and QuranIndexViewDesktop landscape filter cleanly without overflow',
      (tester) async {
        // Tablet portrait (ListView)
        tester.view.physicalSize = const Size(768, 1024);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          buildApp(
            const QuranIndexViewTablet(),
            designSize: const Size(768, 1024),
          ),
        );
        await tester.pumpAndSettle();

        await tester.enterText(find.byType(TextField), 'تبارك');
        await tester.pump();
        expect(find.text('لم يتم العثور على سور مطابقة'), findsOneWidget);

        await tester.tap(find.text('الأجزاء'));
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField), 'تبارك');
        await tester.pump();
        expect(find.text('الجزء التاسع والعشرون'), findsOneWidget);

        // Desktop landscape (GridView)
        tester.view.physicalSize = const Size(1280, 720);
        await tester.pumpWidget(
          buildApp(
            const QuranIndexViewDesktop(),
            designSize: const Size(1280, 720),
          ),
        );
        await tester.pumpAndSettle();

        await tester.enterText(find.byType(TextField), '١١٤');
        await tester.pump();
        expect(find.text('سورة الناس'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'QuranIndexViewMobile renders and searches Surahs & Juzs accurately in Indonesian locale',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          buildApp(
            const QuranIndexViewMobile(),
            locale: const Locale('id', 'ID'),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Cari nama atau nomor surah...'), findsOneWidget);

        await tester.enterText(find.byType(TextField), 'Surat Al-Kahf');
        await tester.pump();
        expect(find.text('Surah Al-Kahf'), findsOneWidget);

        await tester.tap(find.text('Juz'));
        await tester.pumpAndSettle();
        expect(find.text('Cari nama atau nomor juz...'), findsOneWidget);

        await tester.enterText(find.byType(TextField), 'amma');
        await tester.pump();
        expect(find.text('Juz 30'), findsOneWidget);

        await tester.enterText(find.byType(TextField), 'tidakada');
        await tester.pump();
        expect(find.text('Tidak ada juz yang cocok'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('VideoReciterSelectorLogicMixin across platforms', () {
    testWidgets(
      'VideoReciterSelectorWeb switches category and fires callback cleanly',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        String? pickedName;
        String? pickedCategory;
        await tester.pumpWidget(
          buildApp(
            Scaffold(
              body: VideoReciterSelectorWeb(
                selectedReciter: ReciterCatalog.defaultReciter,
                selectedCategory: ReciterCatalog.defaultCategory,
                displayMode: VideoTextDisplayMode.lineByLine,
                surahNumber: 1,
                onReciterSelected: (name, category, _) {
                  pickedName = name;
                  pickedCategory = category;
                },
              ),
            ),
            designSize: const Size(1280, 800),
          ),
        );
        await tester.pumpAndSettle();

        // Tap another category chip ('مجود')
        await tester.tap(find.text('مجود'));
        await tester.pumpAndSettle();

        expect(pickedCategory, 'مجود');
        expect(pickedName, isNotNull);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'VideoReciterSelectorMobile handles surahNumber update cleanly without exceptions',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        Widget buildSelector(int surah) => buildApp(
          Scaffold(
            body: VideoReciterSelectorMobile(
              selectedReciter: ReciterCatalog.defaultReciter,
              selectedCategory: ReciterCatalog.defaultCategory,
              displayMode: VideoTextDisplayMode.lineByLine,
              surahNumber: surah,
              onReciterSelected: (_, _, _) {},
            ),
          ),
        );

        await tester.pumpWidget(buildSelector(1));
        await tester.pumpAndSettle();
        await tester.pumpWidget(buildSelector(18));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
      },
    );
  });
}
