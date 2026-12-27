import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/quran_metadata.dart';
import '../../../../core/constants/reciter_catalog.dart';
import '../../../quran_reader/data/models/verse_model.dart';
import '../../../quran_verse_card/presentation/widgets/shared/helpers/verse_card_text_utils.dart';
import '../../domain/entities/video_enums.dart';
import '../../domain/entities/video_project_config.dart';
import '../../domain/entities/word_timing_segment.dart';
import 'custom_image_service.dart';
import 'word_timing_service.dart';

class _CachedDynamicLayout {
  final TextPainter versePainter;
  final TextPainter? tafsirBadgePainter;
  final TextPainter? tafsirTextPainter;
  final TextPainter? translationBadgePainter;
  final TextPainter? translationTextPainter;
  final double tafsirBadgeHeight;
  final double translationBadgeHeight;
  final double sectionGap;
  final double totalContentHeight;

  const _CachedDynamicLayout({
    required this.versePainter,
    this.tafsirBadgePainter,
    this.tafsirTextPainter,
    this.translationBadgePainter,
    this.translationTextPainter,
    required this.tafsirBadgeHeight,
    required this.translationBadgeHeight,
    required this.sectionGap,
    required this.totalContentHeight,
  });

  double get verseHeight => versePainter.height;
  double get tafsirAndTranslationHeight =>
      (totalContentHeight - versePainter.height).clamp(0.0, totalContentHeight);

  void dispose() {
    versePainter.dispose();
    tafsirBadgePainter?.dispose();
    tafsirTextPainter?.dispose();
    translationBadgePainter?.dispose();
    translationTextPainter?.dispose();
  }
}

class VerseOverlayCropResult {
  final Uint8List bytes;
  final int cropY;
  final int cropHeight;

  const VerseOverlayCropResult({
    required this.bytes,
    required this.cropY,
    required this.cropHeight,
  });
}

class CanvasOverlayGenerator {
  const CanvasOverlayGenerator();

  static const int _maxDynamicLayoutCacheEntries = 200;
  static const int _maxScaleCacheEntries = 200;

  static final Map<String, _CachedDynamicLayout> _dynamicLayoutCache = {};
  static final Map<String, double> _lineFitScaleCache = {};
  static final Map<String, double> _wholeVerseProjectScaleCache = {};

  static int get dynamicLayoutCacheSize => _dynamicLayoutCache.length;

  static _CachedDynamicLayout? _getCachedDynamicLayout(String key) {
    final existing = _dynamicLayoutCache.remove(key);
    if (existing != null) {
      _dynamicLayoutCache[key] = existing;
    }
    return existing;
  }

  static void _putCachedDynamicLayout(String key, _CachedDynamicLayout layout) {
    final replaced = _dynamicLayoutCache.remove(key);
    if (replaced != null && !identical(replaced, layout)) {
      replaced.dispose();
    }
    while (_dynamicLayoutCache.length >= _maxDynamicLayoutCacheEntries) {
      final oldestKey = _dynamicLayoutCache.keys.first;
      _dynamicLayoutCache.remove(oldestKey)?.dispose();
    }
    _dynamicLayoutCache[key] = layout;
  }

  static double _getOrPutScaleCache(
    Map<String, double> cache,
    String key,
    double Function() compute,
  ) {
    final existing = cache.remove(key);
    if (existing != null) {
      cache[key] = existing;
      return existing;
    }
    final computed = compute();
    while (cache.length >= _maxScaleCacheEntries) {
      cache.remove(cache.keys.first);
    }
    cache[key] = computed;
    return computed;
  }

  static void clearLayoutCache() {
    for (final layout in _dynamicLayoutCache.values) {
      layout.dispose();
    }
    _dynamicLayoutCache.clear();
    _lineFitScaleCache.clear();
    _wholeVerseProjectScaleCache.clear();
  }

  /// Generates a full-resolution frame PNG for a single verse with customizable content opacity.
  Future<Uint8List?> generateVerseFramePng({
    required VerseModel verse,
    required VideoProjectConfig config,
    required int pageNumber,
    String? translationText,
    String? tafsirText,
    bool includeBackground = true,
    double contentOpacity = 1.0,
    int playbackPositionMs = 0,
    List<WordTimingSegment>? wordTimings,
    int? overrideLineIndex,
    List<VerseModel>? projectVerses,
  }) async {
    final int width = config.aspectRatio.getTargetWidth(config.videoQuality);
    final int height = config.aspectRatio.getTargetHeight(config.videoQuality);

    if (config.customImagePath != null && config.customImagePath!.isNotEmpty) {
      await CustomImageService.loadUiImage(config.customImagePath!);
      await CustomImageService.calculateImageLuminance(config.customImagePath!);
    }

    final recorder = ui.PictureRecorder();
    final canvas = Canvas(
      recorder,
      Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
    );

    paintFrame(
      canvas,
      Size(width.toDouble(), height.toDouble()),
      verse: verse,
      config: config,
      pageNumber: pageNumber,
      translationText: translationText,
      tafsirText: tafsirText,
      includeBackground: includeBackground,
      contentOpacity: contentOpacity,
      playbackPositionMs: playbackPositionMs,
      wordTimings: wordTimings,
      overrideLineIndex: overrideLineIndex,
      projectVerses: projectVerses,
    );

    final picture = recorder.endRecording();
    ui.Image? image;
    try {
      image = await picture.toImage(width, height);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      return byteData?.buffer.asUint8List();
    } finally {
      image?.dispose();
      picture.dispose();
    }
  }

  /// Generates the static background frame (background, luxury card, header badges, watermark).
  Future<Uint8List?> generateStaticBaseFramePng({
    required VideoProjectConfig config,
    VerseModel? verse,
    bool includeBackground = true,
    bool includeSurahBadge = true,
  }) async {
    final int width = config.aspectRatio.getTargetWidth(config.videoQuality);
    final int height = config.aspectRatio.getTargetHeight(config.videoQuality);

    if (config.customImagePath != null && config.customImagePath!.isNotEmpty) {
      await CustomImageService.loadUiImage(config.customImagePath!);
      await CustomImageService.calculateImageLuminance(config.customImagePath!);
    }

    final recorder = ui.PictureRecorder();
    final canvas = Canvas(
      recorder,
      Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
    );

    paintStaticDecoration(
      canvas,
      Size(width.toDouble(), height.toDouble()),
      config: config,
      verse: verse,
      includeBackground: includeBackground,
      includeSurahBadge: includeSurahBadge,
    );

    final picture = recorder.endRecording();
    ui.Image? image;
    try {
      image = await picture.toImage(width, height);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      return byteData?.buffer.asUint8List();
    } finally {
      image?.dispose();
      picture.dispose();
    }
  }

  /// Generates a transparent overlay PNG containing ONLY the Surah & Ayah badge.
  /// Used for multi-verse video exports so the badge updates instantly at Ayah
  /// boundaries without any fade/cross-dissolve animations, matching the preview.
  Future<Uint8List?> generateSurahBadgeOverlayPng({
    required VideoProjectConfig config,
    required VerseModel verse,
  }) async {
    if (!config.showSurahBadge) return null;
    final int width = config.aspectRatio.getTargetWidth(config.videoQuality);
    final int height = config.aspectRatio.getTargetHeight(config.videoQuality);

    final recorder = ui.PictureRecorder();
    final canvas = Canvas(
      recorder,
      Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
    );
    final baseScale = min(width, height).toDouble();

    _drawSurahBadge(
      canvas,
      width.toDouble(),
      height.toDouble(),
      config,
      verse,
      baseScale,
    );

    final picture = recorder.endRecording();
    ui.Image? image;
    try {
      image = await picture.toImage(width, height);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      return byteData?.buffer.asUint8List();
    } finally {
      image?.dispose();
      picture.dispose();
    }
  }

  /// Generates the transparent overlay PNG containing only the dynamic center content (Verse, Tafsir, Translation).
  Future<Uint8List?> generateVerseOverlayPng({
    required VerseModel verse,
    required VideoProjectConfig config,
    required int pageNumber,
    String? translationText,
    String? tafsirText,
    int playbackPositionMs = 0,
    List<WordTimingSegment>? wordTimings,
    int? overrideLineIndex,
    bool renderVerseText = true,
    bool renderTafsirAndTranslation = true,
    List<VerseModel>? projectVerses,
  }) async {
    final int width = config.aspectRatio.getTargetWidth(config.videoQuality);
    final int height = config.aspectRatio.getTargetHeight(config.videoQuality);

    final recorder = ui.PictureRecorder();
    final canvas = Canvas(
      recorder,
      Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
    );

    paintDynamicContent(
      canvas,
      Size(width.toDouble(), height.toDouble()),
      verse: verse,
      config: config,
      pageNumber: pageNumber,
      translationText: translationText,
      tafsirText: tafsirText,
      playbackPositionMs: playbackPositionMs,
      wordTimings: wordTimings,
      overrideLineIndex: overrideLineIndex,
      renderVerseText: renderVerseText,
      renderTafsirAndTranslation: renderTafsirAndTranslation,
      projectVerses: projectVerses,
    );

    final picture = recorder.endRecording();
    ui.Image? image;
    try {
      image = await picture.toImage(width, height);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      return byteData?.buffer.asUint8List();
    } finally {
      image?.dispose();
      picture.dispose();
    }
  }

