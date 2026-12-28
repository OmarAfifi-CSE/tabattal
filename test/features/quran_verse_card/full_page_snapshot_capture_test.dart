import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tabattal/core/error/either.dart';
import 'package:tabattal/core/error/failures.dart';
import 'package:tabattal/features/quran_audio/presentation/bloc/audio_bloc.dart';
import 'package:tabattal/features/quran_audio/presentation/bloc/audio_event.dart';
import 'package:tabattal/features/quran_audio/presentation/bloc/audio_state.dart';
import 'package:tabattal/features/quran_bookmarks/domain/repositories/bookmark_repository.dart';
import 'package:tabattal/features/quran_bookmarks/presentation/bloc/bookmark_bloc.dart';
import 'package:tabattal/features/quran_hifz/presentation/bloc/hifz_bloc.dart';
import 'package:tabattal/features/quran_reader/data/models/verse_model.dart';
import 'package:tabattal/features/quran_reader/domain/repositories/quran_repository.dart';
import 'package:tabattal/features/quran_reader/presentation/bloc/quran_page_cache.dart';
import 'package:tabattal/features/quran_reader/presentation/widgets/mobile/quran_page_widget_mobile.dart';
import 'package:tabattal/features/quran_verse_card/presentation/widgets/mobile/verse_card_generator_sheet_mobile.dart';
import 'package:tabattal/features/quran_verse_card/presentation/widgets/shared/services/mushaf_page_snapshot_service.dart';
import 'package:tabattal/features/quran_video_studio/presentation/widgets/mobile/video_range_picker_mobile.dart';
import 'package:tabattal/features/settings/presentation/bloc/settings_bloc.dart';
import 'package:tabattal/l10n/app_localizations.dart';

class _StubAudioBloc extends Bloc<AudioEvent, AudioState> implements AudioBloc {
  _StubAudioBloc() : super(AudioIdle());

