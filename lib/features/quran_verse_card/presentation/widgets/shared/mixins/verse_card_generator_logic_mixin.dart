import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite/sqflite.dart';

import '../../../../../../core/constants/quran_constants.dart';
import '../../../../../../core/constants/quran_metadata.dart';
import '../../../../../../core/database/database_helper.dart';
import '../../../../../../core/services/quran_font_service.dart';
import '../../../../../../core/utils/arabic_text_utils.dart';
import '../../../../../../l10n/app_localizations.dart';
import '../../../../../quran_reader/data/models/verse_model.dart';
import '../../../../../quran_video_studio/presentation/bloc/video_studio_bloc.dart';
import '../../../../../quran_video_studio/presentation/bloc/video_studio_event.dart';
import '../../../../../quran_video_studio/presentation/bloc/video_studio_state.dart';
import '../../../../../quran_video_studio/presentation/widgets/shared/video_export_progress_dialog.dart';
import '../../../../../settings/presentation/bloc/settings_bloc.dart';
import '../helpers/verse_card_text_utils.dart';
import '../models/verse_card_theme.dart';
import '../services/mushaf_page_snapshot_service.dart';
import '../services/verse_card_image_exporter.dart';

/// Shared state & async data/export/clipboard logic for Verse Card & Video
/// Studio sheets across Mobile, Tablet, Desktop, and Web. Platform widgets keep
/// their own `build()` trees and styling untouched.
mixin VerseCardGeneratorLogicMixin<T extends StatefulWidget> on State<T> {
  VerseModel get initialVerse;
  String? get initialTranslationText;
  GlobalKey? get initialPageRepaintKey;
  int? get initialPageNumber;
  ShareFormat get initialShareFormat;

  /// Whether to show a text loading indicator while preloading missing QCF page
  /// fonts on Web during `initState`.
  bool get showLoadingWhilePreloadingWebFonts => true;

  /// Whether save/share status strings should refer to downloading a file
  /// (Desktop/Web) instead of saving to the mobile photo gallery.
  bool get useDownloadStatusMessages =>
      kIsWeb ||
      (!kIsWeb && (Platform.isWindows || Platform.isLinux || Platform.isMacOS));

  final GlobalKey repaintKey = GlobalKey();
  final ScrollController scrollController = ScrollController();

  late int _initialSurahNumber;
  late int surahNumber;
  late int startAyah;
  late int endAyah;
  late int totalAyahsInSurah;
  int _verseDataLoadGen = 0;
  String? _loadedCardDataKey;

  int selectedThemeIndex = 0;
  bool includeTafsir = false;
  bool includeTranslation = false;
  late ShareFormat selectedFormat;
  bool isSharing = false;
  bool isSaving = false;
  String verseTextUthmani = '';
  bool isLoadingText = false;
  String tafsirText = '';
  String translationText = '';
  bool isLoadingTafsir = false;
  bool isLoadingTranslation = false;

  Uint8List? pageSnapshot;
  bool isCapturingSnapshot = false;
  int? _capturedSnapshotPage;
  int? _capturingSnapshotPage;
  int _snapshotCaptureGen = 0;
  bool _hasUserChangedVerseSelection = false;
  String? statusMessage;

  bool get isFullPageActionDisabled =>
      selectedFormat == ShareFormat.fullPage &&
      (isCapturingSnapshot || pageSnapshot == null);

  void markVerseSelectionChanged() {
    _hasUserChangedVerseSelection = true;
  }
  bool isSuccessStatus = true;
  List<TextSpan> qcfSpans = [];

  bool isExportDialogOpen = false;
  BuildContext? _dialogContext;

  VerseCardTheme get activeTheme => VerseCardTheme.themes[selectedThemeIndex];

  @override
  void initState() {
    super.initState();
    selectedFormat = initialShareFormat;
    selectedThemeIndex = _getInitialThemeIndex();
    _initialSurahNumber =
        (int.tryParse(initialVerse.verseKey.split(':')[0]) ?? 1).clamp(1, 114);
    surahNumber = _initialSurahNumber;
    startAyah = initialVerse.verseNumber;
    endAyah = initialVerse.verseNumber;
    totalAyahsInSurah = QuranMetadata.getVerseCountForSurah(surahNumber);
    _loadedCardDataKey = '$surahNumber:$startAyah-$endAyah';

    final cleanVerseText = VerseCardTextUtils.cleanTextForSharing(
      initialVerse.textUthmani,
    );
    final arabicAyahNum = VerseCardTextUtils.toArabicDigits(
      initialVerse.verseNumber,
    );
    verseTextUthmani = '$cleanVerseText ﴿$arabicAyahNum﴾';

    final pageNum = initialPageNumber;
    if (pageNum != null && initialVerse.words.isNotEmpty) {
      final entries = initialVerse.words.map((w) {
        final effectivePage = w.pageNumber > 0 ? w.pageNumber : pageNum;
        final glyph = w.code.isNotEmpty ? w.code : w.textUthmani;
        return (glyph: glyph, page: effectivePage);
      }).toList();
      qcfSpans = VerseCardTextUtils.buildQcfSpans(entries: entries);
      final distinctPages = <int>{pageNum, for (final e in entries) e.page};

      final initGen = _verseDataLoadGen;
      if (!showLoadingWhilePreloadingWebFonts) {
        Future.wait(distinctPages.map(QuranFontService.ensurePageFontLoaded))
            .then((_) {
              if (mounted && initGen == _verseDataLoadGen) setState(() {});
            });
        isLoadingText = false;
      } else {
        final missingWebPages = kIsWeb
            ? distinctPages
                  .where((p) => !QuranFontService.isPageFontLoaded(p))
                  .toList()
            : const <int>[];
        if (missingWebPages.isNotEmpty) {
          isLoadingText = true;
          Future.wait(
            missingWebPages.map(QuranFontService.ensurePageFontLoaded),
          ).then((_) {
            if (mounted && initGen == _verseDataLoadGen) {
              setState(() => isLoadingText = false);
            }
          });
        } else {
          isLoadingText = false;
        }
      }
    } else {
      isLoadingText = false;
      _loadVerseTextAndFont(null, gen: _verseDataLoadGen);
    }

    final initialTrans = initialTranslationText;
    if (initialTrans != null && initialTrans.trim().isNotEmpty) {
      translationText = ArabicTextUtils.cleanTafsirOrHtml(initialTrans.trim());
      includeTranslation = true;
    }

    if (selectedFormat == ShareFormat.fullPage) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && selectedFormat == ShareFormat.fullPage) {
          loadFullPageData();
        }
      });
    }
  }

  int _getInitialThemeIndex() {
    try {
      final settingsState = context.read<SettingsBloc>().state;
      final activeThemeId = settingsState.effectiveMushafTheme.id;
      final idx = VerseCardTheme.themes.indexWhere(
        (t) => t.id == activeThemeId,
      );
      return idx != -1 ? idx : 0;
    } catch (_) {
      return 0;
    }
  }

  @override
  void dispose() {
    scrollController.dispose();
    super.dispose();
  }

  void clearStatusBanner() {
    if (statusMessage != null) {
      setState(() => statusMessage = null);
    }
  }

  void dismissExportDialog() {
    if (isExportDialogOpen &&
        _dialogContext != null &&
        _dialogContext!.mounted) {
      isExportDialogOpen = false;
      Navigator.of(_dialogContext!, rootNavigator: true).pop();
      _dialogContext = null;
    }
  }

  void showExportDialog(BuildContext context, VideoStudioBloc bloc) {
    if (isExportDialogOpen) return;
    isExportDialogOpen = true;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogCtx) {
        _dialogContext = dialogCtx;
        return BlocProvider.value(
          value: bloc,
          child: BlocBuilder<VideoStudioBloc, VideoStudioState>(
            buildWhen: (prev, curr) => prev.exportProgress != curr.exportProgress,
            builder: (context, state) {
              return VideoExportProgressDialog(
                progress: state.exportProgress,
                onCancel: () {
                  dismissExportDialog();
                  bloc.add(const VideoStudioExportCancelled());
                },
                onDismiss: () {
                  dismissExportDialog();
                },
              );
            },
          ),
        );
      },
    ).then((_) {
      isExportDialogOpen = false;
      _dialogContext = null;
    });
  }

  void changeSurah(int newSurahNumber) {
    final safeSurah = newSurahNumber.clamp(1, 114);
    if (safeSurah == surahNumber) return;

    final nextTotalAyahs = QuranMetadata.getVerseCountForSurah(safeSurah);
    _verseDataLoadGen++;
    _snapshotCaptureGen++;
    _hasUserChangedVerseSelection = true;
    _loadedCardDataKey = null;
    _capturedSnapshotPage = null;
    _capturingSnapshotPage = null;

    setState(() {
      surahNumber = safeSurah;
      startAyah = 1;
      endAyah = 1;
      totalAyahsInSurah = nextTotalAyahs;
      qcfSpans = [];
      verseTextUthmani = '';
      tafsirText = '';
      translationText = '';
      pageSnapshot = null;
      isCapturingSnapshot = false;
      statusMessage = null;
    });

    if (selectedFormat == ShareFormat.video) {
      context.read<VideoStudioBloc>().add(
        VideoStudioVerseRangeChanged(
          surahNumber: safeSurah,
          startAyah: 1,
          endAyah: 1,
        ),
      );
    } else if (selectedFormat == ShareFormat.image ||
        selectedFormat == ShareFormat.text) {
      loadAllVerseData();
    } else if (selectedFormat == ShareFormat.fullPage) {
      loadFullPageData(forceRecapture: true);
    }
  }

  Future<void> loadAllVerseData() async {
    final int myGen = ++_verseDataLoadGen;
    final safeStart = startAyah <= endAyah ? startAyah : endAyah;
    final safeEnd = endAyah >= startAyah ? endAyah : startAyah;
    _loadedCardDataKey = '$surahNumber:$safeStart-$safeEnd';

    setState(() {
      isLoadingText = true;
      isLoadingTafsir = true;
      isLoadingTranslation = true;
    });

    try {
      final db = await DatabaseHelper().database;
      if (myGen != _verseDataLoadGen || !mounted) return;
      await Future.wait([
        _loadVerseTextAndFont(db, gen: myGen),
        _loadTafsirForRange(db, gen: myGen),
        _loadTranslationForRange(db, gen: myGen),
      ]);
    } catch (_) {
      if (mounted && myGen == _verseDataLoadGen) {
        setState(() {
          isLoadingText = false;
          isLoadingTafsir = false;
          isLoadingTranslation = false;
        });
      }
    }
  }

  Future<void> _loadVerseTextAndFont(
    Database? database, {
    required int gen,
  }) async {
    final targetSurah = surahNumber;
    final safeStart = startAyah <= endAyah ? startAyah : endAyah;
    final safeEnd = endAyah >= startAyah ? endAyah : startAyah;

    try {
      final db = database ?? await DatabaseHelper().database;
      if (gen != _verseDataLoadGen || !mounted) return;

      final verseKeys = List.generate(
        safeEnd - safeStart + 1,
        (i) => '$targetSurah:${safeStart + i}',
      );
      final placeholders = List.filled(verseKeys.length, '?').join(',');

      final searchMaps = await db.query(
        'quran_search',
        columns: ['verse_key', 'text_uthmani'],
        where: 'verse_key IN ($placeholders)',
        whereArgs: verseKeys,
      );
      if (gen != _verseDataLoadGen || !mounted) return;

      final Map<String, String> searchMap = {
        for (final row in searchMaps)
          (row['verse_key'] as String?) ?? '':
              (row['text_uthmani'] as String?) ?? '',
      };

      final List<Map<String, dynamic>> wordsMaps = await db.query(
        'quran_words',
        columns: [
          'verse_key',
          'page',
          'code_v2',
          'text_uthmani',
          'char_type_name',
        ],
        where: 'verse_key IN ($placeholders)',
        whereArgs: verseKeys,
        orderBy: 'id ASC',
      );
      if (gen != _verseDataLoadGen || !mounted) return;

      if (wordsMaps.isNotEmpty) {
        final Map<String, List<Map<String, dynamic>>> wordsByVerse = {};
        for (final row in wordsMaps) {
          final vk = (row['verse_key'] as String?) ?? '';
          wordsByVerse.putIfAbsent(vk, () => []).add(row);
        }

        final spanEntries = <({String glyph, int page})>[];
        final distinctPages = <int>{};
        final verseUthmaniList = <String>[];

        for (int i = 0; i < verseKeys.length; i++) {
          final vk = verseKeys[i];
          final currentAyahNum = safeStart + i;
          final wordsForVerse = wordsByVerse[vk];

          if (wordsForVerse != null && wordsForVerse.isNotEmpty) {
            for (final m in wordsForVerse) {
              final p = m['page'] as int? ?? 1;
              final glyph =
                  (m['code_v2'] as String?) ??
                  (m['text_uthmani'] as String?) ??
                  '';
              if (glyph.isNotEmpty) {
                distinctPages.add(p);
                spanEntries.add((glyph: glyph, page: p));
              }
            }

            final rawTextWords =
                searchMap[vk] ??
                wordsForVerse
                    .where((m) => m['char_type_name'] == 'word')
                    .map((m) => (m['text_uthmani'] as String?) ?? '')
                    .join(' ');

            final cleanVerseText = VerseCardTextUtils.cleanTextForSharing(
              rawTextWords,
            );
            final arabicAyahNum = VerseCardTextUtils.toArabicDigits(
              currentAyahNum,
            );
            verseUthmaniList.add('$cleanVerseText ﴿$arabicAyahNum﴾');
          }
        }

        await Future.wait(
          distinctPages.map(QuranFontService.ensurePageFontLoaded),
        );
        if (gen != _verseDataLoadGen || !mounted) return;

        final newSpans = VerseCardTextUtils.buildQcfSpans(entries: spanEntries);

        final combinedUthmani = verseUthmaniList.join(' ');

        if (mounted && gen == _verseDataLoadGen) {
          setState(() {
            qcfSpans = newSpans;
            verseTextUthmani = combinedUthmani;
            isLoadingText = false;
          });
        }
        return;
      }

      final fallbackList = <String>[];
      for (int i = 0; i < searchMaps.length; i++) {
        final text = (searchMaps[i]['text_uthmani'] as String?) ?? '';
        final currentAyahNum = safeStart + i;
        final cleanText = VerseCardTextUtils.cleanTextForSharing(text);
        final arabicAyahNum = VerseCardTextUtils.toArabicDigits(currentAyahNum);
        fallbackList.add('$cleanText ﴿$arabicAyahNum﴾');
      }

      if (mounted && gen == _verseDataLoadGen) {
        setState(() {
          qcfSpans = [];
          verseTextUthmani = fallbackList.join(' ');
          isLoadingText = false;
        });
      }
    } catch (_) {
      if (mounted && gen == _verseDataLoadGen) {
        setState(() => isLoadingText = false);
      }
    }
  }

  Future<void> _loadTafsirForRange(Database db, {required int gen}) async {
    final targetSurah = surahNumber;
    final safeStart = startAyah <= endAyah ? startAyah : endAyah;
    final safeEnd = endAyah >= startAyah ? endAyah : startAyah;

    try {
      final List<Map<String, dynamic>> maps = await db.query(
        'tafsir',
        columns: ['verse_key', 'text'],
        where: 'verse_key LIKE ? AND resource_id = ?',
        whereArgs: ['$targetSurah:%', 16],
        orderBy: 'rowid ASC',
      );
      if (gen != _verseDataLoadGen || !mounted) return;

      if (maps.isEmpty) {
        if (mounted && gen == _verseDataLoadGen) {
          setState(() {
            tafsirText = '';
            isLoadingTafsir = false;
          });
        }
        return;
      }

      final Map<int, String> tafsirMap = {};
      final List<int> directAyahs = [];
      for (final row in maps) {
        final vk = (row['verse_key'] as String?) ?? '';
        final parts = vk.split(':');
        if (parts.length == 2) {
          final ayahNum = int.tryParse(parts[1]);
          final rawText = (row['text'] as String?)?.trim() ?? '';
          final cleanText = ArabicTextUtils.cleanTafsirOrHtml(rawText);
          if (ayahNum != null && cleanText.isNotEmpty) {
            tafsirMap[ayahNum] = cleanText;
            directAyahs.add(ayahNum);
          }
        }
      }
      directAyahs.sort();

      final List<String> resultSegments = [];
      String lastGroupText = '';

      for (int ayah = safeStart; ayah <= safeEnd; ayah++) {
        final rootAyah = directAyahs.isNotEmpty
            ? directAyahs.lastWhere((a) => a <= ayah, orElse: () => ayah)
            : ayah;

        final verseTafsir = tafsirMap[rootAyah] ?? '';

        if (verseTafsir.trim().isNotEmpty &&
            verseTafsir.trim() != lastGroupText.trim()) {
          resultSegments.add(verseTafsir.trim());
          lastGroupText = verseTafsir.trim();
        }
      }

      final combinedTafsir = resultSegments.join('\n\n');

      if (mounted && gen == _verseDataLoadGen) {
        setState(() {
          tafsirText = combinedTafsir;
          isLoadingTafsir = false;
        });
      }
    } catch (_) {
      if (mounted && gen == _verseDataLoadGen) {
        setState(() {
          tafsirText = '';
          isLoadingTafsir = false;
        });
      }
    }
  }

  Future<void> _loadTranslationForRange(Database db, {required int gen}) async {
    final targetSurah = surahNumber;
    final safeStart = startAyah <= endAyah ? startAyah : endAyah;
    final safeEnd = endAyah >= startAyah ? endAyah : startAyah;

    try {
      final lang = Localizations.localeOf(context).languageCode;
      final translationResourceId =
          QuranConstants.defaultTranslationIdForLocale(lang);

      final List<Map<String, dynamic>> maps = await db.query(
        'translation',
        columns: ['verse_key', 'text'],
        where: 'verse_key LIKE ? AND resource_id = ?',
        whereArgs: ['$targetSurah:%', translationResourceId],
        orderBy: 'rowid ASC',
      );
      if (gen != _verseDataLoadGen || !mounted) return;

      final isOriginalSingleVerse =
          targetSurah == _initialSurahNumber &&
          safeStart == initialVerse.verseNumber &&
          safeEnd == initialVerse.verseNumber;
      final fallbackTranslation = isOriginalSingleVerse
          ? ArabicTextUtils.cleanTafsirOrHtml(initialTranslationText ?? '')
          : '';

      if (maps.isEmpty) {
        if (mounted && gen == _verseDataLoadGen) {
          setState(() {
            translationText = fallbackTranslation;
            isLoadingTranslation = false;
          });
        }
        return;
      }

      final Map<int, String> translationMap = {};
      final List<int> directAyahs = [];
      for (final row in maps) {
        final vk = (row['verse_key'] as String?) ?? '';
        final parts = vk.split(':');
        if (parts.length == 2) {
          final ayahNum = int.tryParse(parts[1]);
          final rawText = (row['text'] as String?)?.trim() ?? '';
          final cleanText = ArabicTextUtils.cleanTafsirOrHtml(rawText);
          if (ayahNum != null && cleanText.isNotEmpty) {
            translationMap[ayahNum] = cleanText;
            directAyahs.add(ayahNum);
          }
        }
      }
      directAyahs.sort();

      final List<String> resultSegments = [];
      String lastGroupText = '';

      for (int ayah = safeStart; ayah <= safeEnd; ayah++) {
        final rootAyah = directAyahs.isNotEmpty
            ? directAyahs.lastWhere((a) => a <= ayah, orElse: () => ayah)
            : ayah;

        final verseTranslation = translationMap[rootAyah] ?? '';

        if (verseTranslation.trim().isNotEmpty &&
            verseTranslation.trim() != lastGroupText.trim()) {
          resultSegments.add(verseTranslation.trim());
          lastGroupText = verseTranslation.trim();
        }
      }

      final combinedTranslation = resultSegments.isNotEmpty
          ? resultSegments.join('\n\n')
          : fallbackTranslation;

      if (mounted && gen == _verseDataLoadGen) {
        setState(() {
          translationText = combinedTranslation;
          isLoadingTranslation = false;
        });
      }
    } catch (_) {
      if (mounted && gen == _verseDataLoadGen) {
        final isOriginalSingleVerse =
            targetSurah == _initialSurahNumber &&
            safeStart == initialVerse.verseNumber &&
            safeEnd == initialVerse.verseNumber;
        setState(() {
          translationText = isOriginalSingleVerse
              ? ArabicTextUtils.cleanTafsirOrHtml(initialTranslationText ?? '')
              : '';
          isLoadingTranslation = false;
        });
      }
    }
  }

  /// Resolves the Mushaf page number corresponding to the currently selected
  /// Surah and starting Ayah. Preserves [initialPageNumber] when the user has
  /// not changed the initial verse so page-boundary verses capture their exact
  /// tapped page.
  int resolveTargetFullPageNumber() {
    if (surahNumber != _initialSurahNumber ||
        startAyah != initialVerse.verseNumber) {
      _hasUserChangedVerseSelection = true;
    }
    if (!_hasUserChangedVerseSelection &&
        initialPageNumber != null &&
        initialPageNumber! >= 1 &&
        initialPageNumber! <= QuranConstants.totalPages) {
      return initialPageNumber!;
    }
    return QuranMetadata.getPageNumberForAyah(surahNumber, startAyah);
  }

  Future<void> loadFullPageData({bool forceRecapture = false}) async {
    final targetPage = resolveTargetFullPageNumber();
    if (!forceRecapture &&
        pageSnapshot != null &&
        _capturedSnapshotPage == targetPage) {
      return;
    }
    if (!forceRecapture &&
        isCapturingSnapshot &&
        _capturingSnapshotPage == targetPage) {
      return;
    }

    final int gen = ++_snapshotCaptureGen;
    _capturingSnapshotPage = targetPage;

    setState(() {
      if (_capturedSnapshotPage != targetPage) {
        pageSnapshot = null;
        _capturedSnapshotPage = null;
      }
      isCapturingSnapshot = true;
    });

    try {
      Uint8List? capturedBytes;

      // Fast path: reuse the live Mushaf page RepaintBoundary ONLY when the
      // target page matches the page that opened this sheet and is mounted.
      final canUseLiveKey =
          initialPageNumber != null && targetPage == initialPageNumber;
      final liveKey = canUseLiveKey
          ? (initialPageRepaintKey ?? QuranPageRepaintRegistry.currentPageKey)
          : null;

      if (liveKey != null && liveKey.currentContext != null) {
        for (int attempt = 0; attempt < 2; attempt++) {
          await Future.delayed(Duration(milliseconds: 60 + (attempt * 60)));
          if (!mounted || gen != _snapshotCaptureGen) return;
          final bytes = await VerseCardImageExporter.captureCardPng(
            repaintKey: liveKey,
            backgroundColor: activeTheme.backgroundColor,
          );
          if (bytes != null) {
            capturedBytes = bytes;
            break;
          }
        }
      }

      // Offscreen fallback & arbitrary-page path: works when opened from the
      // drawer (no live key) or when the user changed Surah/Ayah to another page.
      if (capturedBytes == null && mounted && gen == _snapshotCaptureGen) {
        capturedBytes = await MushafPageSnapshotService.capturePage(
          context,
          pageNumber: targetPage,
          fallbackBackgroundColor: activeTheme.backgroundColor,
          isCancelled: () => !mounted || gen != _snapshotCaptureGen,
        );
      }

      if (mounted && gen == _snapshotCaptureGen) {
        setState(() {
          pageSnapshot = capturedBytes;
          _capturedSnapshotPage = capturedBytes != null ? targetPage : null;
          _capturingSnapshotPage = null;
          isCapturingSnapshot = false;
        });
      }
    } catch (_) {
      if (mounted && gen == _snapshotCaptureGen) {
        setState(() {
          _capturingSnapshotPage = null;
          isCapturingSnapshot = false;
        });
      }
    }
  }

  String _imageErrorMessage(AppLocalizations l10n) => useDownloadStatusMessages
      ? l10n.verseCardImageDownloadedError
      : l10n.verseCardImageSavedGalleryError;

  String _imageSuccessMessage(AppLocalizations l10n) =>
      useDownloadStatusMessages
      ? l10n.verseCardImageDownloadedSuccess
      : l10n.verseCardImageSavedGallerySuccess;

  Future<void> shareCard() async {
    if (isSharing || isSaving || isFullPageActionDisabled) return;
    setState(() {
      isSharing = true;
      statusMessage = null;
    });

    try {
      final imageBytes = await VerseCardImageExporter.captureCardPng(
        repaintKey: repaintKey,
        backgroundColor: activeTheme.backgroundColor,
      );
      if (imageBytes == null) {
        if (mounted) {
          final l10n = AppLocalizations.of(context)!;
          setState(() {
            statusMessage = _imageErrorMessage(l10n);
            isSuccessStatus = false;
            isSharing = false;
          });
        }
        return;
      }
      if (!mounted) return;

      final isFullPage = selectedFormat == ShareFormat.fullPage;
      await VerseCardImageExporter.shareCard(
        context: context,
        imageBytes: imageBytes,
        surahNumber: surahNumber,
        startAyah: startAyah,
        endAyah: isFullPage ? startAyah : endAyah,
        fallbackText: verseTextUthmani,
      );
    } catch (_) {
      if (mounted) {
        final l10n = AppLocalizations.of(context)!;
        setState(() {
          statusMessage = _imageErrorMessage(l10n);
          isSuccessStatus = false;
        });
      }
    } finally {
      if (mounted) setState(() => isSharing = false);
    }
  }

  Future<void> saveCardImage() async {
    if (isSaving || isSharing || isFullPageActionDisabled) return;
    setState(() {
      isSaving = true;
      statusMessage = null;
    });

    try {
      final imageBytes = await VerseCardImageExporter.captureCardPng(
        repaintKey: repaintKey,
        backgroundColor: activeTheme.backgroundColor,
      );
      if (imageBytes == null) {
        if (mounted) {
          final l10n = AppLocalizations.of(context)!;
          setState(() {
            statusMessage = _imageErrorMessage(l10n);
            isSuccessStatus = false;
            isSaving = false;
          });
        }
        return;
      }
      if (!mounted) return;

      final isFullPage = selectedFormat == ShareFormat.fullPage;
      final success = await VerseCardImageExporter.saveCardImage(
        imageBytes: imageBytes,
        surahNumber: surahNumber,
        startAyah: startAyah,
        endAyah: isFullPage ? startAyah : endAyah,
      );

      if (mounted && success != null) {
        final l10n = AppLocalizations.of(context)!;
        setState(() {
          statusMessage = success
              ? _imageSuccessMessage(l10n)
              : _imageErrorMessage(l10n);
          isSuccessStatus = success;
        });
      }
    } catch (_) {
      if (mounted) {
        final l10n = AppLocalizations.of(context)!;
        setState(() {
          statusMessage = _imageErrorMessage(l10n);
          isSuccessStatus = false;
        });
      }
    } finally {
      if (mounted) setState(() => isSaving = false);
    }
  }

  void handleFormatChanged(ShareFormat newFormat, VideoStudioState videoState) {
    if (selectedFormat == newFormat) return;
    final previousFormat = selectedFormat;
    if (previousFormat == ShareFormat.video) {
      context.read<VideoStudioBloc>().add(const VideoStudioPlaybackReset());
    } else if (previousFormat == ShareFormat.fullPage && isCapturingSnapshot) {
      _snapshotCaptureGen++;
      _capturingSnapshotPage = null;
      isCapturingSnapshot = false;
    }

    int nextEnd = endAyah;
    bool shouldReloadCardData = false;

    if (newFormat == ShareFormat.image || newFormat == ShareFormat.text) {
      final targetKey = '$surahNumber:$startAyah-$endAyah';
      if (_loadedCardDataKey != targetKey || verseTextUthmani.isEmpty) {
        shouldReloadCardData = true;
      }
    } else if (newFormat == ShareFormat.video) {
      final maxVideoEnd = (startAyah + 9).clamp(1, totalAyahsInSurah);
      final targetVideoEnd = endAyah.clamp(startAyah, maxVideoEnd);
      if (videoState.config.surahNumber != surahNumber ||
          videoState.config.startAyah != startAyah ||
          videoState.config.endAyah != targetVideoEnd) {
        context.read<VideoStudioBloc>().add(
          VideoStudioVerseRangeChanged(
            surahNumber: surahNumber,
            startAyah: startAyah,
            endAyah: targetVideoEnd,
          ),
        );
      }
      nextEnd = targetVideoEnd;
    }

    setState(() {
      selectedFormat = newFormat;
      endAyah = nextEnd;
      if (shouldReloadCardData) {
        tafsirText = '';
        translationText = '';
      }
      statusMessage = null;
    });

    if (shouldReloadCardData) {
      loadAllVerseData();
    } else if (newFormat == ShareFormat.fullPage) {
      loadFullPageData();
    }
  }

  Future<void> copyTextToClipboard(BuildContext context) async {
    final text = VerseCardImageExporter.getFormattedShareText(
      context: context,
      surahNumber: surahNumber,
      startAyah: startAyah,
      endAyah: endAyah,
      verseTextUthmani: verseTextUthmani,
      includeTafsir: includeTafsir,
      tafsirText: tafsirText,
      includeTranslation: includeTranslation,
      translationText: translationText,
    );
    await Clipboard.setData(ClipboardData(text: text));
    HapticFeedback.lightImpact();

    if (mounted) {
      setState(() {
        statusMessage = AppLocalizations.of(context)!.verseCardCopiedSuccess;
        isSuccessStatus = true;
      });
    }
  }

  String getDynamicSheetTitle(AppLocalizations l10n) {
    switch (selectedFormat) {
      case ShareFormat.video:
        return l10n.videoStudioTitle;
      case ShareFormat.image:
        return l10n.verseCardTitleImage;
      case ShareFormat.text:
        return l10n.verseCardTitleText;
      case ShareFormat.fullPage:
        return l10n.verseCardTitleFullPage;
    }
  }
}
