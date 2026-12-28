import 'dart:async';

import 'package:flutter/foundation.dart'
    show TargetPlatform, Uint8List, defaultTargetPlatform, kIsWeb;
import 'package:flutter/rendering.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../../core/constants/quran_constants.dart';
import '../../../../../../core/services/quran_font_service.dart';
import '../../../../../../core/utils/responsive_layout.dart';
import '../../../../../quran_reader/domain/repositories/quran_repository.dart';
import '../../../../../quran_reader/presentation/bloc/quran_page_cache.dart';
import '../../../../../quran_reader/presentation/bloc/quran_state.dart';
import '../../../../../quran_reader/presentation/widgets/desktop/quran_page_widget_desktop.dart';
import '../../../../../quran_reader/presentation/widgets/mobile/quran_page_widget_mobile.dart';
import '../../../../../quran_reader/presentation/widgets/tablet/quran_page_widget_tablet.dart';
import '../../../../../quran_reader/presentation/widgets/web/quran_page_widget_web.dart';
import '../../../../../settings/presentation/bloc/settings_bloc.dart';
import 'verse_card_image_exporter.dart';

/// Captures an Ultra-HD PNG snapshot of any Mushaf page (1–604) offscreen
/// without disturbing the reader's currently visible page.
///
/// Used when Video Studio / Verse Card is opened from the drawer (no live
/// `pageRepaintKey`) or when the user switches to a different Surah/Ayah
/// whose page is not currently mounted on screen.
class MushafPageSnapshotService {
  const MushafPageSnapshotService._();

  static const Size _largeViewportPageSize = Size(800.0, 1280.0);

  /// Serializes offscreen captures so rapid tab/Surah switches never mount
  /// overlapping offscreen OverlayEntries or duplicate peak GPU raster memory.
  static int _activeCaptureId = 0;
  static VoidCallback? _teardownActiveEntry;

  /// Renders [pageNumber] offscreen inside a temporary root [OverlayEntry],
  /// waits for layout/paint to settle, captures the PNG bytes, and immediately
  /// tears down the overlay entry.
  static Future<Uint8List?> capturePage(
    BuildContext context, {
    required int pageNumber,
    required Color fallbackBackgroundColor,
    bool Function()? isCancelled,
  }) async {
    final safePage = pageNumber.clamp(1, QuranConstants.totalPages);
    final int captureId = ++_activeCaptureId;

    // Immediately tear down any superseded offscreen overlay entry.
    _teardownActiveEntry?.call();
    _teardownActiveEntry = null;

    bool shouldAbort() =>
        !context.mounted ||
        captureId != _activeCaptureId ||
        (isCancelled?.call() ?? false);

    try {
      // Read context-bound dependencies synchronously before any async gap.
      final overlay = Overlay.maybeOf(context, rootOverlay: true);
      if (overlay == null) return null;

      QuranRepository? repo;
      if (QuranPageCache.get(safePage) == null) {
        repo = context.read<QuranRepository>();
      }

      Color effectiveBg = fallbackBackgroundColor;
      try {
        effectiveBg = context
            .read<SettingsBloc>()
            .state
            .effectiveMushafTheme
            .backgroundColor;
      } catch (_) {}

      final (:pageWidget, :pageSize) = _resolvePlatformPage(
        context,
        pageNumber: safePage,
      );

      // 1. Ensure page font is ready (no-op on mobile/desktop; streams on Web).
      //    If font loading failed (e.g. offline on Web), abort BEFORE mounting
      //    QuranPageWidget* so we never capture a blank spinner frame or trigger
      //    duplicate HTTP fetch storms.
      await QuranFontService.ensurePageFontLoaded(safePage);
      if (shouldAbort() || !QuranFontService.isPageFontLoaded(safePage)) {
        return null;
      }

      // 2. Ensure page lines are loaded and cached before mounting the widget
      //    so the offscreen Mushaf page renders complete content on frame 1.
      if (QuranPageCache.get(safePage) == null) {
        if (repo == null) return null;
        final result = await repo.getLinesByPage(safePage);
        if (shouldAbort()) return null;

        bool loadedOk = false;
        result.fold((_) {}, (lines) {
          if (lines.isNotEmpty) {
            QuranPageCache.put(
              safePage,
              QuranLoaded(lines: lines, currentPage: safePage),
            );
            loadedOk = true;
          }
        });
        if (!loadedOk && QuranPageCache.get(safePage) == null) {
          return null;
        }
      }

      if (shouldAbort() || !overlay.mounted) return null;

      final captureKey = GlobalKey();
      OverlayEntry? entry;
      bool isInserted = false;
      bool isCleanedUp = false;

      void cleanupEntry() {
        if (isCleanedUp) return;
        isCleanedUp = true;
        if (isInserted) {
          entry?.remove();
        }
        entry?.dispose();
        entry = null;
        if (identical(_teardownActiveEntry, cleanupEntry)) {
          _teardownActiveEntry = null;
        }
      }

      try {
        entry = OverlayEntry(
          builder: (_) => Positioned(
            left: -pageSize.width - 2000.0,
            top: 0.0,
            width: pageSize.width,
            height: pageSize.height,
            child: IgnorePointer(
              child: ExcludeSemantics(
                child: RepaintBoundary(
                  key: captureKey,
                  child: ColoredBox(color: effectiveBg, child: pageWidget),
                ),
              ),
            ),
          ),
        );

        _teardownActiveEntry = cleanupEntry;
        overlay.insert(entry!);
        isInserted = true;

        // Condition-based frame wait: allow initial mount + FittedBox / QCF
        // glyph shaping to settle cleanly before rasterizing to PNG.
        for (int frame = 0; frame < 4; frame++) {
          if (shouldAbort()) return null;
          WidgetsBinding.instance.scheduleFrame();
          await WidgetsBinding.instance.endOfFrame;
          if (shouldAbort()) return null;

          // Guard against cache eviction or unavailable font during frame wait
          // so we never rasterize a loading spinner placeholder.
          if (!QuranFontService.isPageFontLoaded(safePage) ||
              QuranPageCache.get(safePage) == null) {
            return null;
          }

          final renderObj = captureKey.currentContext?.findRenderObject();
          if (renderObj is RenderRepaintBoundary &&
              !renderObj.debugNeedsPaint &&
              renderObj.hasSize &&
              renderObj.size.width > 0 &&
              renderObj.size.height > 0) {
            // Wait one settle frame after initial paint for glyph/layout stability.
            if (frame == 0) continue;
            final bytes = await VerseCardImageExporter.captureCardPng(
              repaintKey: captureKey,
              backgroundColor: effectiveBg,
            );
            if (shouldAbort()) return null;
            if (bytes != null) return bytes;
          }
        }
        return null;
      } finally {
        cleanupEntry();
      }
    } catch (_) {
      return null;
    }
  }