  /// Builds a deterministic, shared cache key for dynamic layout measurements
  /// so bounds computation and canvas rendering are guaranteed to hit the exact same cache entry.
  static String buildDynamicLayoutCacheKey({
    required VerseModel verse,
    required VideoProjectConfig config,
    required bool hasTafsir,
    required bool hasTranslation,
    required int? effectiveLineIndex,
    required double width,
    required double height,
  }) {
    return '${verse.verseKey}_${verse.words.length}_${verse.textUthmani.length}_${verse.textUthmani.hashCode}_'
        '${config.surahNumber}:${config.startAyah}-${config.endAyah}_'
        '${config.themePreset.id}_${config.aspectRatio.name}_'
        '${config.backgroundType.name}_${config.textDisplayMode.name}_${config.languageCode}_'
        '${hasTafsir}_${hasTranslation}_${config.showCardFrame}_${config.showSurahBadge}_'
        '${config.customImagePath ?? "no_img"}_${config.customVideoPath ?? "no_vid"}_'
        '${config.backgroundDimming}_${effectiveLineIndex ?? -1}_${width.round()}_${height.round()}';
  }

  /// Generates an ultra-lightweight cropped transparent overlay PNG
  /// containing only the active text area, reducing payload size by over 90%.
  Future<VerseOverlayCropResult?> generateVerseOverlayCrop({
    required VerseModel verse,
    required VideoProjectConfig config,
    required int pageNumber,
    String? translationText,
    String? tafsirText,
    int playbackPositionMs = 0,
    List<WordTimingSegment>? wordTimings,
    int? overrideLineIndex,
    bool renderVerseText = true,
    bool renderTafsirAndTranslation = true,
    List<VerseModel>? projectVerses,
  }) async {
    final int width = config.aspectRatio.getTargetWidth(config.videoQuality);
    final int height = config.aspectRatio.getTargetHeight(config.videoQuality);

    final bounds = computeDynamicContentBounds(
      Size(width.toDouble(), height.toDouble()),
      verse: verse,
      config: config,
      pageNumber: pageNumber,
      translationText: translationText,
      tafsirText: tafsirText,
      overrideLineIndex: overrideLineIndex,
      renderVerseText: renderVerseText,
      renderTafsirAndTranslation: renderTafsirAndTranslation,
      projectVerses: projectVerses,
    );

    final int cropY = max(0, (bounds.top - 16).floor());
    final int cropHeight = min(height - cropY, (bounds.height + 32).ceil());

    if (cropHeight <= 0) return null;

    final cropRecorder = ui.PictureRecorder();
    final cropCanvas = Canvas(
      cropRecorder,
      Rect.fromLTWH(0, 0, width.toDouble(), cropHeight.toDouble()),
    );
    cropCanvas.translate(0, -cropY.toDouble());

    paintDynamicContent(
      cropCanvas,
      Size(width.toDouble(), height.toDouble()),
      verse: verse,
      config: config,
      pageNumber: pageNumber,
      translationText: translationText,
      tafsirText: tafsirText,
      playbackPositionMs: playbackPositionMs,
      wordTimings: wordTimings,
      overrideLineIndex: overrideLineIndex,
      renderVerseText: renderVerseText,
      renderTafsirAndTranslation: renderTafsirAndTranslation,
      projectVerses: projectVerses,
    );

    final picture = cropRecorder.endRecording();
    ui.Image? image;
    try {
      image = await picture.toImage(width, cropHeight);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      final bytes = byteData?.buffer.asUint8List();

      if (bytes == null) return null;

      return VerseOverlayCropResult(
        bytes: bytes,
        cropY: cropY,
        cropHeight: cropHeight,
      );
    } finally {
      image?.dispose();
      picture.dispose();
    }
  }

  /// Computes the exact vertical bounds of the dynamic center content.
  static Rect computeDynamicContentBounds(
    Size size, {
    required VerseModel verse,
    required VideoProjectConfig config,
    required int pageNumber,
    String? translationText,
    String? tafsirText,
    int? overrideLineIndex,
    bool renderVerseText = true,
    bool renderTafsirAndTranslation = true,
    List<VerseModel>? projectVerses,
  }) {
    final width = size.width;
    final height = size.height;

    final double topLimit;
    final double bottomLimit;
    if (config.showSurahBadge && config.showReciterName) {
      if (config.aspectRatio == VideoAspectRatio.landscape16x9) {
        topLimit = height * 0.22;
        bottomLimit = height * 0.78;
      } else if (config.aspectRatio == VideoAspectRatio.square1x1) {
        topLimit = height * 0.20;
        bottomLimit = height * 0.80;
      } else {
        topLimit = height * 0.29;
        bottomLimit = height * 0.71;
      }
    } else if (config.showSurahBadge || config.showReciterName) {
      if (config.aspectRatio == VideoAspectRatio.landscape16x9) {
        topLimit = height * 0.16;
        bottomLimit = height * 0.84;
      } else if (config.aspectRatio == VideoAspectRatio.square1x1) {
        topLimit = height * 0.15;
        bottomLimit = height * 0.85;
      } else {
        if (config.showReciterName) {
          topLimit = height * 0.29;
          bottomLimit = height * 0.71;
        } else {
          topLimit = height * 0.25;
          bottomLimit = height * 0.75;
        }
      }
    } else {
      if (config.aspectRatio == VideoAspectRatio.landscape16x9) {
        topLimit = height * 0.11;
        bottomLimit = height * 0.87;
      } else if (config.aspectRatio == VideoAspectRatio.square1x1) {
        topLimit = height * 0.10;
        bottomLimit = height * 0.87;
      } else {
        topLimit = height * 0.20;
        bottomLimit = height * 0.80;
      }
    }

    final double availableHeight = (bottomLimit - topLimit).clamp(
      100.0,
      height,
    );
    final hasTafsir =
        (config.showTafsir &&
        (tafsirText ?? verse.tafsir) != null &&
        (tafsirText ?? verse.tafsir)!.isNotEmpty);
    final hasTranslation =
        (config.showEnglishTranslation &&
        (translationText ?? verse.translation) != null &&
        (translationText ?? verse.translation)!.isNotEmpty);

    final cacheKey = buildDynamicLayoutCacheKey(
      verse: verse,
      config: config,
      hasTafsir: hasTafsir,
      hasTranslation: hasTranslation,
      effectiveLineIndex: overrideLineIndex,
      width: width,
      height: height,
    );

    var cached = _getCachedDynamicLayout(cacheKey);
    if (cached == null) {
      final dryRecorder = ui.PictureRecorder();
      paintDynamicContent(
        Canvas(dryRecorder, Rect.fromLTWH(0, 0, width, height)),
        size,
        verse: verse,
        config: config,
        pageNumber: pageNumber,
        translationText: translationText,
        tafsirText: tafsirText,
        overrideLineIndex: overrideLineIndex,
        projectVerses: projectVerses,
      );
      dryRecorder.endRecording().dispose();
      cached = _getCachedDynamicLayout(cacheKey);
    }

    final double totalContentHeight =
        cached?.totalContentHeight ?? (height * 0.35);
    final double startY =
        topLimit + ((availableHeight - totalContentHeight) / 2);

    if (renderVerseText && !renderTafsirAndTranslation) {
      final double verseH = cached?.verseHeight ?? (totalContentHeight * 0.5);
      return Rect.fromLTWH(0, startY, width, verseH);
    } else if (!renderVerseText && renderTafsirAndTranslation) {
      final double verseH = cached?.verseHeight ?? 0.0;
      final double tafsirTransH =
          cached?.tafsirAndTranslationHeight ?? (totalContentHeight * 0.5);
      return Rect.fromLTWH(0, startY + verseH, width, tafsirTransH);
    } else {
      return Rect.fromLTWH(0, startY, width, totalContentHeight);
    }
  }

