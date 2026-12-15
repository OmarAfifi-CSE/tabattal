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

  late int startAyah;
  late int endAyah;
  late int totalAyahsInSurah;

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
  String? statusMessage;
  bool isSuccessStatus = true;
  List<TextSpan> qcfSpans = [];

  bool isExportDialogOpen = false;
  BuildContext? _dialogContext;

  VerseCardTheme get activeTheme => VerseCardTheme.themes[selectedThemeIndex];
  int get surahNumber => int.tryParse(initialVerse.verseKey.split(':')[0]) ?? 1;

  @override
  void initState() {
    super.initState();
    selectedFormat = initialShareFormat;
    selectedThemeIndex = _getInitialThemeIndex();
    startAyah = initialVerse.verseNumber;
    endAyah = initialVerse.verseNumber;
    totalAyahsInSurah = QuranMetadata.getVerseCountForSurah(surahNumber);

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

      if (!showLoadingWhilePreloadingWebFonts) {
        Future.wait(distinctPages.map(QuranFontService.ensurePageFontLoaded))
            .then((_) {
              if (mounted) setState(() {});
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
            if (mounted) setState(() => isLoadingText = false);
          });
        } else {
          isLoadingText = false;
        }
      }
    } else {
      isLoadingText = false;
      _loadVerseTextAndFont(null);
    }

    final initialTrans = initialTranslationText;
    if (initialTrans != null && initialTrans.trim().isNotEmpty) {
      translationText = ArabicTextUtils.cleanTafsirOrHtml(initialTrans.trim());
      includeTranslation = true;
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

  Future<void> loadAllVerseData() async {
    setState(() {
      isLoadingText = true;
      isLoadingTafsir = true;
      isLoadingTranslation = true;
    });

    try {
      final db = await DatabaseHelper().database;
      await Future.wait([
        _loadVerseTextAndFont(db),
        _loadTafsirForRange(db),
        _loadTranslationForRange(db),
      ]);
    } catch (_) {
      if (mounted) {
        setState(() {
          isLoadingText = false;
          isLoadingTafsir = false;
          isLoadingTranslation = false;
        });
      }
    }
  }

  Future<void> _loadVerseTextAndFont(Database? database) async {
    try {
      final db = database ?? await DatabaseHelper().database;

      final safeStart = startAyah <= endAyah ? startAyah : endAyah;
      final safeEnd = endAyah >= startAyah ? endAyah : startAyah;

      final verseKeys = List.generate(
        safeEnd - safeStart + 1,
        (i) => '$surahNumber:${safeStart + i}',
      );
      final placeholders = List.filled(verseKeys.length, '?').join(',');

      final searchMaps = await db.query(
        'quran_search',
        columns: ['verse_key', 'text_uthmani'],
        where: 'verse_key IN ($placeholders)',
        whereArgs: verseKeys,
      );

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
        final newSpans = VerseCardTextUtils.buildQcfSpans(entries: spanEntries);

        final combinedUthmani = verseUthmaniList.join(' ');

        if (mounted) {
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

      if (mounted) {
        setState(() {
          qcfSpans = [];
          verseTextUthmani = fallbackList.join(' ');
          isLoadingText = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => isLoadingText = false);
      }
    }
  }

  Future<void> _loadTafsirForRange(Database db) async {
    try {
      final safeStart = startAyah <= endAyah ? startAyah : endAyah;
      final safeEnd = endAyah >= startAyah ? endAyah : startAyah;

      final List<Map<String, dynamic>> maps = await db.query(
        'tafsir',
        columns: ['verse_key', 'text'],
        where: 'verse_key LIKE ? AND resource_id = ?',
        whereArgs: ['$surahNumber:%', 16],
        orderBy: 'rowid ASC',
      );

      if (maps.isEmpty) {
        if (mounted) {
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

      if (mounted) {
        setState(() {
          tafsirText = combinedTafsir;
          isLoadingTafsir = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          tafsirText = '';
          isLoadingTafsir = false;
        });
      }
    }
  }

  Future<void> _loadTranslationForRange(Database db) async {
    try {
      final safeStart = startAyah <= endAyah ? startAyah : endAyah;
      final safeEnd = endAyah >= startAyah ? endAyah : startAyah;

      final lang = Localizations.localeOf(context).languageCode;
      final translationResourceId =
          QuranConstants.defaultTranslationIdForLocale(lang);

      final List<Map<String, dynamic>> maps = await db.query(
        'translation',
        columns: ['verse_key', 'text'],
        where: 'verse_key LIKE ? AND resource_id = ?',
        whereArgs: ['$surahNumber:%', translationResourceId],
        orderBy: 'rowid ASC',
      );

      final isOriginalSingleVerse =
          safeStart == initialVerse.verseNumber &&
          safeEnd == initialVerse.verseNumber;
      final fallbackTranslation = isOriginalSingleVerse
          ? ArabicTextUtils.cleanTafsirOrHtml(initialTranslationText ?? '')
          : '';

      if (maps.isEmpty) {
        if (mounted) {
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

      if (mounted) {
        setState(() {
          translationText = combinedTranslation;
          isLoadingTranslation = false;
        });
      }
    } catch (_) {
      if (mounted) {
        final isOriginalSingleVerse =
            startAyah == initialVerse.verseNumber &&
            endAyah == initialVerse.verseNumber;
        setState(() {
          translationText = isOriginalSingleVerse
              ? ArabicTextUtils.cleanTafsirOrHtml(initialTranslationText ?? '')
              : '';
          isLoadingTranslation = false;
        });
      }
    }
  }

  Future<void> loadFullPageData() async {
    if (isCapturingSnapshot) return;
    setState(() => isCapturingSnapshot = true);

    try {
      final key =
          initialPageRepaintKey ?? QuranPageRepaintRegistry.currentPageKey;
      if (key == null) {
        if (mounted) setState(() => isCapturingSnapshot = false);
        return;
      }

      Uint8List? capturedBytes;
      for (int attempt = 0; attempt < 3; attempt++) {
        await Future.delayed(Duration(milliseconds: 60 + (attempt * 60)));
        final bytes = await VerseCardImageExporter.captureCardPng(
          repaintKey: key,
          backgroundColor: activeTheme.backgroundColor,
        );
        if (bytes != null) {
          capturedBytes = bytes;
          break;
        }
      }

      if (mounted) {
        setState(() {
          pageSnapshot = capturedBytes;
          isCapturingSnapshot = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => isCapturingSnapshot = false);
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
    if (isSharing || isSaving) return;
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

      await VerseCardImageExporter.shareCard(
        context: context,
        imageBytes: imageBytes,
        surahNumber: surahNumber,
        startAyah: startAyah,
        endAyah: endAyah,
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
    if (isSaving || isSharing) return;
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

      final success = await VerseCardImageExporter.saveCardImage(
        imageBytes: imageBytes,
        surahNumber: surahNumber,
        startAyah: startAyah,
        endAyah: endAyah,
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
    }

    int nextStart = startAyah;
    int nextEnd = endAyah;
    bool shouldReloadCardData = false;

    if (previousFormat == ShareFormat.video &&
        (newFormat == ShareFormat.image || newFormat == ShareFormat.text)) {
      nextStart = videoState.config.startAyah;
      nextEnd = videoState.config.endAyah;
      shouldReloadCardData = true;
    } else if (newFormat == ShareFormat.video) {
      final maxVideoEnd = (startAyah + 9).clamp(1, totalAyahsInSurah);
      final targetVideoEnd = endAyah.clamp(startAyah, maxVideoEnd);
      if (videoState.config.startAyah != startAyah ||
          videoState.config.endAyah != targetVideoEnd) {
        context.read<VideoStudioBloc>().add(
          VideoStudioVerseRangeChanged(
            startAyah: startAyah,
            endAyah: targetVideoEnd,
          ),
        );
      }
      nextEnd = targetVideoEnd;
    }

    setState(() {
      selectedFormat = newFormat;
      startAyah = nextStart;
      endAyah = nextEnd;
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