  @override
  bool get hasActiveVerseTimings => false;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeQuranRepository implements QuranRepository {
  final List<int> requestedPages = [];
  bool failAllLoads = false;

  @override
  Future<Either<Failure, List<LineData>>> getLinesByPage(int pageNumber) async {
    requestedPages.add(pageNumber);
    if (failAllLoads) {
      return const Left(CacheFailure('simulated page load error'));
    }
    final surah = pageNumber == 1 ? 1 : 2;
    return Right([
      LineData(
        lineNumber: 3,
        words: [
          WordModel(
            id: pageNumber * 100 + 1,
            textUthmani: 'بِسْمِ',
            codeV2: 'بِسْمِ',
            lineNumber: 3,
            charTypeName: 'word',
            verseKey: '$surah:1',
            pageNumber: pageNumber,
          ),
          WordModel(
            id: pageNumber * 100 + 2,
            textUthmani: 'ٱللَّهِ',
            codeV2: 'ٱللَّهِ',
            lineNumber: 3,
            charTypeName: 'word',
            verseKey: '$surah:1',
            pageNumber: pageNumber,
          ),
        ],
      ),
    ]);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (methodCall) async => '.',
        );
  });

  setUp(() {
    QuranPageCache.clear();
  });

  Future<Widget> buildTestHarness({
    required _FakeQuranRepository repo,
    required Widget child,
  }) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();

    return RepositoryProvider<QuranRepository>.value(
      value: repo,
      child: MultiBlocProvider(
        providers: [
          BlocProvider<SettingsBloc>(create: (_) => SettingsBloc(prefs: prefs)),
          BlocProvider<BookmarkBloc>(
            create: (_) =>
                BookmarkBloc(repository: BookmarkRepositoryImpl(prefs)),
          ),
          BlocProvider<HifzBloc>(create: (_) => HifzBloc()),
          BlocProvider<AudioBloc>(create: (_) => _StubAudioBloc()),
        ],
        child: ScreenUtilInit(
          designSize: const Size(412, 917),
          minTextAdapt: true,
          splitScreenMode: true,
          child: MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            locale: const Locale('ar', 'SA'),
            home: Scaffold(body: child),
          ),
        ),
      ),
    );
  }

  testWidgets(
    'MushafPageSnapshotService captures offscreen page PNG without live pageRepaintKey and cleans up OverlayEntry',
    (tester) async {
      tester.view.physicalSize = const Size(412, 917);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final repo = _FakeQuranRepository();
      late BuildContext capturedCtx;

      await tester.pumpWidget(
        await buildTestHarness(
          repo: repo,
          child: Builder(
            builder: (context) {
              capturedCtx = context;
              return const Center(child: Text('Host Screen'));
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Page 2 is neither cached nor mounted on screen.
      expect(QuranPageCache.get(2), isNull);
      expect(find.byType(QuranPageWidgetMobile), findsNothing);

      final bytes = await tester.runAsync(() async {
        final future = MushafPageSnapshotService.capturePage(
          capturedCtx,
          pageNumber: 2,
          fallbackBackgroundColor: const Color(0xFFFBF7F0),
        );
        // Pump real frames while capturePage awaits WidgetsBinding.endOfFrame.
        for (int i = 0; i < 6; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 20));
          await tester.pump();
        }
        return await future;
      });

      expect(repo.requestedPages, contains(2));
      expect(QuranPageCache.get(2), isNotNull);
      expect(bytes, isNotNull);
      expect(bytes!.length, greaterThan(100));
      // Verify PNG magic signature: 0x89 0x50 0x4E 0x47
      expect(bytes.sublist(0, 4), [0x89, 0x50, 0x4E, 0x47]);

      // Temporary offscreen overlay entry must be completely removed.
      await tester.pump();
      expect(find.byType(QuranPageWidgetMobile), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Drawer-opened Video Studio switches from Al-Fatihah (page 1) to Al-Baqarah (page 2) and captures Full Page cleanly',
    (tester) async {
      tester.view.physicalSize = const Size(412, 917);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final repo = _FakeQuranRepository();
      final alFatihah = VerseModel(
        id: 0,
        verseNumber: 1,
        verseKey: '1:1',
        textUthmani: '',
        juzNumber: 1,
        words: const [],
      );

      // Opened from Drawer while on Page 1: pageRepaintKey is intentionally null.
      await tester.pumpWidget(
        await buildTestHarness(
          repo: repo,
          child: VerseCardGeneratorSheetMobile(
            verse: alFatihah,
            pageNumber: 1,
            pageRepaintKey: null,
            initialFormat: ShareFormat.video,
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      // Change Surah to Al-Baqarah (Surah 2) via the Video Studio surah selector.
      final surahButton = find.descendant(
        of: find.byType(VideoRangePickerMobile),
        matching: find.textContaining('الفاتحة'),
      );
      expect(surahButton, findsOneWidget);
      await tester.ensureVisible(surahButton);
      await tester.pump();
      await tester.tap(surahButton, warnIfMissed: false);
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pump(const Duration(milliseconds: 350));

      // Select Al-Baqarah inside SurahPickerModal.
      final baqarahItem = find.textContaining('البقرة').last;
      await tester.tap(baqarahItem);
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pump(const Duration(milliseconds: 350));

      // Switch to Full Page ('صفحة كاملة') tab and run async capture frames.
      final fullPageTab = find.text('صفحة كاملة');
      expect(fullPageTab, findsOneWidget);
      await tester.ensureVisible(fullPageTab);
      await tester.pump();

      await tester.runAsync(() async {
        await tester.tap(fullPageTab, warnIfMissed: false);
        for (int i = 0; i < 10; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 25));
          await tester.pump();
        }
      });
      await tester.pump();

      // Must have requested Page 2 (Al-Baqarah), NOT failed with broken image!
      expect(repo.requestedPages, contains(2));
      expect(find.byIcon(Icons.broken_image_rounded), findsNothing);
      expect(find.byType(Image), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Overlapping offscreen captures cancel superseded OverlayEntry and keep only latest PNG',
    (tester) async {
      tester.view.physicalSize = const Size(412, 917);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final repo = _FakeQuranRepository();
      late BuildContext capturedCtx;

      await tester.pumpWidget(
        await buildTestHarness(
          repo: repo,
          child: Builder(
            builder: (context) {
              capturedCtx = context;
              return const Center(child: Text('Host Screen'));
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      final results = await tester.runAsync(() async {
        final first = MushafPageSnapshotService.capturePage(
          capturedCtx,
          pageNumber: 2,
          fallbackBackgroundColor: const Color(0xFFFBF7F0),
        );
        final second = MushafPageSnapshotService.capturePage(
          capturedCtx,
          pageNumber: 3,
          fallbackBackgroundColor: const Color(0xFFFBF7F0),
        );
        for (int i = 0; i < 8; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 20));
          await tester.pump();
        }
        return (await first, await second);
      });

      expect(results!.$1, isNull);
      expect(results.$2, isNotNull);
      expect(results.$2!.sublist(0, 4), [0x89, 0x50, 0x4E, 0x47]);

      await tester.pump();
      expect(find.byType(QuranPageWidgetMobile), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Full Page Share and Save buttons stay disabled when snapshot capture fails',
    (tester) async {
      tester.view.physicalSize = const Size(412, 917);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final repo = _FakeQuranRepository()..failAllLoads = true;
      final alFatihah = VerseModel(
        id: 0,
        verseNumber: 1,
        verseKey: '1:1',
        textUthmani: '',
        juzNumber: 1,
        words: const [],
      );

      await tester.pumpWidget(
        await buildTestHarness(
          repo: repo,
          child: VerseCardGeneratorSheetMobile(
            verse: alFatihah,
            pageNumber: 1,
            pageRepaintKey: null,
            initialFormat: ShareFormat.fullPage,
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.byIcon(Icons.broken_image_rounded), findsOneWidget);
      final shareBtn = tester.widget<ElevatedButton>(
        find.byType(ElevatedButton).first,
      );
      final saveBtn = tester.widget<OutlinedButton>(
        find.byType(OutlinedButton).first,
      );
      expect(shareBtn.onPressed, isNull);
      expect(saveBtn.onPressed, isNull);
      expect(tester.takeException(), isNull);
    },
  );
}