  /// Computes ONE uniform fit scale shared across lines: each segment is measured at the base
  /// size and the scale required by the WIDEST segment across all verses is applied to all of
  /// them — guaranteeing font size never jumps across lines or ayahs in the video clip.
  static double _uniformLineFitScale({
    required VerseModel verse,
    List<VerseModel>? projectVerses,
    required int pageNumber,
    required List<LineTimingSegment> lineSegments,
    required double maxContentWidth,
    required double baseSize,
  }) {
    final versesToMeasure = (projectVerses != null && projectVerses.isNotEmpty)
        ? projectVerses
        : [verse];

    double worstScale = 1.0;

    for (final v in versesToMeasure) {
      List<LineTimingSegment> segments;
      if (v.verseKey == verse.verseKey && lineSegments.isNotEmpty) {
        segments = lineSegments;
      } else if (v.words.isNotEmpty) {
        segments = WordTimingService.groupIntoLineSegments(
          verse: v,
          wordTimings: const [],
        );
      } else {
        segments = const [];
      }

      if (segments.isEmpty) {
        final text = v.textUthmani;
        if (text.isEmpty) continue;
        final span = TextSpan(
          text: '\uFD5F $text \uFD5E',
          style: const TextStyle(
            fontFamily: 'KFGQPC HAFS Uthmanic Script Regular',
            height: 1.95,
          ),
        );
        int lineCountAt(double size) {
          final tp = TextPainter(
            text: TextSpan(
              style: TextStyle(fontSize: size, height: 1.95),
              children: [span],
            ),
            textDirection: TextDirection.rtl,
            textAlign: TextAlign.center,
          );
          try {
            tp.layout(maxWidth: maxContentWidth);
            return tp.computeLineMetrics().length;
          } finally {
            tp.dispose();
          }
        }

        if (lineCountAt(baseSize) > 1) {
          double tryScale = 0.94;
          double segScale = 0.45;
          while (tryScale >= 0.45) {
            if (lineCountAt(baseSize * tryScale) <= 1) {
              segScale = tryScale;
              break;
            }
            tryScale -= 0.04;
          }
          if (segScale < worstScale) worstScale = segScale;
        }
        continue;
      }

      for (final segment in segments) {
        final children = <InlineSpan>[
          const TextSpan(
            text: '\uFD5F',
            style: TextStyle(fontFamily: 'KFGQPC HAFS Uthmanic Script Regular'),
          ),
        ];
        final endIdx = min(segment.endWordIndex, v.words.length - 1);
        for (int i = segment.startWordIndex; i <= endIdx; i++) {
          final w = v.words[i];
          final pageNum = w.pageNumber > 0 ? w.pageNumber : pageNumber;
          final font = 'QCF_P${pageNum.toString().padLeft(3, '0')}';
          final text = w.codeV2.isNotEmpty
              ? w.codeV2
              : (w.code.isNotEmpty ? w.code : w.textUthmani);
          children.add(const TextSpan(text: ' '));
          children.add(
            TextSpan(
              text: text,
              style: TextStyle(fontFamily: font),
            ),
          );
        }
        children.add(const TextSpan(text: ' '));
        children.add(
          const TextSpan(
            text: '\uFD5E',
            style: TextStyle(fontFamily: 'KFGQPC HAFS Uthmanic Script Regular'),
          ),
        );

        int lineCountAt(double size) {
          final tp = TextPainter(
            text: TextSpan(
              style: TextStyle(fontSize: size, height: 1.95),
              children: children,
            ),
            textDirection: TextDirection.rtl,
            textAlign: TextAlign.center,
          );
          try {
            tp.layout(maxWidth: maxContentWidth);
            return tp.computeLineMetrics().length;
          } finally {
            tp.dispose();
          }
        }

        double segScale = 1.0;
        if (lineCountAt(baseSize) > 1) {
          double tryScale = 0.94;
          segScale = 0.45;
          while (tryScale >= 0.45) {
            if (lineCountAt(baseSize * tryScale) <= 1) {
              segScale = tryScale;
              break;
            }
            tryScale -= 0.04;
          }
        }
        if (segScale < worstScale) worstScale = segScale;
      }
    }
    return worstScale;
  }

  /// Computes a project-level uniform vertical scale multiplier for staticFull (Whole Verse) mode
  /// so that all verses in the project share the exact same font size.
  static double _getProjectWholeVerseScale({
    required List<VerseModel> projectVerses,
    required VideoProjectConfig config,
    required double width,
    required double height,
    required double baseScale,
    required double maxContentWidth,
    required double availableHeight,
    required double baseVerseSize,
    required double lengthScale,
    required double optionsScale,
    required double lineHeight,
    required ({Color primaryTextColor, Color secondaryTextColor}) textColors,
  }) {
    final bool hasTafsir = config.showTafsir;
    final bool hasTranslation = config.showEnglishTranslation;
    final projectFitKey =
        '${config.surahNumber}:${config.startAyah}-${config.endAyah}_${config.aspectRatio.name}_${config.textDisplayMode.name}_${config.themePreset.id}_${hasTafsir ? 1 : 0}_${hasTranslation ? 1 : 0}_${width.round()}x${height.round()}';

    return _getOrPutScaleCache(_wholeVerseProjectScaleCache, projectFitKey, () {
      double minScale = 1.0;
      for (final v in projectVerses) {
        final vHasTafsir =
            hasTafsir && (v.tafsir != null && v.tafsir!.isNotEmpty);
        final vHasTranslation =
            hasTranslation &&
            (v.translation != null && v.translation!.isNotEmpty);

        double testScale = 1.0;
        double computeTotalH(double s) {
          final effectiveVSize = baseVerseSize * lengthScale * optionsScale * s;
          final effectiveTSize = (baseScale * 0.033) * optionsScale * s;
          final effectiveTrSize = (baseScale * 0.022) * optionsScale * s;

          final displayText = '﴿ ${v.textUthmani} ﴾';
          double tot;
          final vp = TextPainter(
            text: TextSpan(
              text: displayText,
              style: TextStyle(
                fontSize: effectiveVSize,
                height: lineHeight,
                fontFamily: 'Amiri',
                color: textColors.primaryTextColor,
              ),
            ),
            textDirection: TextDirection.rtl,
            textAlign: TextAlign.center,
          );
          try {
            vp.layout(maxWidth: maxContentWidth);
            tot = vp.height;
          } finally {
            vp.dispose();
          }

          final gap = config.aspectRatio == VideoAspectRatio.landscape16x9
              ? height * 0.018
              : (config.aspectRatio == VideoAspectRatio.square1x1
                    ? height * 0.022
                    : height * 0.026);

          if (vHasTafsir) {
            final tp = TextPainter(
              text: TextSpan(
                text: v.tafsir!.trim(),
                style: TextStyle(
                  fontSize: effectiveTSize,
                  height: 1.55,
                  fontFamily: 'Amiri',
                  color: textColors.secondaryTextColor,
                ),
              ),
              textDirection: TextDirection.rtl,
              textAlign: TextAlign.center,
            );
            try {
              tp.layout(maxWidth: maxContentWidth);
              tot += gap + tp.height + (height * 0.020);
            } finally {
              tp.dispose();
            }
          }

          if (vHasTranslation) {
            final trp = TextPainter(
              text: TextSpan(
                text: v.translation!.trim(),
                style: TextStyle(
                  fontSize: effectiveTrSize,
                  height: 1.40,
                  fontStyle: FontStyle.italic,
                  color: textColors.secondaryTextColor,
                ),
              ),
              textDirection: TextDirection.ltr,
              textAlign: TextAlign.center,
            );
            try {
              trp.layout(maxWidth: maxContentWidth);
              tot += gap + trp.height;
            } finally {
              trp.dispose();
            }
          }

          return tot;
        }

        while (computeTotalH(testScale) > availableHeight && testScale > 0.40) {
          testScale -= 0.04;
        }
        if (testScale < minScale) {
          minScale = testScale;
        }
      }
      return minScale;
    });
  }

  /// Single Source of Truth: Paints the exact video frame on any canvas at any resolution.
  static void paintFrame(
    Canvas canvas,
    Size size, {
    required VerseModel verse,
    required VideoProjectConfig config,
    required int pageNumber,
    String? translationText,
    String? tafsirText,
    bool includeBackground = true,
    double contentOpacity = 1.0,
    int playbackPositionMs = 0,
    List<WordTimingSegment>? wordTimings,
    int? overrideLineIndex,
    List<VerseModel>? projectVerses,
  }) {
    paintStaticDecoration(
      canvas,
      size,
      config: config,
      verse: verse,
      includeBackground: includeBackground,
    );

    paintDynamicContent(
      canvas,
      size,
      verse: verse,
      config: config,
      pageNumber: pageNumber,
      translationText: translationText,
      tafsirText: tafsirText,
      contentOpacity: contentOpacity,
      playbackPositionMs: playbackPositionMs,
      wordTimings: wordTimings,
      overrideLineIndex: overrideLineIndex,
      projectVerses: projectVerses,
    );
  }

  /// Paints the static background, card frame, header badges (Surah & Reciter), and footer branding.
  static void paintStaticDecoration(
    Canvas canvas,
    Size size, {
    required VideoProjectConfig config,
    VerseModel? verse,
    bool includeBackground = true,
    bool includeSurahBadge = true,
  }) {
    final width = size.width;
    final height = size.height;
    final baseScale = min(width, height);

    if (includeBackground) {
      _drawBackground(canvas, width, height, config, baseScale);
    } else {
      _drawCardFrameAndOrnaments(canvas, width, height, config, baseScale);
    }

    if (includeSurahBadge) {
      _drawSurahBadge(canvas, width, height, config, verse, baseScale);
    }
    _drawReciterBadge(canvas, width, height, config, baseScale);
    _drawFooterBrand(canvas, width, height, config, baseScale);
  }

  /// Paints ONLY the dynamic center content (Verse text, Tafsir, Translation) for clean fade in / fade out.
  static void paintDynamicContent(
    Canvas canvas,
    Size size, {
    required VerseModel verse,
    required VideoProjectConfig config,
    required int pageNumber,
    String? translationText,
    String? tafsirText,
    double contentOpacity = 1.0,
    int playbackPositionMs = 0,
    int? totalDurationMs,
    bool isPlaying = false,
    List<WordTimingSegment>? wordTimings,
    int? overrideLineIndex,
    bool renderVerseText = true,
    bool renderTafsirAndTranslation = true,
    List<VerseModel>? projectVerses,
  }) {
    if (contentOpacity <= 0.0) return;

    final width = size.width;
    final height = size.height;
    final baseScale = min(width, height);

    final effectiveTafsir =
        (config.showTafsir &&
            (tafsirText ?? verse.tafsir) != null &&
            (tafsirText ?? verse.tafsir)!.isNotEmpty)
        ? (tafsirText ?? verse.tafsir)
        : null;

    final effectiveTranslation =
        (config.showEnglishTranslation &&
            (translationText ?? verse.translation) != null &&
            (translationText ?? verse.translation)!.isNotEmpty)
        ? (translationText ?? verse.translation)
        : null;

    if (contentOpacity < 1.0) {
      canvas.saveLayer(
        Rect.fromLTWH(0, 0, width, height),
        Paint()
          ..color = Color.fromRGBO(
            255,
            255,
            255,
            contentOpacity.clamp(0.0, 1.0),
          ),
      );
    }

    _drawCenterContent(
      canvas,
      width,
      height,
      config,
      verse,
      pageNumber,
      effectiveTafsir,
      effectiveTranslation,
      baseScale,
      playbackPositionMs: playbackPositionMs,
      totalDurationMs: totalDurationMs,
      isPlaying: isPlaying,
      wordTimings: wordTimings,
      overrideLineIndex: overrideLineIndex,
      renderVerseText: renderVerseText,
      renderTafsirAndTranslation: renderTafsirAndTranslation,
      projectVerses: projectVerses,
    );

    if (contentOpacity < 1.0) {
      canvas.restore();
    }
  }

