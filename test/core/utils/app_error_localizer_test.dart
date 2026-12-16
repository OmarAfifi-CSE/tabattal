import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tabattal/core/error/failures.dart';
import 'package:tabattal/core/utils/app_error_localizer.dart';
import 'package:tabattal/features/quran_audio/presentation/widgets/shared/listening_only_notice_banner.dart';
import 'package:tabattal/features/quran_video_studio/presentation/utils/video_studio_error_helper.dart';
import 'package:tabattal/features/quran_video_studio/presentation/widgets/shared/video_all_reciters_modal.dart';
import 'package:tabattal/l10n/app_localizations.dart';

void main() {
  Widget buildLocalizedHost({
    required Locale locale,
    required Widget child,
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

  group('AppErrorKeys & AppErrorLocalizer across ar / en / id', () {
    test('maps domain Failure subclasses to canonical error keys', () {
      expect(
        AppErrorKeys.fromFailure(const NetworkFailure('socket closed')),
        AppErrorKeys.networkConnection,
      );
      expect(
        AppErrorKeys.fromFailure(const ServerFailure('500')),
        AppErrorKeys.serverFetch,
      );
      expect(
        AppErrorKeys.fromFailure(const CacheFailure('db err')),
        AppErrorKeys.localDataLoad,
      );
    });

    for (final entry in <(Locale, String, String, String, String)>[
      (
        const Locale('ar', 'SA'),
        'تعذر الاتصال بالإنترنت',
        'المحتوى غير متاح مؤقتًا',
        'الملف الصوتي غير متوفر',
        'خادم معالجة الفيديو السحابي',
      ),
      (
        const Locale('en', 'US'),
        'Network connection error',
        'Content is temporarily unavailable',
        'Audio file not available',
        'cloud video export service',
      ),
      (
        const Locale('id', 'ID'),
        'Kesalahan koneksi jaringan',
        'Konten sementara tidak tersedia',
        'File audio tidak tersedia',
        'server video cloud',
      ),
    ]) {
      final (locale, netSub, unavailSub, audioSub, cloudSub) = entry;

      testWidgets(
        'localizes reader, audio, and video errors accurately for ${locale.languageCode}',
        (tester) async {
          late BuildContext capturedContext;
          await tester.pumpWidget(
            buildLocalizedHost(
              locale: locale,
              child: Builder(
                builder: (ctx) {
                  capturedContext = ctx;
                  return const SizedBox.shrink();
                },
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(
            AppErrorLocalizer.localize(
              capturedContext,
              AppErrorKeys.networkConnection,
            ),
            contains(netSub),
          );
          expect(
            AppErrorLocalizer.localize(
              capturedContext,
              AppErrorKeys.contentUnavailable,
            ),
            contains(unavailSub),
          );
          expect(
            AppErrorLocalizer.localize(
              capturedContext,
              AppErrorKeys.audioFileNotFound,
            ),
            contains(audioSub),
          );
          expect(
            AppErrorLocalizer.localizeTafsirDownloadError(
              capturedContext,
              AppErrorKeys.networkConnection,
            ),
            AppLocalizations.of(capturedContext)!.downloadFailedInternet,
          );
          expect(
            AppErrorLocalizer.localizeTafsirDownloadError(
              capturedContext,
              AppErrorKeys.serverFetch,
            ),
            AppLocalizations.of(capturedContext)!.downloadFailedServer,
          );
          expect(
            VideoStudioErrorHelper.getLocalizedError(
              capturedContext,
              'cloud export service unreachable',
            ),
            contains(cloudSub),
          );
          expect(
            VideoStudioErrorHelper.getLocalizedError(
              capturedContext,
              'Gagal merender teks ayat 5',
            ),
            AppLocalizations.of(capturedContext)!
                .videoStudioRenderVerseTextError(5),
          );
        },
      );
    }
  });

  group(
    'Indonesian UI widget localization & VideoAllRecitersModal clear fix',
    () {
      testWidgets(
        'ListeningOnlyNoticeBanner uses AppLocalizations cleanly in Indonesian',
        (tester) async {
          tester.view.physicalSize = const Size(390, 844);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          await tester.pumpWidget(
            buildLocalizedHost(
              locale: const Locale('id', 'ID'),
              child: const ListeningOnlyNoticeBanner(
                reciterName: 'أحمد العجمي',
                reciterPath: 'Ahmed_ibn_Ali_al-Ajamy_128kbps_ketaballah.net',
                surahNumber: 1,
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(
            find.text('Mode Hanya Mendengarkan (Qari ini)'),
            findsOneWidget,
          );
          expect(tester.takeException(), isNull);
        },
      );

      testWidgets(
        'VideoAllRecitersModal localizes search in Indonesian and clears TextField text on clear tap',
        (tester) async {
          tester.view.physicalSize = const Size(390, 844);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          await tester.pumpWidget(
            buildLocalizedHost(
              locale: const Locale('id', 'ID'),
              child: VideoAllRecitersModal(
                recitersByCategory: const {
                  'مرتل': [
                    {
                      'name': 'محمد صديق المنشاوي',
                      'path': 'Minshawy_Murattal_128kbps',
                    },
                  ],
                },
                initialCategory: 'مرتل',
                selectedReciter: 'محمد صديق المنشاوي',
                isEn: true,
                onReciterSelected: (_, _, _) {},
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(find.text('Cari nama qari...'), findsOneWidget);

          await tester.enterText(find.byType(TextField), 'zzzznotfound');
          await tester.pump();
          expect(find.text('Tidak ada qari yang cocok'), findsOneWidget);

          // Tap clear button inside TextField suffixIcon
          await tester.tap(find.byIcon(Icons.close_rounded).last);
          await tester.pump();

          final textField = tester.widget<TextField>(find.byType(TextField));
          expect(textField.controller?.text, isEmpty);
          expect(find.text('Tidak ada qari yang cocok'), findsNothing);
        },
      );
    },
  );
}