  static ({Widget pageWidget, Size pageSize}) _resolvePlatformPage(
    BuildContext context, {
    required int pageNumber,
  }) {
    final screenSize = MediaQuery.sizeOf(context);
    final viewPadding = MediaQuery.viewPaddingOf(context);
    final width = screenSize.width;

    Size mobilePageSize() {
      final safeW = width.clamp(320.0, 600.0);
      final safeH = (screenSize.height - viewPadding.top - viewPadding.bottom)
          .clamp(500.0, 1100.0);
      return Size(safeW, safeH);
    }

    if (kIsWeb) {
      if (width < ResponsiveLayout.webAndDesktopMobileBreakpoint) {
        return (
          pageWidget: QuranPageWidgetMobile(pageNumber: pageNumber),
          pageSize: mobilePageSize(),
        );
      }
      return (
        pageWidget: QuranPageWidgetWeb(pageNumber: pageNumber),
        pageSize: _largeViewportPageSize,
      );
    }

    if (defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS) {
      if (width < ResponsiveLayout.mobileBreakpoint) {
        return (
          pageWidget: QuranPageWidgetMobile(pageNumber: pageNumber),
          pageSize: mobilePageSize(),
        );
      }
      return (
        pageWidget: QuranPageWidgetTablet(pageNumber: pageNumber),
        pageSize: _largeViewportPageSize,
      );
    }

    if (width >= ResponsiveLayout.tabletBreakpoint) {
      return (
        pageWidget: QuranPageWidgetDesktop(pageNumber: pageNumber),
        pageSize: _largeViewportPageSize,
      );
    }
    if (width >= ResponsiveLayout.webAndDesktopMobileBreakpoint) {
      return (
        pageWidget: QuranPageWidgetTablet(pageNumber: pageNumber),
        pageSize: _largeViewportPageSize,
      );
    }
    return (
      pageWidget: QuranPageWidgetMobile(pageNumber: pageNumber),
      pageSize: mobilePageSize(),
    );
  }
}