  static void _drawBackground(
    Canvas canvas,
    double width,
    double height,
    VideoProjectConfig config,
    double baseScale,
  ) {
    final theme = config.themePreset;
    final rect = Rect.fromLTWH(0, 0, width, height);

    final hasCustomImage = config.hasCustomImage;

    if (hasCustomImage) {
      final uiImage = CustomImageService.getCachedUiImage(
        config.customImagePath!,
      );
      if (uiImage != null) {
        _paintImageCover(canvas, rect, uiImage);
      } else {
        final paint = Paint()
          ..shader = ui.Gradient.linear(
            Offset(width / 2, 0),
            Offset(width / 2, height),
            theme.gradientColors,
          );
        canvas.drawRect(rect, paint);
      }

      // Draw Dimming Layer
      if (config.backgroundDimming > 0.0) {
        final dimmingPaint = Paint()
          ..color = Colors.black.withValues(alpha: config.backgroundDimming);
        canvas.drawRect(rect, dimmingPaint);
      }
    } else if (config.backgroundType == VideoBackgroundType.solid) {
      final paint = Paint()..color = theme.gradientColors.first;
      canvas.drawRect(rect, paint);
    } else {
      final paint = Paint()
        ..shader = ui.Gradient.linear(
          Offset(width / 2, 0),
          Offset(width / 2, height),
          theme.gradientColors,
        );
      canvas.drawRect(rect, paint);
    }

    _drawCardFrameAndOrnaments(canvas, width, height, config, baseScale);
  }

  /// Resolves whether the background is light or dark (based on custom image or video dimming).
  static bool _isLightBackground(VideoProjectConfig config) {
    if (config.hasCustomImage) {
      final rawLuminance = CustomImageService.getCachedLuminance(
        config.customImagePath!,
      );
      final effectiveLuminance =
          rawLuminance * (1.0 - config.backgroundDimming);
      return effectiveLuminance > 0.55;
    }

    if (config.hasCustomVideo) {
      const baseLuminance = 0.5;
      final effectiveLuminance =
          baseLuminance * (1.0 - config.backgroundDimming);
      return effectiveLuminance > 0.55;
    }

    return false;
  }

  /// Resolves whether custom media (image or video) is active.
  static bool _hasCustomMedia(VideoProjectConfig config) {
    return config.hasCustomMedia;
  }

  /// Resolves the accent / ornament / brand color.
  /// When frameless custom media is active, it strictly adheres to pure white or dark based on luminance,
  /// completely detached from the theme preset.
  static Color _resolveAccentColor(VideoProjectConfig config) {
    final hasMedia = _hasCustomMedia(config);
    final isFrameless = hasMedia && !config.showCardFrame;
    if (isFrameless) {
      final isLight = _isLightBackground(config);
      return isLight ? const Color(0xFF111418) : const Color(0xFFFFFFFF);
    }
    return config.themePreset.accentColor;
  }

  static void _drawCardFrameAndOrnaments(
    Canvas canvas,
    double width,
    double height,
    VideoProjectConfig config,
    double baseScale,
  ) {
    final theme = config.themePreset;
    final hasCustomMedia = _hasCustomMedia(config);

    // Optional Card Container Box & Border
    if (config.showCardFrame) {
      // Card geometry tuned to the POST-CROP visible area on 9:16: tall phone
      // screens (19.5:9 / 20:9) cover-crop the outer ~10% of each side, and
      // platform UI covers the top ~220px and bottom ~470px of a 1080x1920
      // frame — so the card must live fully inside the always-visible zone
      // to keep reading as a complete framed design after upload.
      final bool isPortraitRatio =
          config.aspectRatio == VideoAspectRatio.portrait9x16;
      final double cardMarginH =
          config.aspectRatio == VideoAspectRatio.landscape16x9
          ? width * 0.08
          : (isPortraitRatio ? width * 0.115 : width * 0.05);
      final double cardMarginTop = isPortraitRatio
          ? height * 0.122
          : height * 0.05;
      final double cardMarginBottom = isPortraitRatio
          ? height * 0.13
          : height * 0.05;

      final cardRect = RRect.fromRectAndRadius(
        Rect.fromLTWH(
          cardMarginH,
          cardMarginTop,
          width - (cardMarginH * 2),
          height - cardMarginTop - cardMarginBottom,
        ),
        Radius.circular(baseScale * 0.04),
      );

      final Color cardBgColor;
      final Color cardBorderColor;

      if (hasCustomMedia) {
        cardBgColor = const Color(0xFF0B0F14).withValues(alpha: 0.45);
        cardBorderColor = theme.accentColor.withValues(alpha: 0.50);
      } else {
        cardBgColor = theme.cardBackgroundColor;
        cardBorderColor = theme.borderColor;
      }

      final cardBgPaint = Paint()..color = cardBgColor;
      final cardBorderPaint = Paint()
        ..color = cardBorderColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = baseScale * 0.004;

      canvas.drawRRect(cardRect, cardBgPaint);
      canvas.drawRRect(cardRect, cardBorderPaint);
    }

    // Decorative Top Ornament (100% Matching VerseCard Star & Lines Header)
    final double cardMarginV =
        config.aspectRatio == VideoAspectRatio.portrait9x16
        ? height * 0.122
        : height * 0.05;
    final double ornamentCenterY =
        config.aspectRatio == VideoAspectRatio.landscape16x9
        ? cardMarginV + (height * 0.038)
        : (config.aspectRatio == VideoAspectRatio.square1x1
              ? cardMarginV + (height * 0.038)
              : cardMarginV + (height * 0.042));

    final Color ornamentColor = _resolveAccentColor(config);

    final linePaint = Paint()
      ..color = ornamentColor.withValues(alpha: 0.45)
      ..strokeWidth = baseScale * 0.002;

    final lineLength = baseScale * 0.12;
    final space = baseScale * 0.032;
    canvas.drawLine(
      Offset((width / 2) - lineLength - space, ornamentCenterY),
      Offset((width / 2) - space, ornamentCenterY),
      linePaint,
    );
    canvas.drawLine(
      Offset((width / 2) + space, ornamentCenterY),
      Offset((width / 2) + lineLength + space, ornamentCenterY),
      linePaint,
    );

    // Draw Center Rounded Star Icon (Matching VerseCard Image Header)
    final starSize = baseScale * 0.026;
    final starPainter = TextPainter(
      text: TextSpan(
        text: String.fromCharCode(Icons.star_rate_rounded.codePoint),
        style: TextStyle(
          fontSize: starSize,
          fontFamily: Icons.star_rate_rounded.fontFamily,
          package: Icons.star_rate_rounded.fontPackage,
          color: ornamentColor.withValues(alpha: 0.90),
        ),
      ),
      textDirection: TextDirection.ltr,
    );
    try {
      starPainter.layout();
      starPainter.paint(
        canvas,
        Offset(
          (width - starPainter.width) / 2,
          ornamentCenterY - (starPainter.height / 2),
        ),
      );
    } finally {
      starPainter.dispose();
    }
  }

  static void _drawSurahBadge(
    Canvas canvas,
    double width,
    double height,
    VideoProjectConfig config,
    VerseModel? verse,
    double baseScale,
  ) {
    if (!config.showSurahBadge) return;

    final theme = config.themePreset;
    final isEn = config.isEnglish;
    final isId = config.isIndonesian;
    final langCode = config.languageCode;
    final surahName = QuranMetadata.getSurahNameForLocale(
      langCode,
      config.surahNumber,
    );

    final double cardMarginV =
        config.aspectRatio == VideoAspectRatio.portrait9x16
        ? height * 0.122
        : height * 0.05;
    final double surahCenterY =
        config.aspectRatio == VideoAspectRatio.landscape16x9
        ? cardMarginV + (height * 0.105)
        : (config.aspectRatio == VideoAspectRatio.square1x1
              ? cardMarginV + (height * 0.100)
              : cardMarginV + (height * 0.088));

    final bool hasCustomMedia = _hasCustomMedia(config);
    final bool isFramelessCustom = hasCustomMedia && !config.showCardFrame;
    final Color badgeAccentColor = _resolveAccentColor(config);

    final ayahNum = verse?.verseNumber ?? config.startAyah;
    final String surahText;
    if (isId) {
      surahText = 'Surah $surahName • Ayat $ayahNum';
    } else if (isEn) {
      surahText = 'Surah $surahName • Ayah $ayahNum';
    } else {
      final arabicAyahNum = VerseCardTextUtils.toArabicDigits(ayahNum);
      surahText = 'سورة $surahName • الآية $arabicAyahNum';
    }

    final textPainter = TextPainter(
      text: TextSpan(
        text: surahText,
        style: TextStyle(
          color: isFramelessCustom ? badgeAccentColor : theme.accentColor,
          fontSize: baseScale * 0.026,
          fontWeight: FontWeight.w600,
          fontFamily: (isEn || isId) ? null : 'Amiri',
        ),
      ),
      textDirection: (isEn || isId) ? TextDirection.ltr : TextDirection.rtl,
      textAlign: TextAlign.center,
    );
    try {
      textPainter.layout();

      // Proportions matching VerseCard generator (generous padding & rounded pill border)
      final badgeW = textPainter.width + (baseScale * 0.08);
      final badgeH = textPainter.height + (baseScale * 0.024);
      final badgeRect = RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(width / 2, surahCenterY),
          width: badgeW,
          height: badgeH,
        ),
        Radius.circular(badgeH / 2),
      );

