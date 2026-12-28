import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tabattal/core/error/either.dart';
import 'package:tabattal/core/error/failures.dart';
import 'package:tabattal/features/quran_reader/domain/repositories/quran_repository.dart';
import 'package:tabattal/features/quran_reader/presentation/widgets/drawer/mobile/quran_index_view_mobile.dart';
import 'package:tabattal/features/quran_search/data/models/search_verse_model.dart';
import 'package:tabattal/features/quran_search/presentation/screens/mobile/quran_search_screen_mobile.dart';
import 'package:tabattal/l10n/app_localizations.dart';

class _StubSearchRepository implements QuranRepository {
  @override
  Future<Either<Failure, List<SearchVerseModel>>> searchQuran(
    String query,
  ) async => const Right(<SearchVerseModel>[]);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  Widget buildApp(Widget home, {Locale locale = const Locale('ar', 'SA')}) {
    return RepositoryProvider<QuranRepository>.value(
      value: _StubSearchRepository(),
      child: ScreenUtilInit(
        designSize: const Size(390, 844),
        minTextAdapt: true,
        splitScreenMode: false,
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: locale,
          home: home,
        ),
      ),
    );
  }

  group('Search keyboard dismissal on tap outside', () {
    testWidgets(
      'QuranIndexViewMobile dismisses keyboard when tapping empty area outside search bar while keeping focus on clear button',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(buildApp(const QuranIndexViewMobile()));
        await tester.pumpAndSettle();

        final textFieldFinder = find.byType(TextField);
        await tester.tap(textFieldFinder);
        await tester.pump();
        expect(FocusManager.instance.primaryFocus?.hasPrimaryFocus, isTrue);

        // Typing a non-matching query exposes a large empty area below the bar.
        await tester.enterText(textFieldFinder, 'غيرموجود');
        await tester.pump();
        expect(find.byIcon(Icons.cancel_rounded), findsOneWidget);

        // Tapping Clear inside the search bar TapRegion clears query without dropping focus.
        await tester.tap(find.byIcon(Icons.cancel_rounded));
        await tester.pump();
        expect(tester.widget<TextField>(textFieldFinder).controller?.text, '');
        expect(FocusManager.instance.primaryFocus?.hasPrimaryFocus, isTrue);

        // Re-enter query and tap empty space below the list -> keyboard dismisses!
        await tester.enterText(textFieldFinder, 'غيرموجود');
        await tester.pump();
        await tester.tapAt(const Offset(195, 700));
        await tester.pump();

        final editableState = tester.state<EditableTextState>(
          find.byType(EditableText),
        );
        expect(editableState.widget.focusNode.hasFocus, isFalse);
      },
    );

    testWidgets(
      'QuranSearchScreenMobile dismisses keyboard when tapping empty space outside search bar',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          buildApp(
            const QuranSearchScreenMobile(),
            locale: const Locale('ar', 'SA'),
          ),
        );
        await tester.pumpAndSettle();

        final textFieldFinder = find.byType(TextField);
        await tester.tap(textFieldFinder);
        await tester.pump();

        final editableState = tester.state<EditableTextState>(
          find.byType(EditableText),
        );
        expect(editableState.widget.focusNode.hasFocus, isTrue);

        // Tap empty area inside topics body -> TextField loses focus immediately.
        await tester.tapAt(const Offset(40, 220));
        await tester.pump();
        expect(editableState.widget.focusNode.hasFocus, isFalse);
      },
    );
  });
}
