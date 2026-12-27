import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tabattal/core/bloc/volume/app_volume_cubit.dart';
import 'package:tabattal/core/services/audio_preferences_service.dart';
import 'package:tabattal/features/quran_audio/presentation/bloc/audio_state.dart';
import 'package:tabattal/features/quran_audio/presentation/widgets/shared/audio_volume_capsule.dart';
import 'package:tabattal/features/quran_bookmarks/presentation/bloc/bookmark_state.dart';
import 'package:tabattal/features/quran_reader/data/models/verse_model.dart';
import 'package:tabattal/features/quran_video_studio/data/services/canvas_overlay_generator.dart';
import 'package:tabattal/features/quran_video_studio/domain/entities/video_enums.dart';
import 'package:tabattal/features/quran_video_studio/domain/entities/video_project_config.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('AudioState rebuild-isolation predicates', () {
    test(
      'playbackStatusChanged ignores verse ticks and reacts to play/loading',
      () {
        expect(
          AudioState.playbackStatusChanged(
            const AudioPlaying(2001),
            const AudioPlaying(2002),
          ),
          isFalse,
        );
        expect(
          AudioState.playbackStatusChanged(
            const AudioPlaying(1007),
            const AudioPlaying(2001),
          ),
          isFalse,
        );
        expect(
          AudioState.playbackStatusChanged(
            const AudioPlaying(2001),
            const AudioPaused(2001),
          ),
          isTrue,
        );
        expect(
          AudioState.playbackStatusChanged(AudioIdle(), AudioLoading()),
          isTrue,
        );
        expect(
          AudioState.playbackStatusChanged(
            AudioLoading(),
            const AudioPlaying(2001),
          ),
          isTrue,
        );
        expect(
          AudioState.playbackStatusChanged(
            const AudioPaused(2001),
            AudioIdle(),
          ),
          isFalse,
        );
      },
    );

    test('playbackOrSurahChanged skips same-surah ticks but catches surah/status changes', () {
      expect(
        AudioState.playbackOrSurahChanged(
          const AudioPlaying(2001),
          const AudioPlaying(2002),
        ),
        isFalse,
      );
      expect(
        AudioState.playbackOrSurahChanged(
          const AudioPaused(2001),
          const AudioPaused(2002),
        ),
        isFalse,
      );
      expect(
        AudioState.playbackOrSurahChanged(
          const AudioPlaying(1007),
          const AudioPlaying(2001),
        ),
        isTrue,
      );
      expect(
        AudioState.playbackOrSurahChanged(
          const AudioPlaying(2001),
          AudioLoading(),
        ),
        isTrue,
      );
      expect(
        AudioState.playbackOrSurahChanged(
          const AudioPlaying(2001),
          const AudioPaused(2001),
        ),
        isTrue,
      );
      expect(
        AudioState.playbackOrSurahChanged(const AudioPaused(2001), AudioIdle()),
        isTrue,
      );
    });
  });

  group('BookmarkState O(1) lookup and immutability', () {
    test('fromList preserves value equality and provides exact membership', () {
      final fromList = BookmarkState.fromList(const ['1:1', '2:255', '114:6']);
      const plain = BookmarkState(
        bookmarkedVerseKeys: ['1:1', '2:255', '114:6'],
      );

      expect(fromList, equals(plain));
      expect(fromList.isBookmarked('2:255'), isTrue);
      expect(fromList.isBookmarked('2:256'), isFalse);
      expect(
        () => fromList.bookmarkedVerseKeys.add('3:1'),
        throwsUnsupportedError,
      );
    });
  });

  group('CanvasOverlayGenerator bounded LRU cache & disposal', () {
    setUpAll(() async {
      await (FontLoader(
        'Amiri',
      )..addFont(rootBundle.load('assets/fonts/Amiri-Regular.ttf'))).load();
    });

    tearDown(CanvasOverlayGenerator.clearLayoutCache);

    test(
      'evicts oldest layouts at LRU cap and clears cleanly without throwing',
      () {
        CanvasOverlayGenerator.clearLayoutCache();

        const config = VideoProjectConfig(
          surahNumber: 2,
          startAyah: 1,
          endAyah: 1,
          reciterPath: 'Minshawy_Murattal_128kbps',
          reciterName: 'محمد صديق المنشاوي',
          aspectRatio: VideoAspectRatio.portrait9x16,
          textDisplayMode: VideoTextDisplayMode.staticFull,
          showTafsir: false,
          showEnglishTranslation: false,
        );

        const canvasSize = Size(540, 960);

        // Paint 215 distinct verse keys (> 200 LRU cap) to force evictions & disposals
        for (int i = 1; i <= 215; i++) {
          final verse = VerseModel(
            id: 2000 + i,
            verseNumber: i,
            verseKey: '2:$i',
            juzNumber: 1,
            textUthmani:
                'ذَٰلِكَ الْكِتَابُ لَا رَيْبَ فِيهِ هُدًى لِّلْمُتَّقِينَ $i',
            words: const [],
          );
          final recorder = ui.PictureRecorder();
          final canvas = Canvas(
            recorder,
            Rect.fromLTWH(0, 0, canvasSize.width, canvasSize.height),
          );
          CanvasOverlayGenerator.paintFrame(
            canvas,
            canvasSize,
            verse: verse,
            config: config,
            pageNumber: 2,
          );
          recorder.endRecording().dispose();
        }

        expect(
          CanvasOverlayGenerator.dynamicLayoutCacheSize,
          lessThanOrEqualTo(200),
        );
        expect(CanvasOverlayGenerator.dynamicLayoutCacheSize, greaterThan(0));

        // Clear and re-paint to verify disposed layouts are never reused
        CanvasOverlayGenerator.clearLayoutCache();
        expect(CanvasOverlayGenerator.dynamicLayoutCacheSize, equals(0));

        final recorder = ui.PictureRecorder();
        final canvas = Canvas(
          recorder,
          Rect.fromLTWH(0, 0, canvasSize.width, canvasSize.height),
        );
        CanvasOverlayGenerator.paintFrame(
          canvas,
          canvasSize,
          verse: VerseModel(
            id: 2001,
            verseNumber: 1,
            verseKey: '2:1',
            juzNumber: 1,
            textUthmani: 'الم',
            words: const [],
          ),
          config: config,
          pageNumber: 2,
        );
        recorder.endRecording().dispose();
        expect(CanvasOverlayGenerator.dynamicLayoutCacheSize, equals(1));
      },
    );
  });

  group('AudioVolumeCapsule horizontal scroll guard', () {
    testWidgets('ignores pure horizontal trackpad scroll (dy == 0)', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({'audio_app_volume': 0.5});
      final audioPrefs = await AudioPreferencesService.create();
      final cubit = AppVolumeCubit(audioPrefs: audioPrefs);
      addTearDown(cubit.close);

      await tester.pumpWidget(
        BlocProvider<AppVolumeCubit>.value(
          value: cubit,
          child: const MaterialApp(
            home: Scaffold(body: Center(child: AudioVolumeCapsule())),
          ),
        ),
      );

      final center = tester.getCenter(find.byType(AudioVolumeCapsule));
      // Pure horizontal scroll must NOT alter volume
      tester.binding.handlePointerEvent(
        PointerScrollEvent(position: center, scrollDelta: const Offset(40, 0)),
      );
      await tester.pump();
      expect(cubit.state.volume, closeTo(0.5, 0.001));

      // Vertical scroll up MUST increase volume by 0.05
      tester.binding.handlePointerEvent(
        PointerScrollEvent(position: center, scrollDelta: const Offset(0, -40)),
      );
      await tester.pump();
      expect(cubit.state.volume, closeTo(0.55, 0.001));
    });
  });
}