      final badgePaint = Paint()
        ..color = isFramelessCustom
            ? badgeAccentColor.withValues(alpha: 0.16)
            : theme.accentColor.withValues(alpha: 0.15);
      final borderPaint = Paint()
        ..color = isFramelessCustom
            ? badgeAccentColor.withValues(alpha: 0.45)
            : theme.accentColor.withValues(alpha: 0.40)
        ..style = PaintingStyle.stroke
        ..strokeWidth = baseScale * 0.002;

      canvas.drawRRect(badgeRect, badgePaint);
      canvas.drawRRect(badgeRect, borderPaint);

      textPainter.paint(
        canvas,
        Offset(
          (width - textPainter.width) / 2,
          surahCenterY - (textPainter.height / 2),
        ),
      );
    } finally {
      textPainter.dispose();
    }
  }

  static void _drawReciterBadge(
    Canvas canvas,
    double width,
    double height,
    VideoProjectConfig config,
    double baseScale,
  ) {
    if (!config.showReciterName) return;

    final isEn = config.isEnglish;
    final isId = config.isIndonesian;
    final langCode = config.languageCode;
    final reciterName = ReciterCatalog.localizeForLocale(
      langCode,
      config.reciterName,
    );

    final double cardMarginV =
        config.aspectRatio == VideoAspectRatio.portrait9x16
        ? height * 0.122
        : height * 0.05;
    final double reciterCenterY =
        config.aspectRatio == VideoAspectRatio.landscape16x9
        ? cardMarginV + (height * 0.165)
        : (config.aspectRatio == VideoAspectRatio.square1x1
              ? cardMarginV + (height * 0.160)
              : cardMarginV + (height * 0.138));

    final textColors = _resolveTextColors(config);
    final reciterText = isId
        ? 'Qari: $reciterName'
        : (isEn ? 'Recited by: $reciterName' : 'بصوت القارئ: $reciterName');
    final textPainter = TextPainter(
      text: TextSpan(
        text: reciterText,
        style: TextStyle(
          color: textColors.secondaryTextColor,
          fontSize: baseScale * 0.023,
          fontWeight: FontWeight.w600,
          fontFamily: (isEn || isId) ? null : 'Amiri',
        ),
      ),
      textDirection: (isEn || isId) ? TextDirection.ltr : TextDirection.rtl,
      textAlign: TextAlign.center,
    );
    try {
      textPainter.layout(maxWidth: width * 0.85);
      textPainter.paint(
        canvas,
        Offset(
          (width - textPainter.width) / 2,
          reciterCenterY - (textPainter.height / 2),
        ),
      );
    } finally {
      textPainter.dispose();
    }
  }

  static void _drawCenterContent(
    Canvas canvas,
    double width,
    double height,
    VideoProjectConfig config,
    VerseModel verse,
    int pageNumber,
    String? tafsir,
    String? translation,
    double baseScale, {
    int playbackPositionMs = 0,
    int? totalDurationMs,
    bool isPlaying = false,
    List<WordTimingSegment>? wordTimings,
    int? overrideLineIndex,
    bool renderVerseText = true,
    bool renderTafsirAndTranslation = true,
    List<VerseModel>? projectVerses,
  }) {
    final theme = config.themePreset;
    final textColors = _resolveTextColors(config);
    final bool hasCustomMedia = _hasCustomMedia(config);
    final bool isFramelessCustom = hasCustomMedia && !config.showCardFrame;
    final Color badgeAccentColor = _resolveAccentColor(config);
    final bool isEn = config.isEnglish;
    final bool isId = config.isIndonesian;

    final timings = wordTimings ?? const <WordTimingSegment>[];

    // Vertical limits tuned to the worst-case 9:16 platform safe zone
    // (TikTok / Shorts / Reels top bar, right rail, and bottom caption tray),
    // so exported content is never covered or clipped on any platform.
    final double topLimit;
    final double bottomLimit;
    if (config.showSurahBadge && config.showReciterName) {
      if (config.aspectRatio == VideoAspectRatio.landscape16x9) {
        topLimit = height * 0.22;
        bottomLimit = height * 0.78;
      } else if (config.aspectRatio == VideoAspectRatio.square1x1) {
        topLimit = height * 0.20;
        bottomLimit = height * 0.80;
      } else {
        // 9:16 worst-case platform safe zone (1080x1920):
        // top UI bar ends ~220px (Shorts), bottom tray starts ~1470px (Shorts/Reels)
        // 9:16: zone symmetric around 0.50H — verse sits at the exact screen center
        topLimit = height * 0.29;
        bottomLimit = height * 0.71;
      }
    } else if (config.showSurahBadge || config.showReciterName) {
      if (config.aspectRatio == VideoAspectRatio.landscape16x9) {
        topLimit = height * 0.16;
        bottomLimit = height * 0.84;
      } else if (config.aspectRatio == VideoAspectRatio.square1x1) {
        topLimit = height * 0.15;
        bottomLimit = height * 0.85;
      } else {
        // 9:16: reciter badge sits lower than surah badge — clear whichever shows
        // 9:16: both variants symmetric around 0.50H — exact screen center
        if (config.showReciterName) {
          topLimit = height * 0.29;
          bottomLimit = height * 0.71;
        } else {
          topLimit = height * 0.25;
          bottomLimit = height * 0.75;
        }
      }
    } else {
      if (config.aspectRatio == VideoAspectRatio.landscape16x9) {
        topLimit = height * 0.11;
        bottomLimit = height * 0.87;
      } else if (config.aspectRatio == VideoAspectRatio.square1x1) {
        topLimit = height * 0.10;
        bottomLimit = height * 0.87;
      } else {
        // 9:16: stay below the top ornament (bottom edge ~0.127H)
        // 9:16: zone symmetric around 0.50H — verse sits at the exact screen center
        topLimit = height * 0.20;
        bottomLimit = height * 0.80;
      }
    }

    final double availableHeight = (bottomLimit - topLimit).clamp(
      100.0,
      height,
    );
    // TikTok/Shorts side UI (like/comment/share rail) starts ~0.85W on 9:16.
    // Centered text with width w has its edges at (1+w)/2, so 0.66W keeps the
    // tips at 0.83W — clear of the platform overlay. The fit loops and wrap
    // below enforce this limit, shrinking/re-wrapping wide lines as needed.
    final double maxContentWidth =
        config.aspectRatio == VideoAspectRatio.landscape16x9
        ? width * 0.68
        : (config.aspectRatio == VideoAspectRatio.square1x1
              ? width * 0.72
              : width * 0.66);

    final isLineByLine =
        config.textDisplayMode == VideoTextDisplayMode.lineByLine;
    final bool hasProjectScope =
        projectVerses != null && projectVerses.isNotEmpty;

    // 1. Dynamic length scaling matching Tabattal typography
    // In Whole Verse mode, if projectVerses has multiple verses, unify base length scaling
    // across all verses in the project using the representative maximum length.
    final int maxProjectLen = hasProjectScope
        ? projectVerses.map((v) => v.textUthmani.length).reduce(max)
        : verse.textUthmani.length;
    final int len = isLineByLine ? verse.textUthmani.length : maxProjectLen;

    double lengthScale;
    double lineHeight;
    if (isLineByLine) {
      lengthScale = 1.0;
      lineHeight = 1.95;
    } else if (len <= 60) {
      lengthScale = 1.02;
      lineHeight = 1.95;
    } else if (len <= 120) {
      lengthScale = 0.98;
      lineHeight = 1.90;
    } else if (len <= 200) {
      lengthScale = 0.92;
      lineHeight = 1.85;
    } else if (len <= 320) {
      lengthScale = 0.84;
      lineHeight = 1.80;
    } else if (len <= 500) {
      lengthScale = 0.72;
      lineHeight = 1.75;
    } else if (len <= 750) {
      lengthScale = 0.62;
      lineHeight = 1.70;
    } else {
      lengthScale = 0.54;
      lineHeight = 1.65;
    }

    double optionsScale = 1.0;
    final hasTafsir = tafsir != null && tafsir.trim().isNotEmpty;
    final hasTranslation = translation != null && translation.trim().isNotEmpty;
    if (hasTafsir && hasTranslation) {
      optionsScale = isLineByLine ? 0.82 : 0.76;
    } else if (hasTafsir || hasTranslation) {
      optionsScale = isLineByLine ? 0.90 : 0.88;
    }

    final double baseVerseSize =
        config.aspectRatio == VideoAspectRatio.landscape16x9
        ? baseScale * 0.046
        : (config.aspectRatio == VideoAspectRatio.square1x1
              ? baseScale * 0.054
              : baseScale * 0.060);

    // Determine active line segment for lineByLine mode
    List<LineTimingSegment> lineSegments = [];
    LineTimingSegment? activeLine;
    double lineCrossfadeOpacity = 1.0;

    if (isLineByLine && verse.words.isNotEmpty) {
      lineSegments = WordTimingService.groupIntoLineSegments(
        verse: verse,
        wordTimings: timings,
        totalAyahDurationMs: totalDurationMs,
      );
      if (overrideLineIndex != null &&
          overrideLineIndex >= 0 &&
          overrideLineIndex < lineSegments.length) {
        activeLine = lineSegments[overrideLineIndex];
        lineCrossfadeOpacity = 1.0;
      } else {
        for (int i = 0; i < lineSegments.length; i++) {
          final line = lineSegments[i];
          final isLast = i == lineSegments.length - 1;
          if (isLast
              ? (playbackPositionMs >= line.startMs)
              : (playbackPositionMs >= line.startMs &&
                    playbackPositionMs < line.endMs)) {
            activeLine = line;
            break;
          }
        }
        activeLine ??= lineSegments.first;

        // Smooth cubic line crossfade matching export video engine
        final lineStart = activeLine.startMs;
        final lineEnd = activeLine.endMs;
        final lineDur = max(lineEnd - lineStart, 400);
        final lineDurSec = lineDur / 1000.0;
        final safeFadeSec = 0.30.clamp(0.05, lineDurSec * 0.20);
        final fadeMs = (safeFadeSec * 1000).round();

        if (!isPlaying && playbackPositionMs == 0) {
          lineCrossfadeOpacity = 1.0;
        } else if (playbackPositionMs < lineStart + fadeMs && fadeMs > 0) {
          final t = (playbackPositionMs - lineStart) / fadeMs;
          lineCrossfadeOpacity = Curves.easeInOutCubic.transform(
            t.clamp(0.0, 1.0),
          );
        } else if (playbackPositionMs > lineEnd - fadeMs && fadeMs > 0) {
          final t = (lineEnd - playbackPositionMs) / fadeMs;
          lineCrossfadeOpacity = Curves.easeInOutCubic.transform(
            t.clamp(0.0, 1.0),
          );
        } else {
          lineCrossfadeOpacity = 1.0;
        }
      }
    } else {
      // Whole verse mode:
      // Smooth cubic fade-in at the start and fade-out at the tail end matching export video engine
      final totalMs =
          totalDurationMs ?? (timings.isNotEmpty ? timings.last.endMs : 4000);
      final durSec = max(totalMs, 400) / 1000.0;
      final safeFadeSec = 0.30.clamp(0.05, durSec * 0.20);
      final fadeMs = (safeFadeSec * 1000).round();

      if (!isPlaying && playbackPositionMs == 0) {
        lineCrossfadeOpacity = 1.0;
      } else if (playbackPositionMs < fadeMs && fadeMs > 0) {
        final t = playbackPositionMs / fadeMs;
        lineCrossfadeOpacity = Curves.easeInOutCubic.transform(
          t.clamp(0.0, 1.0),
        );
      } else if (playbackPositionMs > totalMs - fadeMs &&
          fadeMs > 0 &&
          totalMs > fadeMs * 2) {
        final t = (totalMs - playbackPositionMs) / fadeMs;
        lineCrossfadeOpacity = Curves.easeInOutCubic.transform(
          t.clamp(0.0, 1.0),
        );
      } else {
        lineCrossfadeOpacity = 1.0;
      }
    }

    // Ayah-level crossfade: stays 100% solid and steady across lines within the same Ayah,
    // only fading at the beginning and ending boundaries of the entire Ayah.
    final totalAyahMs =
        totalDurationMs ?? (timings.isNotEmpty ? timings.last.endMs : 4000);
    final ayahDurSec = max(totalAyahMs, 400) / 1000.0;
    final safeAyahFadeSec = 0.30.clamp(0.05, ayahDurSec * 0.20);
    final ayahFadeMs = (safeAyahFadeSec * 1000).round();

    double ayahCrossfadeOpacity = 1.0;
    if (!isPlaying && playbackPositionMs == 0) {
      ayahCrossfadeOpacity = 1.0;
    } else if (playbackPositionMs < ayahFadeMs && ayahFadeMs > 0) {
      final t = playbackPositionMs / ayahFadeMs;
      ayahCrossfadeOpacity = Curves.easeInOutCubic.transform(t.clamp(0.0, 1.0));
    } else if (playbackPositionMs > totalAyahMs - ayahFadeMs &&
        ayahFadeMs > 0 &&
        totalAyahMs > ayahFadeMs * 2) {
      final t = (totalAyahMs - playbackPositionMs) / ayahFadeMs;
      ayahCrossfadeOpacity = Curves.easeInOutCubic.transform(t.clamp(0.0, 1.0));
    } else {
      ayahCrossfadeOpacity = 1.0;
    }

    // One uniform size for ALL line-by-line lines: derived once across all project verses (or
    // current verse) from the widest segment so transitions never jump between font sizes.
    double uniformLineScale = 1.0;
    if (isLineByLine && (lineSegments.isNotEmpty || hasProjectScope)) {
      final contentFingerprint = hasProjectScope
          ? projectVerses.fold<int>(
              0,
              (acc, v) => acc ^ (v.words.length * 31 + v.textUthmani.hashCode),
            )
          : (verse.words.length * 31 + verse.textUthmani.hashCode);
      final fitKey = hasProjectScope
          ? '${config.surahNumber}:${config.startAyah}-${config.endAyah}_${contentFingerprint}_${config.aspectRatio.name}_${config.textDisplayMode.name}_${config.themePreset.id}_${hasTafsir ? 1 : 0}_${hasTranslation ? 1 : 0}_${width.round()}x${height.round()}'
          : '${verse.verseKey}_${contentFingerprint}_${config.aspectRatio.name}_${config.textDisplayMode.name}_${config.themePreset.id}_${pageNumber}_${hasTafsir ? 1 : 0}_${hasTranslation ? 1 : 0}_${width.round()}x${height.round()}';
      uniformLineScale = _getOrPutScaleCache(
        _lineFitScaleCache,
        fitKey,
        () => _uniformLineFitScale(
          verse: verse,
          projectVerses: projectVerses,
          pageNumber: pageNumber,
          lineSegments: lineSegments,
          maxContentWidth: maxContentWidth,
          baseSize: baseVerseSize * lengthScale * optionsScale,
        ),
      );
    }

    double currentScaleMultiplier = 1.0;
    if (!isLineByLine && hasProjectScope) {
      currentScaleMultiplier = _getProjectWholeVerseScale(
        projectVerses: projectVerses,
        config: config,
        width: width,
        height: height,
        baseScale: baseScale,
        maxContentWidth: maxContentWidth,
        availableHeight: availableHeight,
        baseVerseSize: baseVerseSize,
        lengthScale: lengthScale,
        optionsScale: optionsScale,
        lineHeight: lineHeight,
        textColors: textColors,
      );
    }

    (
      TextPainter versePainter,
      TextPainter? tafsirBadgePainter,
      TextPainter? tafsirTextPainter,
      double tafsirTotalHeight,
      double tafsirBadgeHeight,
      TextPainter? transBadgePainter,
      TextPainter? transTextPainter,
      double transTotalHeight,
      double transBadgeHeight,
      double sectionGap,
      double totalHeight,
    )
    computeLayout(double scale) {
      double effectiveVerseSize =
          baseVerseSize * lengthScale * optionsScale * scale * uniformLineScale;
      final effectiveTafsirSize = (baseScale * 0.033) * optionsScale * scale;
      final effectiveTransSize = (baseScale * 0.022) * optionsScale * scale;

      // Helper to build verse text span with a specified font size
      TextSpan buildVerseSpan(double vSize) {
        if (verse.words.isNotEmpty) {
          final children = <InlineSpan>[];
          final wordsToRender = isLineByLine && activeLine != null
              ? verse.words.sublist(
                  activeLine.startWordIndex,
                  min(activeLine.endWordIndex + 1, verse.words.length),
                )
              : verse.words;

          final wordColor = textColors.primaryTextColor;

          // If lineByLine, add Right Quranic Bracket (U+FD5F) at the start (in RTL it renders on the right)
          if (isLineByLine) {
            children.add(
              TextSpan(
                text: '\uFD5F',
                style: TextStyle(
                  fontFamily: 'KFGQPC HAFS Uthmanic Script Regular',
                  color: wordColor,
                  fontWeight: FontWeight.normal,
                ),
              ),
            );
          }

          for (int i = 0; i < wordsToRender.length; i++) {
            final w = wordsToRender[i];
            final pageNum = w.pageNumber > 0 ? w.pageNumber : pageNumber;
            final pageStr = pageNum.toString().padLeft(3, '0');
            final font = 'QCF_P$pageStr';
            final text = w.codeV2.isNotEmpty
                ? w.codeV2
                : (w.code.isNotEmpty ? w.code : w.textUthmani);

            if (children.isNotEmpty) {
              children.add(const TextSpan(text: ' '));
            }
            children.add(
              TextSpan(
                text: text,
                style: TextStyle(
                  fontFamily: font,
                  color: wordColor,
                  fontWeight: FontWeight.normal,
                ),
              ),
            );
          }

          // If lineByLine, add Left Quranic Bracket (U+FD5E) at the end (in RTL it renders on the left)
          if (isLineByLine) {
            children.add(const TextSpan(text: ' '));
            children.add(
              TextSpan(
                text: '\uFD5E',
                style: TextStyle(
                  fontFamily: 'KFGQPC HAFS Uthmanic Script Regular',
                  color: wordColor,
                  fontWeight: FontWeight.normal,
                ),
              ),
            );
          }

          return TextSpan(
            style: TextStyle(
              color: textColors.primaryTextColor,
              fontSize: vSize,
              height: lineHeight,
            ),
            children: children,
          );
        } else {
          final displayText = isLineByLine
              ? '\uFD5F ${verse.textUthmani} \uFD5E'
              : '﴿ ${verse.textUthmani} ﴾';
          return TextSpan(
            text: displayText,
            style: TextStyle(
              color: textColors.primaryTextColor,
              fontSize: vSize,
              height: lineHeight,
              fontFamily: isLineByLine
                  ? 'KFGQPC HAFS Uthmanic Script Regular'
                  : 'Amiri',
            ),
          );
        }
      }

      var verseTextSpan = buildVerseSpan(effectiveVerseSize);
      var vPainter = TextPainter(
        text: verseTextSpan,
        textDirection: TextDirection.rtl,
        textAlign: TextAlign.center,
      )..layout(maxWidth: maxContentWidth);

      // In line-by-line mode: guarantee text fits on exactly ONE single visual line without wrapping
      if (isLineByLine && vPainter.computeLineMetrics().length > 1) {
        double fitScale = 0.92;
        while (vPainter.computeLineMetrics().length > 1 && fitScale >= 0.45) {
          effectiveVerseSize =
              baseVerseSize *
              lengthScale *
              optionsScale *
              scale *
              uniformLineScale *
              fitScale;
          verseTextSpan = buildVerseSpan(effectiveVerseSize);
          vPainter.dispose();
          vPainter = TextPainter(
            text: verseTextSpan,
            textDirection: TextDirection.rtl,
            textAlign: TextAlign.center,
          )..layout(maxWidth: maxContentWidth);
          fitScale -= 0.06;
        }
      }

      // Tafsir painter
      TextPainter? tBadgePainter;
      TextPainter? tTextPainter;
      double tTotalH = 0;
      double tBadgeH = 0;

      if (hasTafsir) {
        final Color badgeTextColor = isFramelessCustom
            ? badgeAccentColor
            : theme.accentColor;
        final String tafsirBadgeText = isId
            ? 'Tafsir Al-Muyassar'
            : (isEn ? 'Al-Muyassar Tafsir' : 'التفسير الميسر');
        tBadgePainter = TextPainter(
          text: TextSpan(
            text: tafsirBadgeText,
            style: TextStyle(
              color: badgeTextColor,
              fontSize: (baseScale * 0.024) * scale,
              fontWeight: FontWeight.w600,
              fontFamily: (isEn || isId) ? null : 'Amiri',
            ),
          ),
          textDirection: (isEn || isId) ? TextDirection.ltr : TextDirection.rtl,
          textAlign: TextAlign.center,
        )..layout(maxWidth: width * 0.6);

        tBadgeH = tBadgePainter.height + (height * 0.008);

        tTextPainter = TextPainter(
          text: TextSpan(
            text: tafsir.trim(),
            style: TextStyle(
              color: textColors.secondaryTextColor,
              fontSize: effectiveTafsirSize,
              height: 1.55,
              fontFamily: 'Amiri',
            ),
          ),
          textDirection: TextDirection.rtl,
          textAlign: TextAlign.center,
        )..layout(maxWidth: maxContentWidth);

        tTotalH = tBadgeH + (height * 0.008) + tTextPainter.height;
      }

      // Translation painter
      TextPainter? trBadgePainter;
      TextPainter? trTextPainter;
      double trTotalH = 0;
      double trBadgeH = 0;

      if (hasTranslation) {
        if (hasTafsir) {
          final Color badgeTextColor = isFramelessCustom
              ? badgeAccentColor
              : theme.accentColor;
          final String trBadgeText = isId
              ? 'Terjemahan Bahasa Indonesia'
              : (isEn ? 'English Translation' : 'الترجمة الإنجليزية');
          trBadgePainter = TextPainter(
            text: TextSpan(
              text: trBadgeText,
              style: TextStyle(
                color: badgeTextColor,
                fontSize: (baseScale * 0.020) * scale,
                fontWeight: FontWeight.w600,
                fontFamily: (isEn || isId) ? null : 'Amiri',
              ),
            ),
            textDirection: (isEn || isId)
                ? TextDirection.ltr
                : TextDirection.rtl,
            textAlign: TextAlign.center,
          )..layout(maxWidth: width * 0.6);

          trBadgeH = trBadgePainter.height + (height * 0.008);
        }

        trTextPainter = TextPainter(
          text: TextSpan(
            text: translation.trim(),
            style: TextStyle(
              color: textColors.secondaryTextColor,
              fontSize: effectiveTransSize,
              height: 1.40,
              fontStyle: FontStyle.italic,
            ),
          ),
          textDirection: TextDirection.ltr,
          textAlign: TextAlign.center,
        )..layout(maxWidth: maxContentWidth);

        trTotalH =
            (hasTafsir ? (trBadgeH + height * 0.008) : 0) +
            trTextPainter.height;
      }

      final gap = config.aspectRatio == VideoAspectRatio.landscape16x9
          ? height * 0.018
          : (config.aspectRatio == VideoAspectRatio.square1x1
                ? height * 0.022
                : height * 0.026);

      double totH = vPainter.height;
      if (tTextPainter != null) {
        totH += gap + tTotalH;
      }
      if (trTextPainter != null) {
        totH += gap + trTotalH;
      }

      return (
        vPainter,
        tBadgePainter,
        tTextPainter,
        tTotalH,
        tBadgeH,
        trBadgePainter,
        trTextPainter,
        trTotalH,
        trBadgeH,
        gap,
        totH,
      );
    }

    final int effectiveLineIndex =
        overrideLineIndex ??
        (isLineByLine && activeLine != null && lineSegments.isNotEmpty
            ? lineSegments.indexOf(activeLine)
            : -1);
    final cacheKey = buildDynamicLayoutCacheKey(
      verse: verse,
      config: config,
      hasTafsir: hasTafsir,
      hasTranslation: hasTranslation,
      effectiveLineIndex: effectiveLineIndex,
      width: width,
      height: height,
    );

    var cached = _getCachedDynamicLayout(cacheKey);
    if (cached == null) {
      var layout = computeLayout(currentScaleMultiplier);
      while (layout.$11 > availableHeight && currentScaleMultiplier > 0.40) {
        layout.$1.dispose();
        layout.$2?.dispose();
        layout.$3?.dispose();
        layout.$6?.dispose();
        layout.$7?.dispose();
        currentScaleMultiplier -= 0.04;
        layout = computeLayout(currentScaleMultiplier);
      }
      cached = _CachedDynamicLayout(
        versePainter: layout.$1,
        tafsirBadgePainter: layout.$2,
        tafsirTextPainter: layout.$3,
        translationBadgePainter: layout.$6,
        translationTextPainter: layout.$7,
        tafsirBadgeHeight: layout.$5,
        translationBadgeHeight: layout.$9,
        sectionGap: layout.$10,
        totalContentHeight: layout.$11,
      );
      _putCachedDynamicLayout(cacheKey, cached);
    }

    final double startY =
        topLimit + ((availableHeight - cached.totalContentHeight) / 2);
    double currentY = startY;

    // In whole verse mode: wrap entire center content block (verse, tafsir, translation) for clean crossfade.
    // In lineByLine mode: ONLY the Quran line fades across line transitions; Tafsir & Translation belong
    // to the whole Ayah and stay steady without fading between lines, fading only at Ayah boundaries.
    final bool isWholeContentFading =
        !isLineByLine && lineCrossfadeOpacity < 0.999;
    if (isWholeContentFading) {
      canvas.saveLayer(
        Rect.fromLTWH(0, startY - 20, width, cached.totalContentHeight + 40),
        Paint()
          ..color = const Color(0xFFFFFFFF)
              .withValues(alpha: lineCrossfadeOpacity.clamp(0.0, 1.0)),
      );
    }

    if (renderVerseText) {
      final bool isLineFading = isLineByLine && lineCrossfadeOpacity < 0.999;
      if (isLineFading) {
        canvas.saveLayer(
          Rect.fromLTWH(
            0,
            currentY - 10,
            width,
            cached.versePainter.height + 20,
          ),
          Paint()
            ..color = const Color(0xFFFFFFFF)
                .withValues(alpha: lineCrossfadeOpacity.clamp(0.0, 1.0)),
        );
      }

      cached.versePainter.paint(
        canvas,
        Offset((width - cached.versePainter.width) / 2, currentY),
      );

      if (isLineFading) {
        canvas.restore();
      }
    }
    currentY += cached.versePainter.height;

    if (renderTafsirAndTranslation) {
      // Tafsir & Translation in lineByLine mode: wrap in ayah-level fade layer only when the entire Ayah is transitioning
      final double tafsirTransHeight =
          (cached.totalContentHeight - cached.versePainter.height).clamp(
            0.0,
            height,
          );
      final bool hasTafsirOrTranslation =
          cached.tafsirTextPainter != null ||
          cached.translationTextPainter != null;
      final bool isAyahTafsirFading =
          isLineByLine &&
          hasTafsirOrTranslation &&
          ayahCrossfadeOpacity < 0.999;
      if (isAyahTafsirFading) {
        canvas.saveLayer(
          Rect.fromLTWH(0, currentY - 10, width, tafsirTransHeight + 20),
          Paint()
            ..color = const Color(0xFFFFFFFF)
                .withValues(alpha: ayahCrossfadeOpacity.clamp(0.0, 1.0)),
        );
      }

      // Draw Tafsir
      if (cached.tafsirTextPainter != null) {
        currentY += cached.sectionGap;
        if (cached.tafsirBadgePainter != null) {
          final badgeW = cached.tafsirBadgePainter!.width + (baseScale * 0.04);
          final badgeH = cached.tafsirBadgeHeight;
          final badgeRect = RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: Offset(width / 2, currentY + (badgeH / 2)),
              width: badgeW,
              height: badgeH,
            ),
            Radius.circular(badgeH / 2),
          );

          final badgePaint = Paint()
            ..color = isFramelessCustom
                ? badgeAccentColor.withValues(alpha: 0.16)
                : theme.accentColor.withValues(alpha: 0.15);
          final borderPaint = Paint()
            ..color = isFramelessCustom
                ? badgeAccentColor.withValues(alpha: 0.45)
                : theme.accentColor.withValues(alpha: 0.40)
            ..style = PaintingStyle.stroke
            ..strokeWidth = baseScale * 0.0015;

          canvas.drawRRect(badgeRect, badgePaint);
          canvas.drawRRect(badgeRect, borderPaint);

          cached.tafsirBadgePainter!.paint(
            canvas,
            Offset(
              (width - cached.tafsirBadgePainter!.width) / 2,
              currentY + ((badgeH - cached.tafsirBadgePainter!.height) / 2),
            ),
          );
          currentY += badgeH + (height * 0.008);
        }

        cached.tafsirTextPainter!.paint(
          canvas,
          Offset((width - cached.tafsirTextPainter!.width) / 2, currentY),
        );
        currentY += cached.tafsirTextPainter!.height;
      }

      // Draw Translation
      if (cached.translationTextPainter != null) {
        currentY += cached.sectionGap;
        if (cached.translationBadgePainter != null) {
          final badgeW =
              cached.translationBadgePainter!.width + (baseScale * 0.04);
          final badgeH = cached.translationBadgeHeight;
          final badgeRect = RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: Offset(width / 2, currentY + (badgeH / 2)),
              width: badgeW,
              height: badgeH,
            ),
            Radius.circular(badgeH / 2),
          );

          final badgePaint = Paint()
            ..color = isFramelessCustom
                ? badgeAccentColor.withValues(alpha: 0.16)
                : theme.accentColor.withValues(alpha: 0.15);
          final borderPaint = Paint()
            ..color = isFramelessCustom
                ? badgeAccentColor.withValues(alpha: 0.45)
                : theme.accentColor.withValues(alpha: 0.40)
            ..style = PaintingStyle.stroke
            ..strokeWidth = baseScale * 0.0015;

          canvas.drawRRect(badgeRect, badgePaint);
          canvas.drawRRect(badgeRect, borderPaint);

          cached.translationBadgePainter!.paint(
            canvas,
            Offset(
              (width - cached.translationBadgePainter!.width) / 2,
              currentY +
                  ((badgeH - cached.translationBadgePainter!.height) / 2),
            ),
          );
          currentY += badgeH + (height * 0.008);
        }

        cached.translationTextPainter!.paint(
          canvas,
          Offset((width - cached.translationTextPainter!.width) / 2, currentY),
        );
      }

      if (isAyahTafsirFading) {
        canvas.restore();
      }
    }

    if (isWholeContentFading) {
      canvas.restore();
    }
  }

  static void _drawFooterBrand(
    Canvas canvas,
    double width,
    double height,
    VideoProjectConfig config,
    double baseScale,
  ) {
    final textColors = _resolveTextColors(config);
    final bool hasCustomMedia = _hasCustomMedia(config);
    final bool isFramelessCustom = hasCustomMedia && !config.showCardFrame;
    final Color footerAccentColor = _resolveAccentColor(config);

    final double iconFontSize = baseScale * 0.026;
    final double textFontSize = baseScale * 0.024;
    final double spacing = baseScale * 0.016;

    // 1. Icon Painter
    final iconPainter = TextPainter(
      text: TextSpan(
        text: String.fromCharCode(Icons.auto_stories_rounded.codePoint),
        style: TextStyle(
          fontFamily: 'MaterialIcons',
          fontSize: iconFontSize,
          color: footerAccentColor.withValues(
            alpha: isFramelessCustom ? 0.90 : 0.85,
          ),
        ),
      ),
      textDirection: TextDirection.ltr,
    );

    // 2. Text Painter ('تَـبَـتَّـلْ • Tabattal')
    final textPainter = TextPainter(
      text: TextSpan(
        style: TextStyle(
          fontFamily: 'Amiri',
          fontSize: textFontSize,
          fontWeight: FontWeight.w600,
          color: isFramelessCustom
              ? textColors.primaryTextColor
              : textColors.secondaryTextColor.withValues(alpha: 0.85),
        ),
        children: const [
          TextSpan(text: 'تَـبَـتَّـلْ • '),
          TextSpan(text: 'Tabattal', style: TextStyle(letterSpacing: 0.6)),
        ],
      ),
      textDirection: TextDirection.rtl,
    );

    try {
      iconPainter.layout();
      textPainter.layout();

      // Total width of items + spacing
      final double totalFooterWidth =
          iconPainter.width + spacing + textPainter.width;

      // Center Y position inside card — anchored to the card's bottom edge so it
      // stays inside the post-crop visible area (the platform bottom tray starts
      // around 0.765H on 1080x1920 in the worst case).
      final double cardBottomEdge =
          config.aspectRatio == VideoAspectRatio.portrait9x16
          ? height * 0.87
          : height - (height * 0.05);
      final double bottomCenterY =
          config.aspectRatio == VideoAspectRatio.landscape16x9
          ? cardBottomEdge - (height * 0.055)
          : (config.aspectRatio == VideoAspectRatio.square1x1
                ? cardBottomEdge - (height * 0.058)
                : cardBottomEdge - (height * 0.03));

      // Visual RTL order: [Icon] -> [تَـبَـتَّـلْ • Tabattal]
      // Painted from left to right on canvas: Text (left) -> Icon (right)
      double startX = (width - totalFooterWidth) / 2;

      textPainter.paint(
        canvas,
        Offset(startX, bottomCenterY - (textPainter.height / 2)),
      );
      startX += textPainter.width + spacing;

      iconPainter.paint(
        canvas,
        Offset(startX, bottomCenterY - (iconPainter.height / 2)),
      );
    } finally {
      iconPainter.dispose();
      textPainter.dispose();
    }
  }

  /// Resolves optimal high-contrast text colors.
  static ({Color primaryTextColor, Color secondaryTextColor})
  _resolveTextColors(VideoProjectConfig config) {
    final theme = config.themePreset;
    final hasMedia = _hasCustomMedia(config);

    if (!hasMedia) {
      return (
        primaryTextColor: theme.primaryTextColor,
        secondaryTextColor: theme.secondaryTextColor,
      );
    }

    // When card frame is active over custom media, card container is dark glass (0xFF0B0F14 at 45% opacity)
    if (config.showCardFrame) {
      return (
        primaryTextColor: const Color(0xFFFFFFFF),
        secondaryTextColor: const Color(0xFFFFFFFF),
      );
    }

    // Frameless custom media (image or video): text color depends strictly on luminance (pure white on dark, pure black on light)
    final isLight = _isLightBackground(config);
    if (isLight) {
      return (
        primaryTextColor: const Color(0xFF111418),
        secondaryTextColor: const Color(0xFF111418),
      );
    }

    return (
      primaryTextColor: const Color(0xFFFFFFFF),
      secondaryTextColor: const Color(0xFFFFFFFF),
    );
  }

  static void _paintImageCover(Canvas canvas, Rect destRect, ui.Image image) {
    final double imgW = image.width.toDouble();
    final double imgH = image.height.toDouble();
    final double destW = destRect.width;
    final double destH = destRect.height;

    if (destW <= 0 || destH <= 0 || imgW <= 0 || imgH <= 0) return;

    final double scale = max(destW / imgW, destH / imgH);
    if (scale <= 0 || scale.isNaN || scale.isInfinite) return;

    final double scaledW = imgW * scale;
    final double scaledH = imgH * scale;

    final double rawSrcX = (scaledW - destW) / (2 * scale);
    final double rawSrcY = (scaledH - destH) / (2 * scale);
    final double rawSrcW = destW / scale;
    final double rawSrcH = destH / scale;

    final double safeLeft = rawSrcX.clamp(0.0, max(0.0, imgW - 0.001));
    final double safeTop = rawSrcY.clamp(0.0, max(0.0, imgH - 0.001));
    final double safeRight = (rawSrcX + rawSrcW).clamp(safeLeft + 0.001, imgW);
    final double safeBottom = (rawSrcY + rawSrcH).clamp(safeTop + 0.001, imgH);

    final srcRect = Rect.fromLTRB(safeLeft, safeTop, safeRight, safeBottom);
    try {
      canvas.drawImageRect(
        image,
        srcRect,
        destRect,
        Paint()..filterQuality = FilterQuality.high,
      );
    } catch (e) {
      debugPrint('Error painting image cover: $e');
    }
  }
}
