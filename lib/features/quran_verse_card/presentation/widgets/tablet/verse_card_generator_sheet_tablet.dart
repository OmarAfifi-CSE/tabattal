import 'dart:async';
import 'dart:io' show Platform;

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite/sqflite.dart';

import '../../../../../core/bloc/volume/app_volume_cubit.dart';
import '../../../../../core/constants/quran_constants.dart';
import '../../../../../core/constants/quran_metadata.dart';
import '../../../../../core/database/database_helper.dart';
import '../../../../../core/services/quran_font_service.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/utils/arabic_text_utils.dart';
import '../../../../../l10n/app_localizations.dart';
import '../../../../quran_audio/presentation/bloc/audio_bloc.dart';
import '../../../../quran_audio/presentation/bloc/audio_event.dart';
import '../../../../quran_reader/data/models/verse_model.dart';
import '../../../../quran_video_studio/data/repositories/video_studio_repository_impl.dart';
import '../../../../quran_video_studio/data/services/video_export_service.dart';
import '../../../../quran_video_studio/domain/entities/video_enums.dart';
import '../../../../quran_video_studio/domain/entities/video_project_config.dart';
import '../../../../quran_video_studio/presentation/bloc/video_studio_bloc.dart';
import '../../../../quran_video_studio/presentation/bloc/video_studio_event.dart';
import '../../../../quran_video_studio/presentation/bloc/video_studio_state.dart';
import '../../../../quran_video_studio/presentation/utils/video_studio_error_helper.dart';
import '../../../../quran_video_studio/presentation/widgets/shared/video_background_player_view.dart';
import '../../../../quran_video_studio/presentation/widgets/shared/video_export_progress_dialog.dart';
import '../../../../quran_video_studio/presentation/widgets/shared/video_frame_painter.dart';
import '../../../../quran_video_studio/presentation/widgets/shared/video_fullscreen_preview_modal.dart';
import '../../../../quran_video_studio/presentation/widgets/shared/video_timeline_scrubber.dart';
import '../../../../quran_video_studio/presentation/widgets/tablet/video_aspect_ratio_bar_tablet.dart';
import '../../../../quran_video_studio/presentation/widgets/tablet/video_background_selector_tablet.dart';
import '../../../../quran_video_studio/presentation/widgets/tablet/video_options_selector_tablet.dart';
import '../../../../quran_video_studio/presentation/widgets/tablet/video_range_picker_tablet.dart';
import '../../../../quran_video_studio/presentation/widgets/tablet/video_reciter_selector_tablet.dart';
import '../../../../quran_video_studio/presentation/widgets/tablet/video_theme_selector_tablet.dart';
import '../../../../settings/presentation/bloc/settings_bloc.dart';
import '../shared/helpers/verse_card_text_utils.dart';
import '../shared/models/verse_card_theme.dart';
import '../shared/services/verse_card_image_exporter.dart';
import '../shared/widgets/verse_card_content_preview.dart';
import '../shared/widgets/verse_card_full_page_preview.dart';
import '../shared/widgets/verse_card_options_bar.dart';
import '../shared/widgets/verse_card_range_picker.dart';
import '../shared/widgets/verse_card_text_preview.dart';
import '../shared/widgets/verse_card_theme_selector.dart';

// Re-export models for external consumers
export '../shared/models/verse_card_theme.dart';

/// Shows the dedicated Verse Card & Video Studio modal dialog for tablet.
void showVerseCardGeneratorModalTablet(
  BuildContext context, {
  required VerseModel verse,
  String? tafsirText,
  String? translationText,
  GlobalKey? pageRepaintKey,
  int? pageNumber,
  ShareFormat initialFormat = ShareFormat.video,
  List<VerseModel>? initialVerses,
}) {
  try {
    context.read<AudioBloc>().add(const PauseAudio());
  } catch (_) {}

  final screenW = MediaQuery.sizeOf(context).width;
  final screenH = MediaQuery.sizeOf(context).height;
  final isLandscape = screenW > screenH;
  final maxDialogW = isLandscape
      ? (screenW * 0.96).clamp(880.0, 1180.0)
      : (screenW * 0.88).clamp(600.0, 720.0);
  final maxDialogH = isLandscape
      ? (screenH * 0.95).clamp(600.0, 820.0)
      : (screenH * 0.92).clamp(720.0, 940.0);

  showDialog(
    context: context,
    builder: (ctx) => Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: EdgeInsets.symmetric(
        horizontal: (isLandscape ? 12.0 : 20.0).w,
        vertical: (isLandscape ? 10.0 : 18.0).h,
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: maxDialogW,
          maxHeight: maxDialogH,
        ),
        child: VerseCardGeneratorSheetTablet(
          verse: verse,
          tafsirText: tafsirText,
          translationText: translationText,
          pageRepaintKey: pageRepaintKey,
          pageNumber: pageNumber,
          initialFormat: initialFormat,
          initialVerses: initialVerses,
        ),
      ),
    ),
  );
}

class VerseCardGeneratorSheetTablet extends StatelessWidget {
  final VerseModel verse;
  final String? tafsirText;
  final String? translationText;
  final GlobalKey? pageRepaintKey;
  final int? pageNumber;
  final ShareFormat initialFormat;
  final List<VerseModel>? initialVerses;

  const VerseCardGeneratorSheetTablet({
    super.key,
    required this.verse,
    this.tafsirText,
    this.translationText,
    this.pageRepaintKey,
    this.pageNumber,
    this.initialFormat = ShareFormat.video,
    this.initialVerses,
  });

  @override
  Widget build(BuildContext context) {
    final surahNum = int.tryParse(verse.verseKey.split(':')[0]) ?? 1;
    final langCode = Localizations.localeOf(context).languageCode;
    return BlocProvider(
      create: (context) {
        AppVolumeCubit? volumeCubit;
        try {
          volumeCubit = context.read<AppVolumeCubit>();
        } catch (_) {}
        return VideoStudioBloc(
          repository: VideoStudioRepositoryImpl(),
          initialConfig: VideoProjectConfig(
            surahNumber: surahNum,
            startAyah: verse.verseNumber,
            endAyah: verse.verseNumber,
            languageCode: langCode,
            isEnglish: langCode == 'en',
          ),
          appVolumeCubit: volumeCubit,
        )..add(
          VideoStudioInitRequested(
            surahNumber: surahNum,
            startAyah: verse.verseNumber,
            endAyah: verse.verseNumber,
            verses: initialVerses ?? [verse],
          ),
        );
      },
      child: _VerseCardGeneratorSheetTabletContent(
        verse: verse,
        tafsirText: tafsirText,
        translationText: translationText,
        pageRepaintKey: pageRepaintKey,
        pageNumber: pageNumber,
        initialFormat: initialFormat,
      ),
    );
  }
}

class _VerseCardGeneratorSheetTabletContent extends StatefulWidget {
  final VerseModel verse;
  final String? tafsirText;
  final String? translationText;
  final GlobalKey? pageRepaintKey;
  final int? pageNumber;
  final ShareFormat initialFormat;

  const _VerseCardGeneratorSheetTabletContent({
    required this.verse,
    this.tafsirText,
    this.translationText,
    this.pageRepaintKey,
    this.pageNumber,
    required this.initialFormat,
  });

  @override
  State<_VerseCardGeneratorSheetTabletContent> createState() =>
      _VerseCardGeneratorSheetTabletContentState();
}

class _VerseCardGeneratorSheetTabletContentState
    extends State<_VerseCardGeneratorSheetTabletContent> {
  final GlobalKey _repaintKey = GlobalKey();
  final ScrollController _scrollController = ScrollController();

  late int _selectedThemeIndex;
  late int _startAyah;
  late int _endAyah;
  late int _totalAyahsInSurah;

  bool _includeTafsir = false;
  bool _includeTranslation = false;
  late ShareFormat _selectedFormat;
  bool _isSharing = false;
  bool _isSaving = false;
  String _verseTextUthmani = '';
  bool _isLoadingText = false;
  String _tafsirText = '';
  String _translationText = '';
  bool _isLoadingTafsir = false;
  bool _isLoadingTranslation = false;

  Uint8List? _pageSnapshot;
  bool _isCapturingSnapshot = false;
  String? _statusMessage;
  bool _isSuccessStatus = true;
  List<TextSpan> _qcfSpans = [];

  bool _isExportDialogOpen = false;
  BuildContext? _dialogContext;

  VerseCardTheme get _activeTheme => VerseCardTheme.themes[_selectedThemeIndex];
  int get _surahNumber =>
      int.tryParse(widget.verse.verseKey.split(':')[0]) ?? 1;

  @override
  void initState() {
    super.initState();
    _selectedFormat = widget.initialFormat;
    _selectedThemeIndex = _getInitialThemeIndex();
    _startAyah = widget.verse.verseNumber;
    _endAyah = widget.verse.verseNumber;
    _totalAyahsInSurah = QuranMetadata.getVerseCountForSurah(_surahNumber);

    final cleanVerseText = VerseCardTextUtils.cleanTextForSharing(
      widget.verse.textUthmani,
    );
    final arabicAyahNum = VerseCardTextUtils.toArabicDigits(
      widget.verse.verseNumber,
    );
    _verseTextUthmani = '$cleanVerseText ﴿$arabicAyahNum﴾';

    final pageNum = widget.pageNumber;
    if (pageNum != null && widget.verse.words.isNotEmpty) {
      final entries = widget.verse.words.map((w) {
        final effectivePage = w.pageNumber > 0 ? w.pageNumber : pageNum;
        final glyph = w.code.isNotEmpty ? w.code : w.textUthmani;
        return (glyph: glyph, page: effectivePage);
      }).toList();
      _qcfSpans = VerseCardTextUtils.buildQcfSpans(entries: entries);
      final distinctPages = <int>{pageNum, for (final e in entries) e.page};
      final missingWebPages = kIsWeb
          ? distinctPages
                .where((p) => !QuranFontService.isPageFontLoaded(p))
                .toList()
          : const <int>[];
      if (missingWebPages.isNotEmpty) {
        _isLoadingText = true;
        Future.wait(missingWebPages.map(QuranFontService.ensurePageFontLoaded))
            .then((_) {
              if (mounted) setState(() => _isLoadingText = false);
            });
      } else {
        _isLoadingText = false;
      }
    } else {
      _isLoadingText = false;
      _loadVerseTextAndFont(null);
    }

    if (widget.translationText != null &&
        widget.translationText!.trim().isNotEmpty) {
      _translationText = ArabicTextUtils.cleanTafsirOrHtml(
        widget.translationText!.trim(),
      );
      _includeTranslation = true;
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
    _scrollController.dispose();
    super.dispose();
  }

  void _clearStatusBanner() {
    if (_statusMessage != null) {
      setState(() => _statusMessage = null);
    }
  }

  void _dismissExportDialog() {
    if (_isExportDialogOpen &&
        _dialogContext != null &&
        _dialogContext!.mounted) {
      _isExportDialogOpen = false;
      Navigator.of(_dialogContext!, rootNavigator: true).pop();
      _dialogContext = null;
    }
  }

  void _showExportDialog(BuildContext context, VideoStudioBloc bloc) {
    if (_isExportDialogOpen) return;
    _isExportDialogOpen = true;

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
                  _dismissExportDialog();
                  bloc.add(const VideoStudioExportCancelled());
                },
                onDismiss: () {
                  _dismissExportDialog();
                },
              );
            },
          ),
        );
      },
    ).then((_) {
      _isExportDialogOpen = false;
      _dialogContext = null;
    });
  }

  Future<void> _loadAllVerseData() async {
    setState(() {
      _isLoadingText = true;
      _isLoadingTafsir = true;
      _isLoadingTranslation = true;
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
          _isLoadingText = false;
          _isLoadingTafsir = false;
          _isLoadingTranslation = false;
        });
      }
    }
  }

  Future<void> _loadVerseTextAndFont(Database? database) async {
    try {
      final db = database ?? await DatabaseHelper().database;

      final safeStart = _startAyah <= _endAyah ? _startAyah : _endAyah;
      final safeEnd = _endAyah >= _startAyah ? _endAyah : _startAyah;

      final verseKeys = List.generate(
        safeEnd - safeStart + 1,
        (i) => '$_surahNumber:${safeStart + i}',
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
            _qcfSpans = newSpans;
            _verseTextUthmani = combinedUthmani;
            _isLoadingText = false;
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
          _qcfSpans = [];
          _verseTextUthmani = fallbackList.join(' ');
          _isLoadingText = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _isLoadingText = false);
      }
    }
  }

  Future<void> _loadTafsirForRange(Database db) async {
    try {
      final safeStart = _startAyah <= _endAyah ? _startAyah : _endAyah;
      final safeEnd = _endAyah >= _startAyah ? _endAyah : _startAyah;

      final List<Map<String, dynamic>> maps = await db.query(
        'tafsir',
        columns: ['verse_key', 'text'],
        where: 'verse_key LIKE ? AND resource_id = ?',
        whereArgs: ['$_surahNumber:%', 16],
        orderBy: 'rowid ASC',
      );

      if (maps.isEmpty) {
        if (mounted) {
          setState(() {
            _tafsirText = '';
            _isLoadingTafsir = false;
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
          _tafsirText = combinedTafsir;
          _isLoadingTafsir = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _tafsirText = '';
          _isLoadingTafsir = false;
        });
      }
    }
  }

  Future<void> _loadTranslationForRange(Database db) async {
    try {
      final safeStart = _startAyah <= _endAyah ? _startAyah : _endAyah;
      final safeEnd = _endAyah >= _startAyah ? _endAyah : _startAyah;

      final lang = Localizations.localeOf(context).languageCode;
      final translationResourceId =
          QuranConstants.defaultTranslationIdForLocale(lang);

      final List<Map<String, dynamic>> maps = await db.query(
        'translation',
        columns: ['verse_key', 'text'],
        where: 'verse_key LIKE ? AND resource_id = ?',
        whereArgs: ['$_surahNumber:%', translationResourceId],
        orderBy: 'rowid ASC',
      );

      final isOriginalSingleVerse =
          safeStart == widget.verse.verseNumber &&
          safeEnd == widget.verse.verseNumber;
      final fallbackTranslation = isOriginalSingleVerse
          ? ArabicTextUtils.cleanTafsirOrHtml(widget.translationText ?? '')
          : '';

      if (maps.isEmpty) {
        if (mounted) {
          setState(() {
            _translationText = fallbackTranslation;
            _isLoadingTranslation = false;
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
          _translationText = combinedTranslation;
          _isLoadingTranslation = false;
        });
      }
    } catch (_) {
      if (mounted) {
        final isOriginalSingleVerse =
            _startAyah == widget.verse.verseNumber &&
            _endAyah == widget.verse.verseNumber;
        setState(() {
          _translationText = isOriginalSingleVerse
              ? ArabicTextUtils.cleanTafsirOrHtml(widget.translationText ?? '')
              : '';
          _isLoadingTranslation = false;
        });
      }
    }
  }

  Future<void> _loadFullPageData() async {
    if (_isCapturingSnapshot) return;
    setState(() => _isCapturingSnapshot = true);

    try {
      final key =
          widget.pageRepaintKey ?? QuranPageRepaintRegistry.currentPageKey;
      if (key == null) {
        if (mounted) setState(() => _isCapturingSnapshot = false);
        return;
      }

      Uint8List? capturedBytes;
      for (int attempt = 0; attempt < 3; attempt++) {
        await Future.delayed(Duration(milliseconds: 60 + (attempt * 60)));
        final bytes = await VerseCardImageExporter.captureCardPng(
          repaintKey: key,
          backgroundColor: _activeTheme.backgroundColor,
        );
        if (bytes != null) {
          capturedBytes = bytes;
          break;
        }
      }

      if (mounted) {
        setState(() {
          _pageSnapshot = capturedBytes;
          _isCapturingSnapshot = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isCapturingSnapshot = false);
    }
  }

  Future<void> _shareCard() async {
    if (_isSharing || _isSaving) return;
    setState(() {
      _isSharing = true;
      _statusMessage = null;
    });

    try {
      final imageBytes = await VerseCardImageExporter.captureCardPng(
        repaintKey: _repaintKey,
        backgroundColor: _activeTheme.backgroundColor,
      );
      if (imageBytes == null) {
        if (mounted) {
          final l10n = AppLocalizations.of(context)!;
          final isDesktopOrWeb =
              kIsWeb ||
              (!kIsWeb &&
                  (Platform.isWindows || Platform.isLinux || Platform.isMacOS));
          setState(() {
            _statusMessage = isDesktopOrWeb
                ? l10n.verseCardImageDownloadedError
                : l10n.verseCardImageSavedGalleryError;
            _isSuccessStatus = false;
            _isSharing = false;
          });
        }
        return;
      }
      if (!mounted) return;

      await VerseCardImageExporter.shareCard(
        context: context,
        imageBytes: imageBytes,
        surahNumber: _surahNumber,
        startAyah: _startAyah,
        endAyah: _endAyah,
        fallbackText: _verseTextUthmani,
      );
    } catch (_) {
      if (mounted) {
        final l10n = AppLocalizations.of(context)!;
        final isDesktopOrWeb =
            kIsWeb ||
            (!kIsWeb &&
                (Platform.isWindows || Platform.isLinux || Platform.isMacOS));
        setState(() {
          _statusMessage = isDesktopOrWeb
              ? l10n.verseCardImageDownloadedError
              : l10n.verseCardImageSavedGalleryError;
          _isSuccessStatus = false;
        });
      }
    } finally {
      if (mounted) setState(() => _isSharing = false);
    }
  }

  Future<void> _saveCardImage() async {
    if (_isSaving || _isSharing) return;
    setState(() {
      _isSaving = true;
      _statusMessage = null;
    });

    try {
      final imageBytes = await VerseCardImageExporter.captureCardPng(
        repaintKey: _repaintKey,
        backgroundColor: _activeTheme.backgroundColor,
      );
      if (imageBytes == null) {
        if (mounted) {
          final l10n = AppLocalizations.of(context)!;
          final isDesktopOrWeb =
              kIsWeb ||
              (!kIsWeb &&
                  (Platform.isWindows || Platform.isLinux || Platform.isMacOS));
          setState(() {
            _statusMessage = isDesktopOrWeb
                ? l10n.verseCardImageDownloadedError
                : l10n.verseCardImageSavedGalleryError;
            _isSuccessStatus = false;
            _isSaving = false;
          });
        }
        return;
      }
      if (!mounted) return;

      final success = await VerseCardImageExporter.saveCardImage(
        imageBytes: imageBytes,
        surahNumber: _surahNumber,
        startAyah: _startAyah,
        endAyah: _endAyah,
      );

      if (mounted && success != null) {
        final l10n = AppLocalizations.of(context)!;
        final isDesktopOrWeb =
            kIsWeb ||
            (!kIsWeb &&
                (Platform.isWindows || Platform.isLinux || Platform.isMacOS));
        setState(() {
          _statusMessage = success
              ? (isDesktopOrWeb
                    ? l10n.verseCardImageDownloadedSuccess
                    : l10n.verseCardImageSavedGallerySuccess)
              : (isDesktopOrWeb
                    ? l10n.verseCardImageDownloadedError
                    : l10n.verseCardImageSavedGalleryError);
          _isSuccessStatus = success;
        });
      }
    } catch (_) {
      if (mounted) {
        final l10n = AppLocalizations.of(context)!;
        final isDesktopOrWeb =
            kIsWeb ||
            (!kIsWeb &&
                (Platform.isWindows || Platform.isLinux || Platform.isMacOS));
        setState(() {
          _statusMessage = isDesktopOrWeb
              ? l10n.verseCardImageDownloadedError
              : l10n.verseCardImageSavedGalleryError;
          _isSuccessStatus = false;
        });
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  void _handleFormatChanged(
    ShareFormat newFormat,
    VideoStudioState videoState,
  ) {
    if (_selectedFormat == newFormat) return;
    final previousFormat = _selectedFormat;
    if (previousFormat == ShareFormat.video) {
      context.read<VideoStudioBloc>().add(const VideoStudioPlaybackReset());
    }

    int nextStart = _startAyah;
    int nextEnd = _endAyah;
    bool shouldReloadCardData = false;

    if (previousFormat == ShareFormat.video &&
        (newFormat == ShareFormat.image || newFormat == ShareFormat.text)) {
      nextStart = videoState.config.startAyah;
      nextEnd = videoState.config.endAyah;
      shouldReloadCardData = true;
    } else if (newFormat == ShareFormat.video) {
      final maxVideoEnd = (_startAyah + 9).clamp(1, _totalAyahsInSurah);
      final targetVideoEnd = _endAyah.clamp(_startAyah, maxVideoEnd);
      if (videoState.config.startAyah != _startAyah ||
          videoState.config.endAyah != targetVideoEnd) {
        context.read<VideoStudioBloc>().add(
          VideoStudioVerseRangeChanged(
            startAyah: _startAyah,
            endAyah: targetVideoEnd,
          ),
        );
      }
      nextEnd = targetVideoEnd;
    }

    setState(() {
      _selectedFormat = newFormat;
      _startAyah = nextStart;
      _endAyah = nextEnd;
      _statusMessage = null;
    });

    if (shouldReloadCardData) {
      _loadAllVerseData();
    } else if (newFormat == ShareFormat.fullPage) {
      _loadFullPageData();
    }
  }

  Future<void> _copyTextToClipboard(BuildContext context) async {
    final text = VerseCardImageExporter.getFormattedShareText(
      context: context,
      surahNumber: _surahNumber,
      startAyah: _startAyah,
      endAyah: _endAyah,
      verseTextUthmani: _verseTextUthmani,
      includeTafsir: _includeTafsir,
      tafsirText: _tafsirText,
      includeTranslation: _includeTranslation,
      translationText: _translationText,
    );
    await Clipboard.setData(ClipboardData(text: text));
    HapticFeedback.lightImpact();

    if (mounted) {
      setState(() {
        _statusMessage = AppLocalizations.of(context)!.verseCardCopiedSuccess;
        _isSuccessStatus = true;
      });
    }
  }

  String _getDynamicSheetTitle(AppLocalizations l10n) {
    switch (_selectedFormat) {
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

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final isAr = Localizations.localeOf(context).languageCode == 'ar';
    final size = MediaQuery.sizeOf(context);
    final screenW = size.width;
    final screenH = size.height;
    final maxSheetHeight = screenH * 0.92;

    return PopScope(
      canPop: true,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) {
          context.read<VideoStudioBloc>().add(
            const VideoStudioPlaybackPaused(),
          );
        }
      },
      child: BlocConsumer<VideoStudioBloc, VideoStudioState>(
        listener: (context, videoState) async {
          if (videoState.errorMessage != null &&
              videoState.errorMessage!.isNotEmpty) {
            if (_isExportDialogOpen) {
              _dismissExportDialog();
            }
            if (mounted && _selectedFormat == ShareFormat.video) {
              setState(() {
                _statusMessage = VideoStudioErrorHelper.getLocalizedError(
                  context,
                  videoState.errorMessage,
                );
                _isSuccessStatus = false;
              });
            }
          } else if (videoState.exportProgress.isRendering &&
              !_isExportDialogOpen) {
            _showExportDialog(context, context.read<VideoStudioBloc>());
          } else if (videoState.exportProgress.isCompleted &&
              _isExportDialogOpen) {
            _dismissExportDialog();

            final outputPath = videoState.exportProgress.outputPath;
            if (outputPath != null && outputPath.isNotEmpty) {
              if (videoState.pendingExportAction == VideoExportAction.share) {
                await VideoExportService.shareOutput(filePath: outputPath);
              } else {
                final surahName = QuranMetadata.getSurahName(_surahNumber);
                final suggestedName =
                    'Tabattal_${surahName}_$_startAyah-$_endAyah.mp4';
                final saved = await VideoExportService.saveVideo(
                  filePath: outputPath,
                  suggestedName: suggestedName,
                );
                if (mounted && saved != null) {
                  final isDesktopOrWeb =
                      kIsWeb ||
                      (!kIsWeb &&
                          (Platform.isWindows ||
                              Platform.isLinux ||
                              Platform.isMacOS));
                  setState(() {
                    _statusMessage = saved
                        ? (isDesktopOrWeb
                              ? l10n.videoStudioDownloadedSuccess
                              : l10n.videoStudioSavedSuccess)
                        : (isDesktopOrWeb
                              ? l10n.videoStudioDownloadedError
                              : l10n.videoStudioSavedError);
                    _isSuccessStatus = saved;
                  });
                }
              }
            }
          }
        },
        builder: (context, videoState) {
          final isLandscape = screenW > screenH;

          return Directionality(
            textDirection: isAr ? TextDirection.rtl : TextDirection.ltr,
            child: ConstrainedBox(
              constraints: BoxConstraints(maxHeight: maxSheetHeight),
              child: Container(
                decoration: BoxDecoration(
                  color: AppColors.cardCream,
                  borderRadius: BorderRadius.circular(
                    isLandscape ? 16.0 : 20.r,
                  ),
                ),
                padding: EdgeInsets.fromLTRB(
                  isLandscape ? 16.0 : 22.w,
                  isLandscape ? 10.0 : 14.h,
                  isLandscape ? 16.0 : 22.w,
                  isLandscape ? 10.0 : 22.h,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: AnimatedSwitcher(
                            duration: const Duration(milliseconds: 220),
                            reverseDuration: const Duration(milliseconds: 140),
                            switchInCurve: Curves.easeOutCubic,
                            switchOutCurve: Curves.easeInCubic,
                            layoutBuilder: (currentChild, previousChildren) {
                              return Stack(
                                alignment: AlignmentDirectional.centerStart,
                                children: <Widget>[
                                  ...previousChildren,
                                  ?currentChild,
                                ],
                              );
                            },
                            transitionBuilder: (child, animation) =>
                                FadeTransition(
                                  opacity: animation,
                                  child: child,
                                ),
                            child: Align(
                              alignment: AlignmentDirectional.centerStart,
                              key: ValueKey(_selectedFormat),
                              child: Text(
                                _getDynamicSheetTitle(l10n),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: isLandscape ? 18.0 : 22.sp,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                            ),
                          ),
                        ),
                        IconButton(
                          onPressed: () {
                            context.read<VideoStudioBloc>().add(
                              const VideoStudioPlaybackPaused(),
                            );
                            Navigator.pop(context);
                          },
                          icon: Icon(
                            Icons.close_rounded,
                            size: isLandscape ? 22.0 : 26.sp,
                          ),
                          splashRadius: 20,
                        ),
                      ],
                    ),
                    const Divider(height: 1),
                    SizedBox(height: isLandscape ? 6.0 : 10.h),

                    if (isLandscape)
                      Expanded(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // Left Column: Preview area + Video Player Controls
                            Expanded(
                              flex: 6,
                              child: Center(
                                child: SingleChildScrollView(
                                  physics: const BouncingScrollPhysics(),
                                  child: _buildPreviewArea(
                                    videoState,
                                    isLandscape: true,
                                  ),
                                ),
                              ),
                            ),
                            SizedBox(width: 12.0.w),
                            Container(
                              width: 1.w,
                              color: AppColors.divider,
                              margin: EdgeInsets.symmetric(vertical: 4.0.h),
                            ),
                            SizedBox(width: 12.0.w),
                            // Right Column: Format Selector + Dynamic Options + Action Buttons
                            Expanded(
                              flex: 5,
                              child: Column(
                                children: [
                                  Flexible(
                                    child: SingleChildScrollView(
                                      controller: _scrollController,
                                      physics: const BouncingScrollPhysics(),
                                      child: Column(
                                        children: [
                                          _VerseCardFormatSelectorTablet(
                                            selectedFormat: _selectedFormat,
                                            onFormatChanged: (newFormat) =>
                                                _handleFormatChanged(
                                                  newFormat,
                                                  videoState,
                                                ),
                                          ),
                                          AnimatedSize(
                                            duration: const Duration(
                                              milliseconds: 280,
                                            ),
                                            curve: Curves.easeInOutCubic,
                                            alignment: Alignment.topCenter,
                                            child: AnimatedSwitcher(
                                              duration: const Duration(
                                                milliseconds: 240,
                                              ),
                                              reverseDuration: const Duration(
                                                milliseconds: 160,
                                              ),
                                              switchInCurve:
                                                  Curves.easeOutCubic,
                                              switchOutCurve:
                                                  Curves.easeInCubic,
                                              child: _buildOptionsArea(
                                                videoState,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                  SizedBox(height: 10.h),
                                  _VerseCardActionButtonsTablet(
                                    selectedFormat: _selectedFormat,
                                    isSharing: _isSharing,
                                    isSaving: _isSaving,
                                    isExportingVideo:
                                        videoState.exportProgress.isRendering ||
                                        videoState.isPreparingAudio,
                                    onShare: _shareCard,
                                    onSave: _saveCardImage,
                                    onCopyText: () =>
                                        _copyTextToClipboard(context),
                                    onShareVideo: () {
                                      final bloc = context
                                          .read<VideoStudioBloc>();
                                      _showExportDialog(context, bloc);
                                      bloc.add(
                                        const VideoStudioExportStarted(
                                          action: VideoExportAction.share,
                                        ),
                                      );
                                    },
                                    onSaveVideo: () {
                                      final bloc = context
                                          .read<VideoStudioBloc>();
                                      _showExportDialog(context, bloc);
                                      bloc.add(
                                        const VideoStudioExportStarted(
                                          action:
                                              VideoExportAction.saveToGallery,
                                        ),
                                      );
                                    },
                                    statusMessage:
                                        _statusMessage ??
                                        (_selectedFormat == ShareFormat.video &&
                                                videoState.errorMessage !=
                                                    null &&
                                                videoState
                                                    .errorMessage!
                                                    .isNotEmpty
                                            ? VideoStudioErrorHelper.getLocalizedError(
                                                context,
                                                videoState.errorMessage,
                                              )
                                            : null),
                                    isSuccessStatus: _statusMessage != null
                                        ? _isSuccessStatus
                                        : false,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      )
                    else ...[
                      Flexible(
                        child: SingleChildScrollView(
                          controller: _scrollController,
                          physics: const BouncingScrollPhysics(),
                          child: Column(
                            children: [
                              // ---------------- PREVIEW AREA ----------------
                              AnimatedSize(
                                duration: const Duration(milliseconds: 280),
                                curve: Curves.easeInOutCubic,
                                alignment: Alignment.topCenter,
                                child: AnimatedSwitcher(
                                  duration: const Duration(milliseconds: 240),
                                  reverseDuration: const Duration(
                                    milliseconds: 160,
                                  ),
                                  switchInCurve: Curves.easeOutCubic,
                                  switchOutCurve: Curves.easeInCubic,
                                  layoutBuilder:
                                      (currentChild, previousChildren) {
                                        return Stack(
                                          alignment: Alignment.topCenter,
                                          children: <Widget>[
                                            ...previousChildren,
                                            ?currentChild,
                                          ],
                                        );
                                      },
                                  transitionBuilder: (child, animation) {
                                    return FadeTransition(
                                      opacity: animation,
                                      child: child,
                                    );
                                  },
                                  child: _buildPreviewArea(
                                    videoState,
                                    isLandscape: false,
                                  ),
                                ),
                              ),
                              SizedBox(height: 16.h),

                              // ---------------- FORMAT SELECTOR TABLET ----------------
                              _VerseCardFormatSelectorTablet(
                                selectedFormat: _selectedFormat,
                                onFormatChanged: (newFormat) =>
                                    _handleFormatChanged(newFormat, videoState),
                              ),

                              // ---------------- DYNAMIC OPTIONS PER FORMAT ----------------
                              AnimatedSize(
                                duration: const Duration(milliseconds: 280),
                                curve: Curves.easeInOutCubic,
                                alignment: Alignment.topCenter,
                                child: AnimatedSwitcher(
                                  duration: const Duration(milliseconds: 240),
                                  reverseDuration: const Duration(
                                    milliseconds: 160,
                                  ),
                                  switchInCurve: Curves.easeOutCubic,
                                  switchOutCurve: Curves.easeInCubic,
                                  layoutBuilder:
                                      (currentChild, previousChildren) {
                                        return Stack(
                                          alignment: Alignment.topCenter,
                                          children: <Widget>[
                                            ...previousChildren,
                                            ?currentChild,
                                          ],
                                        );
                                      },
                                  transitionBuilder: (child, animation) {
                                    return FadeTransition(
                                      opacity: animation,
                                      child: child,
                                    );
                                  },
                                  child: _buildOptionsArea(videoState),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      SizedBox(height: 16.h),

                      // ---------------- ACTION BUTTONS TABLET ----------------
                      _VerseCardActionButtonsTablet(
                        selectedFormat: _selectedFormat,
                        isSharing: _isSharing,
                        isSaving: _isSaving,
                        isExportingVideo:
                            videoState.exportProgress.isRendering ||
                            videoState.isPreparingAudio,
                        onShare: _shareCard,
                        onSave: _saveCardImage,
                        onCopyText: () => _copyTextToClipboard(context),
                        onShareVideo: () {
                          final bloc = context.read<VideoStudioBloc>();
                          _showExportDialog(context, bloc);
                          bloc.add(
                            const VideoStudioExportStarted(
                              action: VideoExportAction.share,
                            ),
                          );
                        },
                        onSaveVideo: () {
                          final bloc = context.read<VideoStudioBloc>();
                          _showExportDialog(context, bloc);
                          bloc.add(
                            const VideoStudioExportStarted(
                              action: VideoExportAction.saveToGallery,
                            ),
                          );
                        },
                        statusMessage:
                            _statusMessage ??
                            (_selectedFormat == ShareFormat.video &&
                                    videoState.errorMessage != null &&
                                    videoState.errorMessage!.isNotEmpty
                                ? VideoStudioErrorHelper.getLocalizedError(
                                    context,
                                    videoState.errorMessage,
                                  )
                                : null),
                        isSuccessStatus: _statusMessage != null
                            ? _isSuccessStatus
                            : false,
                      ),
                    ],
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildPreviewArea(
    VideoStudioState videoState, {
    bool isLandscape = false,
  }) {
    switch (_selectedFormat) {
      case ShareFormat.video:
        return KeyedSubtree(
          key: const ValueKey('video_studio_preview_tablet'),
          child: _VideoPreviewViewportTablet(
            state: videoState,
            isLandscape: isLandscape,
            onTogglePlay: () {
              context.read<VideoStudioBloc>().add(
                const VideoStudioPlaybackToggled(),
              );
            },
            onVerseIndexChanged: (index) {
              context.read<VideoStudioBloc>().add(
                VideoStudioActiveVerseIndexChanged(index),
              );
            },
            onOpenFullscreen: () {
              VideoFullscreenPreviewModal.show(context);
            },
          ),
        );

      case ShareFormat.image:
        return RepaintBoundary(
          key: _repaintKey,
          child: Container(
            key: const ValueKey('image_card_preview_tablet'),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16.r),
            ),
            child: VerseCardContentPreview(
              theme: _activeTheme,
              surahNumber: _surahNumber,
              startAyah: _startAyah,
              endAyah: _endAyah,
              verseTextUthmani: _verseTextUthmani,
              qcfSpans: _qcfSpans,
              isLoadingText: _isLoadingText,
              includeTafsir: _includeTafsir,
              tafsirText: _tafsirText,
              isLoadingTafsir: _isLoadingTafsir,
              includeTranslation: _includeTranslation,
              translationText: _translationText,
              isLoadingTranslation: _isLoadingTranslation,
            ),
          ),
        );

      case ShareFormat.text:
        return KeyedSubtree(
          key: const ValueKey('text_preview_tablet'),
          child: VerseCardTextPreview(
            theme: _activeTheme,
            surahNumber: _surahNumber,
            startAyah: _startAyah,
            endAyah: _endAyah,
            verseTextUthmani: _verseTextUthmani,
            qcfSpans: _qcfSpans,
            isLoadingText: _isLoadingText,
            includeTafsir: _includeTafsir,
            tafsirText: _tafsirText,
            isLoadingTafsir: _isLoadingTafsir,
            includeTranslation: _includeTranslation,
            translationText: _translationText,
            isLoadingTranslation: _isLoadingTranslation,
          ),
        );

      case ShareFormat.fullPage:
        return RepaintBoundary(
          key: _repaintKey,
          child: Container(
            key: const ValueKey('full_page_preview_tablet'),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16.r),
            ),
            padding: EdgeInsets.symmetric(vertical: 4.h),
            child: VerseCardFullPagePreview(
              theme: _activeTheme,
              isCapturingSnapshot: _isCapturingSnapshot,
              pageSnapshot: _pageSnapshot,
              onRetryCapture: _loadFullPageData,
            ),
          ),
        );
    }
  }

  Widget _buildOptionsArea(VideoStudioState videoState) {
    final config = videoState.config;
    final isLandscape =
        MediaQuery.sizeOf(context).width > MediaQuery.sizeOf(context).height;

    switch (_selectedFormat) {
      case ShareFormat.video:
        return Column(
          key: const ValueKey('video_options_group_tablet'),
          children: [
            VideoAspectRatioBarTablet(
              selectedRatio: config.aspectRatio,
              onRatioSelected: (ratio) {
                _clearStatusBanner();
                context.read<VideoStudioBloc>().add(
                  VideoStudioAspectRatioChanged(ratio),
                );
              },
            ),
            VideoBackgroundSelectorTablet(
              config: config,
              onCustomImageChanged: (path) {
                _clearStatusBanner();
                context.read<VideoStudioBloc>().add(
                  VideoStudioCustomImageSelected(path),
                );
              },
              onCustomVideoChanged: (path) {
                _clearStatusBanner();
                context.read<VideoStudioBloc>().add(
                  VideoStudioCustomVideoSelected(path),
                );
              },
              onDimmingChanged: (val) {
                _clearStatusBanner();
                context.read<VideoStudioBloc>().add(
                  VideoStudioDimmingChanged(val),
                );
              },
            ),
            SizedBox(height: isLandscape ? 6.0 : 12.h),
            Builder(
              builder: (context) {
                final bool hasCustomMedia = config.hasCustomMedia;
                final bool showThemeSelector =
                    !hasCustomMedia || config.showCardFrame;

                return AnimatedSize(
                  duration: const Duration(milliseconds: 250),
                  curve: Curves.easeInOut,
                  child: showThemeSelector
                      ? Padding(
                          padding: EdgeInsets.only(
                            bottom: isLandscape ? 6.0 : 12.h,
                          ),
                          child: VideoThemeSelectorTablet(
                            selectedPreset: config.themePreset,
                            onThemeSelected: (theme) {
                              _clearStatusBanner();
                              context.read<VideoStudioBloc>().add(
                                VideoStudioThemeChanged(theme),
                              );
                            },
                          ),
                        )
                      : const SizedBox.shrink(),
                );
              },
            ),
            VideoRangePickerTablet(
              surahNumber: config.surahNumber,
              startAyah: _startAyah,
              endAyah: _endAyah,
              onStartAyahChanged: (start) {
                if (start == _startAyah) return;
                _clearStatusBanner();
                final maxEnd = (start + 9).clamp(1, _totalAyahsInSurah);
                int newEnd = _endAyah;
                if (newEnd < start) {
                  newEnd = start;
                } else if (newEnd > maxEnd) {
                  newEnd = maxEnd;
                }
                setState(() {
                  _startAyah = start;
                  _endAyah = newEnd;
                });
                context.read<VideoStudioBloc>().add(
                  VideoStudioVerseRangeChanged(
                    startAyah: start,
                    endAyah: newEnd,
                  ),
                );
              },
              onEndAyahChanged: (end) {
                if (end == _endAyah) return;
                _clearStatusBanner();
                int newStart = _startAyah;
                if (newStart > end) {
                  newStart = end;
                }
                setState(() {
                  _startAyah = newStart;
                  _endAyah = end;
                });
                context.read<VideoStudioBloc>().add(
                  VideoStudioVerseRangeChanged(
                    startAyah: newStart,
                    endAyah: end,
                  ),
                );
              },
            ),
            SizedBox(height: isLandscape ? 6.0 : 12.h),
            VideoReciterSelectorTablet(
              selectedReciter: config.reciterName,
              selectedCategory: config.reciterCategory,
              displayMode: config.textDisplayMode,
              surahNumber: _surahNumber,
              onReciterSelected: (name, category, path) {
                _clearStatusBanner();
                context.read<VideoStudioBloc>().add(
                  VideoStudioReciterChanged(
                    reciterName: name,
                    reciterCategory: category,
                    reciterPath: path,
                  ),
                );
              },
            ),
            SizedBox(height: isLandscape ? 6.0 : 12.h),
            VideoOptionsSelectorTablet(
              config: config,
              onDisplayModeChanged: (mode) {
                _clearStatusBanner();
                context.read<VideoStudioBloc>().add(
                  VideoStudioTextDisplayModeChanged(mode),
                );
              },
              onQualityChanged: (quality) {
                _clearStatusBanner();
                context.read<VideoStudioBloc>().add(
                  VideoStudioQualityChanged(quality),
                );
              },
              onToggleOption:
                  ({
                    showSurahBadge,
                    showReciterName,
                    showCardFrame,
                    showTafsir,
                    showEnglishTranslation,
                    showAudioWaveform,
                  }) {
                    _clearStatusBanner();
                    context.read<VideoStudioBloc>().add(
                      VideoStudioOptionToggled(
                        showSurahBadge: showSurahBadge,
                        showReciterName: showReciterName,
                        showCardFrame: showCardFrame,
                        showTafsir: showTafsir,
                        showEnglishTranslation: showEnglishTranslation,
                        showAudioWaveform: showAudioWaveform,
                      ),
                    );
                  },
            ),
          ],
        );

      case ShareFormat.image:
        return Column(
          key: const ValueKey('image_options_group_tablet'),
          children: [
            VerseCardThemeSelector(
              selectedThemeIndex: _selectedThemeIndex,
              onThemeSelected: (index) {
                setState(() => _selectedThemeIndex = index);
              },
            ),
            SizedBox(height: isLandscape ? 6.0 : 12.h),
            VerseCardRangePicker(
              surahNumber: _surahNumber,
              startAyah: _startAyah,
              endAyah: _endAyah,
              totalAyahsInSurah: _totalAyahsInSurah,
              onStartAyahChanged: (start) {
                if (start == _startAyah) return;
                final maxEnd = (start + 24).clamp(1, _totalAyahsInSurah);
                int newEnd = _endAyah;
                if (newEnd < start) {
                  newEnd = start;
                } else if (newEnd > maxEnd) {
                  newEnd = maxEnd;
                }
                setState(() {
                  _startAyah = start;
                  _endAyah = newEnd;
                  _tafsirText = '';
                  _translationText = '';
                });
                _loadAllVerseData();
              },
              onEndAyahChanged: (end) {
                if (end == _endAyah) return;
                int newStart = _startAyah;
                if (newStart > end) {
                  newStart = end;
                }
                setState(() {
                  _startAyah = newStart;
                  _endAyah = end;
                  _tafsirText = '';
                  _translationText = '';
                });
                _loadAllVerseData();
              },
            ),
            SizedBox(height: isLandscape ? 6.0 : 12.h),
            VerseCardOptionsBar(
              includeTafsir: _includeTafsir,
              onToggleTafsir: (val) {
                setState(() {
                  _includeTafsir = val;
                  _statusMessage = null;
                });
                if (val && _tafsirText.isEmpty) {
                  _loadAllVerseData();
                }
              },
              includeTranslation: _includeTranslation,
              onToggleTranslation: (val) {
                setState(() {
                  _includeTranslation = val;
                  _statusMessage = null;
                });
                if (val && _translationText.isEmpty) {
                  _loadAllVerseData();
                }
              },
            ),
          ],
        );

      case ShareFormat.text:
        return Column(
          key: const ValueKey('text_options_group_tablet'),
          children: [
            VerseCardRangePicker(
              surahNumber: _surahNumber,
              startAyah: _startAyah,
              endAyah: _endAyah,
              totalAyahsInSurah: _totalAyahsInSurah,
              onStartAyahChanged: (start) {
                if (start == _startAyah) return;
                final maxEnd = (start + 24).clamp(1, _totalAyahsInSurah);
                int newEnd = _endAyah;
                if (newEnd < start) {
                  newEnd = start;
                } else if (newEnd > maxEnd) {
                  newEnd = maxEnd;
                }
                setState(() {
                  _startAyah = start;
                  _endAyah = newEnd;
                  _tafsirText = '';
                  _translationText = '';
                });
                _loadAllVerseData();
              },
              onEndAyahChanged: (end) {
                if (end == _endAyah) return;
                int newStart = _startAyah;
                if (newStart > end) {
                  newStart = end;
                }
                setState(() {
                  _startAyah = newStart;
                  _endAyah = end;
                  _tafsirText = '';
                  _translationText = '';
                });
                _loadAllVerseData();
              },
            ),
            SizedBox(height: isLandscape ? 6.0 : 12.h),
            VerseCardOptionsBar(
              includeTafsir: _includeTafsir,
              onToggleTafsir: (val) {
                setState(() {
                  _includeTafsir = val;
                  _statusMessage = null;
                });
                if (val && _tafsirText.isEmpty) {
                  _loadAllVerseData();
                }
              },
              includeTranslation: _includeTranslation,
              onToggleTranslation: (val) {
                setState(() {
                  _includeTranslation = val;
                  _statusMessage = null;
                });
                if (val && _translationText.isEmpty) {
                  _loadAllVerseData();
                }
              },
            ),
          ],
        );

      case ShareFormat.fullPage:
        return VerseCardThemeSelector(
          selectedThemeIndex: _selectedThemeIndex,
          onThemeSelected: (index) {
            setState(() => _selectedThemeIndex = index);
          },
        );
    }
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// 📱 TABLET-SPECIFIC SUBWIDGETS WITH PROPER PADDING & TYPOGRAPHY
// ─────────────────────────────────────────────────────────────────────────────

class _VerseCardFormatSelectorTablet extends StatelessWidget {
  final ShareFormat selectedFormat;
  final ValueChanged<ShareFormat> onFormatChanged;

  const _VerseCardFormatSelectorTablet({
    required this.selectedFormat,
    required this.onFormatChanged,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final isLandscape =
        MediaQuery.sizeOf(context).width > MediaQuery.sizeOf(context).height;

    return Padding(
      padding: EdgeInsets.only(bottom: isLandscape ? 8.0.h : 14.h),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.verseCardFormatLabel,
            style: TextStyle(
              fontSize: isLandscape ? 15.0.sp : 17.5.sp,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
          SizedBox(height: isLandscape ? 6.0.h : 10.0.h),
          Container(
            width: MediaQuery.sizeOf(context).width,
            decoration: BoxDecoration(
              color: AppColors.surfaceCream,
              borderRadius: BorderRadius.circular(
                isLandscape ? 12.0.r : 16.0.r,
              ),
              border: Border.all(
                color: AppColors.accentGold.withValues(alpha: 0.4),
                width: 1.w,
              ),
            ),
            padding: EdgeInsets.all(isLandscape ? 4.0.r : 6.0.r),
            child: Row(
              children: [
                Expanded(
                  child: _FormatTileTablet(
                    label: l10n.verseCardFormatVideo,
                    icon: Icons.videocam_rounded,
                    isSelected: selectedFormat == ShareFormat.video,
                    onTap: () => onFormatChanged(ShareFormat.video),
                  ),
                ),
                SizedBox(width: isLandscape ? 4.0.w : 6.0.w),
                Expanded(
                  child: _FormatTileTablet(
                    label: l10n.verseCardFormatImage,
                    icon: Icons.image_rounded,
                    isSelected: selectedFormat == ShareFormat.image,
                    onTap: () => onFormatChanged(ShareFormat.image),
                  ),
                ),
                SizedBox(width: isLandscape ? 4.0.w : 6.0.w),
                Expanded(
                  child: _FormatTileTablet(
                    label: l10n.verseCardFormatText,
                    icon: Icons.text_snippet_rounded,
                    isSelected: selectedFormat == ShareFormat.text,
                    onTap: () => onFormatChanged(ShareFormat.text),
                  ),
                ),
                SizedBox(width: isLandscape ? 4.0.w : 6.0.w),
                Expanded(
                  child: _FormatTileTablet(
                    label: l10n.verseCardFormatFullPage,
                    icon: Icons.menu_book_rounded,
                    isSelected: selectedFormat == ShareFormat.fullPage,
                    onTap: () => onFormatChanged(ShareFormat.fullPage),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _FormatTileTablet extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool isSelected;
  final VoidCallback onTap;

  const _FormatTileTablet({
    required this.label,
    required this.icon,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isLandscape =
        MediaQuery.sizeOf(context).width > MediaQuery.sizeOf(context).height;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: EdgeInsets.symmetric(
          horizontal: isLandscape ? 6.0.w : 10.0.w,
          vertical: isLandscape ? 8.0.h : 12.0.h,
        ),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.accentGold : Colors.transparent,
          borderRadius: BorderRadius.circular(isLandscape ? 10.0.r : 12.0.r),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: AppColors.accentGold.withValues(alpha: 0.3),
                    blurRadius: 4.r,
                  ),
                ]
              : null,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: isLandscape ? 18.0.sp : 22.0.sp,
              color: isSelected ? Colors.white : AppColors.textSecondary,
            ),
            SizedBox(width: isLandscape ? 6.0.w : 8.0.w),
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label,
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: isLandscape ? 14.0.sp : 16.0.sp,
                    fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                    color: isSelected ? Colors.white : AppColors.textPrimary,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _VerseCardActionButtonsTablet extends StatelessWidget {
  final ShareFormat selectedFormat;
  final bool isSharing;
  final bool isSaving;
  final bool isExportingVideo;
  final VoidCallback onShare;
  final VoidCallback onSave;
  final VoidCallback onCopyText;
  final VoidCallback? onShareVideo;
  final VoidCallback? onSaveVideo;
  final String? statusMessage;
  final bool isSuccessStatus;

  const _VerseCardActionButtonsTablet({
    required this.selectedFormat,
    required this.isSharing,
    required this.isSaving,
    this.isExportingVideo = false,
    required this.onShare,
    required this.onSave,
    required this.onCopyText,
    this.onShareVideo,
    this.onSaveVideo,
    this.statusMessage,
    this.isSuccessStatus = true,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final isLandscape =
        MediaQuery.sizeOf(context).width > MediaQuery.sizeOf(context).height;

    Widget buildButtons() {
      switch (selectedFormat) {
        case ShareFormat.video:
          return Row(
            key: const ValueKey('video_action_buttons_tablet'),
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: isExportingVideo ? null : onShareVideo,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.accentGold,
                    foregroundColor: Colors.white,
                    disabledBackgroundColor: AppColors.accentGold.withValues(
                      alpha: 0.85,
                    ),
                    disabledForegroundColor: Colors.white.withValues(
                      alpha: 0.9,
                    ),
                    padding: EdgeInsets.symmetric(
                      vertical: isLandscape ? 12.0.h : 16.0.h,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(
                        isLandscape ? 12.0.r : 16.0.r,
                      ),
                    ),
                    elevation: 2.r,
                  ),
                  icon: isExportingVideo
                      ? CupertinoActivityIndicator(
                          radius: isLandscape ? 8.0.r : 10.r,
                          color: Colors.white,
                        )
                      : Icon(
                          Icons.share_rounded,
                          size: isLandscape ? 20.0.sp : 24.0.sp,
                        ),
                  label: Text(
                    l10n.videoStudioShare,
                    style: TextStyle(
                      fontSize: isLandscape ? 15.0.sp : 18.0.sp,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
              SizedBox(width: isLandscape ? 10.0.w : 14.0.w),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: isExportingVideo ? null : onSaveVideo,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.accentGold,
                    disabledForegroundColor: AppColors.accentGold.withValues(
                      alpha: 0.85,
                    ),
                    side: BorderSide(
                      color: AppColors.accentGold.withValues(
                        alpha: isExportingVideo ? 0.85 : 1.0,
                      ),
                      width: 1.5.w,
                    ),
                    padding: EdgeInsets.symmetric(
                      vertical: isLandscape ? 12.0.h : 16.0.h,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(
                        isLandscape ? 12.0.r : 16.0.r,
                      ),
                    ),
                  ),
                  icon: isExportingVideo
                      ? CupertinoActivityIndicator(
                          radius: isLandscape ? 8.0.r : 10.r,
                          color: AppColors.accentGold,
                        )
                      : Icon(
                          Icons.download_rounded,
                          size: isLandscape ? 20.0.sp : 24.0.sp,
                        ),
                  label: Text(
                    l10n.videoStudioSave,
                    style: TextStyle(
                      fontSize: isLandscape ? 15.0.sp : 18.0.sp,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ],
          );
        case ShareFormat.image:
        case ShareFormat.fullPage:
          return Row(
            key: const ValueKey('image_action_buttons_tablet'),
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: (isSharing || isSaving) ? null : onShare,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.accentGold,
                    foregroundColor: Colors.white,
                    disabledBackgroundColor: AppColors.accentGold.withValues(
                      alpha: 0.85,
                    ),
                    disabledForegroundColor: Colors.white.withValues(
                      alpha: 0.9,
                    ),
                    padding: EdgeInsets.symmetric(
                      vertical: isLandscape ? 12.0.h : 16.0.h,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(
                        isLandscape ? 12.0.r : 16.0.r,
                      ),
                    ),
                    elevation: 2.r,
                  ),
                  icon: isSharing
                      ? CupertinoActivityIndicator(
                          radius: isLandscape ? 8.0.r : 10.r,
                          color: Colors.white,
                        )
                      : Icon(
                          Icons.share_rounded,
                          size: isLandscape ? 20.0.sp : 24.0.sp,
                        ),
                  label: Text(
                    l10n.verseCardShareImage,
                    style: TextStyle(
                      fontSize: isLandscape ? 15.0.sp : 18.0.sp,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
              SizedBox(width: isLandscape ? 10.0.w : 14.0.w),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: (isSaving || isSharing) ? null : onSave,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.accentGold,
                    disabledForegroundColor: AppColors.accentGold.withValues(
                      alpha: 0.85,
                    ),
                    side: BorderSide(
                      color: AppColors.accentGold.withValues(
                        alpha: (isSaving || isSharing) ? 0.85 : 1.0,
                      ),
                      width: 1.5.w,
                    ),
                    padding: EdgeInsets.symmetric(
                      vertical: isLandscape ? 12.0.h : 16.0.h,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(
                        isLandscape ? 12.0.r : 16.0.r,
                      ),
                    ),
                  ),
                  icon: isSaving
                      ? CupertinoActivityIndicator(
                          radius: isLandscape ? 8.0.r : 10.r,
                          color: AppColors.accentGold,
                        )
                      : Icon(
                          Icons.download_rounded,
                          size: isLandscape ? 20.0.sp : 24.0.sp,
                        ),
                  label: Text(
                    l10n.verseCardSaveImage,
                    style: TextStyle(
                      fontSize: isLandscape ? 15.0.sp : 18.0.sp,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ],
          );
        case ShareFormat.text:
          return SizedBox(
            key: const ValueKey('text_action_buttons_tablet'),
            width: MediaQuery.sizeOf(context).width,
            child: ElevatedButton.icon(
              onPressed: onCopyText,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.accentGold,
                foregroundColor: Colors.white,
                padding: EdgeInsets.symmetric(
                  vertical: isLandscape ? 12.0.h : 16.0.h,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(
                    isLandscape ? 12.0.r : 16.0.r,
                  ),
                ),
                elevation: 2.r,
              ),
              icon: Icon(
                Icons.copy_rounded,
                size: isLandscape ? 20.0.sp : 24.0.sp,
              ),
              label: Text(
                l10n.verseCardCopyText,
                style: TextStyle(
                  fontSize: isLandscape ? 15.0.sp : 18.0.sp,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          );
      }
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 300),
          switchInCurve: Curves.easeOutCubic,
          switchOutCurve: Curves.easeInCubic,
          transitionBuilder: (child, animation) => SizeTransition(
            sizeFactor: animation,
            child: FadeTransition(opacity: animation, child: child),
          ),
          child: statusMessage == null
              ? const SizedBox.shrink()
              : Container(
                  key: ValueKey(statusMessage),
                  margin: EdgeInsets.only(bottom: 12.h),
                  padding: EdgeInsets.symmetric(
                    horizontal: 16.w,
                    vertical: 10.h,
                  ),
                  decoration: BoxDecoration(
                    color: isSuccessStatus
                        ? AppColors.accentGold.withValues(alpha: 0.15)
                        : Colors.red.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12.r),
                    border: Border.all(
                      color: isSuccessStatus
                          ? AppColors.accentGold.withValues(alpha: 0.5)
                          : Colors.red.withValues(alpha: 0.3),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        isSuccessStatus
                            ? Icons.check_circle_rounded
                            : Icons.info_outline_rounded,
                        size: 20.sp,
                        color: isSuccessStatus
                            ? AppColors.accentGold
                            : Colors.red,
                      ),
                      SizedBox(width: 10.w),
                      Expanded(
                        child: Text(
                          statusMessage!,
                          style: TextStyle(
                            fontSize: 15.sp,
                            fontWeight: FontWeight.w600,
                            color: isSuccessStatus
                                ? AppColors.textPrimary
                                : Colors.red.shade800,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
        ),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 250),
          switchInCurve: Curves.easeOutCubic,
          switchOutCurve: Curves.easeInCubic,
          transitionBuilder: (child, animation) =>
              FadeTransition(opacity: animation, child: child),
          child: buildButtons(),
        ),
      ],
    );
  }
}

class _VideoPreviewViewportTablet extends StatelessWidget {
  final VideoStudioState state;
  final bool isLandscape;
  final VoidCallback onTogglePlay;
  final ValueChanged<int>? onVerseIndexChanged;
  final VoidCallback? onOpenFullscreen;

  const _VideoPreviewViewportTablet({
    required this.state,
    this.isLandscape = false,
    required this.onTogglePlay,
    this.onVerseIndexChanged,
    this.onOpenFullscreen,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final config = state.config;
    final verse = state.currentVerse;
    final totalVerses = state.verses.length;
    final currentIndex = state.currentVerseIndex;

    final pageNumber = QuranMetadata.getPageNumberForAyah(
      config.surahNumber,
      verse?.verseNumber ?? config.startAyah,
    );

    final double previewHeight;
    switch (config.aspectRatio) {
      case VideoAspectRatio.portrait9x16:
        previewHeight = isLandscape ? 440.0.h : 380.h;
        break;
      case VideoAspectRatio.square1x1:
        previewHeight = isLandscape ? 360.0.h : 290.h;
        break;
      case VideoAspectRatio.landscape16x9:
        previewHeight = isLandscape ? 260.0.h : 200.h;
        break;
    }

    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // 1. Real Video Preview Card
          Padding(
            padding: EdgeInsets.only(
              top: isLandscape ? 4.0.h : 8.h,
              bottom: isLandscape ? 6.0.h : 6.h,
              left: isLandscape ? 8.0.w : 16.w,
              right: isLandscape ? 8.0.w : 16.w,
            ),
            child: RepaintBoundary(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 300),
                curve: Curves.easeInOutCubic,
                height: previewHeight,
                alignment: Alignment.center,
                child: AspectRatio(
                  aspectRatio: config.aspectRatio.ratio,
                  child: Container(
                    clipBehavior: Clip.antiAlias,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(
                        isLandscape ? 12.0.r : 16.r,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.16),
                          blurRadius: 20.r,
                          spreadRadius: -1.r,
                          offset: const Offset(0, 8),
                        ),
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.08),
                          blurRadius: 8.r,
                          spreadRadius: 0,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        if (config.backgroundType ==
                                VideoBackgroundType.customVideo &&
                            config.customVideoPath != null &&
                            config.customVideoPath!.isNotEmpty)
                          RepaintBoundary(
                            child: IgnorePointer(
                              child: VideoBackgroundPlayerView(
                                key: ValueKey(
                                  'tablet_custom_video_bg_${config.customVideoPath}',
                                ),
                                videoPath: config.customVideoPath!,
                                isPlaying: state.isPlaying,
                                dimming: config.backgroundDimming,
                                resetSignal: state.playbackResetTrigger,
                                currentPosition: state
                                    .calculateCumulativePosition(
                                      state.currentVerseIndex,
                                      context
                                          .read<VideoStudioBloc>()
                                          .currentVersePosition,
                                    ),
                                seekSignal: state.seekTrigger,
                                seekPosition: state.lastSeekPosition,
                              ),
                            ),
                          ),
                        RepaintBoundary(
                          child: CustomPaint(
                            painter: VideoStaticFramePainter(
                              config: config,
                              verse: verse,
                              includeBackground:
                                  config.backgroundType !=
                                  VideoBackgroundType.customVideo,
                            ),
                          ),
                        ),
                        RepaintBoundary(
                          child: StreamBuilder<Duration>(
                            stream: context
                                .read<VideoStudioBloc>()
                                .playbackPositionStream,
                            initialData: context
                                .read<VideoStudioBloc>()
                                .currentVersePosition,
                            builder: (context, snapshot) {
                              final bloc = context.read<VideoStudioBloc>();
                              final liveState = bloc.state;
                              final position =
                                  snapshot.data ?? bloc.currentVersePosition;
                              final activeVerse =
                                  liveState.currentVerse ?? verse;
                              return CustomPaint(
                                painter: VideoDynamicContentPainter(
                                  verse: activeVerse,
                                  projectVerses: liveState.verses,
                                  config: liveState.config,
                                  pageNumber: pageNumber,
                                  tafsirText: activeVerse?.tafsir,
                                  translationText: activeVerse?.translation,
                                  playbackPositionMs: position.inMilliseconds,
                                  totalDurationMs:
                                      liveState.currentVerseIndex <
                                          liveState.verseDurations.length
                                      ? liveState
                                            .verseDurations[liveState
                                                .currentVerseIndex]
                                            .inMilliseconds
                                      : null,
                                  isPlaying: liveState.isPlaying,
                                  wordTimings:
                                      liveState.currentVerseWordTimings,
                                ),
                              );
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),

          SizedBox(height: isLandscape ? 8.0.h : 6.h),

          // 2. Bottom Playback & Scrubber Controls Bar (Matching Fullscreen Modal with light luxury theme)
          Padding(
            padding: EdgeInsets.only(
              left: isLandscape ? 8.0.w : 16.w,
              right: isLandscape ? 8.0.w : 16.w,
              top: isLandscape ? 6.0.h : 4.h,
              bottom: isLandscape ? 6.0.h : 6.h,
            ),
            child: RepaintBoundary(
              child: Container(
                padding: EdgeInsets.symmetric(
                  horizontal: isLandscape ? 12.0.w : 14.w,
                  vertical: isLandscape ? 6.0.h : 8.h,
                ),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.04),
                  borderRadius: BorderRadius.circular(
                    isLandscape ? 14.0.r : 20.r,
                  ),
                  border: Border.all(
                    color: AppColors.accentGold.withValues(alpha: 0.20),
                    width: 1.w,
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Real-time Video Playback Timeline Scrubber
                    if (state.totalVideoDuration > Duration.zero)
                      VideoTimelineScrubber(
                        state: state,
                        isLandscape: isLandscape,
                      ),

                    // Verse indicator / step text
                    if (totalVerses > 0)
                      Padding(
                        padding: EdgeInsets.only(
                          bottom: isLandscape ? 2.0.h : 4.h,
                        ),
                        child: Text(
                          config.startAyah == config.endAyah
                              ? l10n.videoStudioAyahOfSurah(
                                  config.startAyah,
                                  config.startAyah,
                                  QuranMetadata.getSurahNameForLocale(
                                    Localizations.localeOf(context)
                                        .languageCode,
                                    config.surahNumber,
                                  ),
                                )
                              : l10n.videoStudioAyahOfSurah(
                                  verse?.verseNumber ??
                                      (config.startAyah + currentIndex),
                                  config.endAyah,
                                  QuranMetadata.getSurahNameForLocale(
                                    Localizations.localeOf(context)
                                        .languageCode,
                                    config.surahNumber,
                                  ),
                                ),
                          style: TextStyle(
                            fontSize: isLandscape ? 9.5.sp : 10.5.sp,
                            color: AppColors.textSecondary,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),

                    // Playback Controls Row (Reset on Start, Prev/Play/Next in Center, Fullscreen on End)
                    Stack(
                      alignment: Alignment.center,
                      children: [
                        // 1. Reset / Replay Button (Start edge)
                        Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: IconButton(
                            onPressed: () {
                              context.read<VideoStudioBloc>().add(
                                const VideoStudioPlaybackReset(),
                              );
                            },
                            icon: const Icon(Icons.replay_rounded),
                            iconSize: isLandscape ? 18.0.sp : 20.sp,
                            color: AppColors.accentGold,
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(),
                            tooltip: l10n.videoStudioReplayFromStart,
                          ),
                        ),

                        // 2. Center Controls in LTR
                        Directionality(
                          textDirection: TextDirection.ltr,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              IconButton(
                                onPressed:
                                    currentIndex > 0 &&
                                        onVerseIndexChanged != null
                                    ? () =>
                                          onVerseIndexChanged!(currentIndex - 1)
                                    : null,
                                icon: const Icon(Icons.skip_previous_rounded),
                                iconSize: isLandscape ? 20.0.sp : 22.sp,
                                color: AppColors.accentGold,
                                disabledColor: AppColors.textSecondary
                                    .withValues(alpha: 0.3),
                                padding: EdgeInsets.zero,
                                constraints: BoxConstraints.tightFor(
                                  width: isLandscape ? 32.0.w : 36.w,
                                  height: isLandscape ? 32.0.h : 36.h,
                                ),
                                splashRadius: isLandscape ? 16.0.r : 18.r,
                              ),
                              SizedBox(width: isLandscape ? 10.0.w : 14.w),
                              GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTap: () {
                                  if (state.isPlaying) {
                                    context.read<VideoStudioBloc>().add(
                                      const VideoStudioPlaybackPaused(),
                                    );
                                  } else {
                                    onTogglePlay();
                                  }
                                },
                                child: Container(
                                  width: isLandscape ? 36.0.r : 44.r,
                                  height: isLandscape ? 36.0.r : 44.r,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: AppColors.accentGold,
                                    boxShadow: [
                                      BoxShadow(
                                        color: AppColors.accentGold.withValues(
                                          alpha: 0.35,
                                        ),
                                        blurRadius: 8,
                                        offset: const Offset(0, 2),
                                      ),
                                    ],
                                  ),
                                  child: state.isPreparingAudio
                                      ? Center(
                                          child: SizedBox(
                                            width: isLandscape ? 16.0.r : 20.r,
                                            height: isLandscape ? 16.0.r : 20.r,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2.w,
                                              color: Colors.white,
                                            ),
                                          ),
                                        )
                                      : Icon(
                                          state.isPlaying
                                              ? Icons.pause_rounded
                                              : Icons.play_arrow_rounded,
                                          color: Colors.white,
                                          size: isLandscape ? 22.0.sp : 26.sp,
                                        ),
                                ),
                              ),
                              SizedBox(width: isLandscape ? 10.0.w : 14.w),
                              IconButton(
                                onPressed:
                                    currentIndex < totalVerses - 1 &&
                                        onVerseIndexChanged != null
                                    ? () =>
                                          onVerseIndexChanged!(currentIndex + 1)
                                    : null,
                                icon: const Icon(Icons.skip_next_rounded),
                                iconSize: isLandscape ? 20.0.sp : 22.sp,
                                color: AppColors.accentGold,
                                disabledColor: AppColors.textSecondary
                                    .withValues(alpha: 0.3),
                                padding: EdgeInsets.zero,
                                constraints: BoxConstraints.tightFor(
                                  width: isLandscape ? 32.0.w : 36.w,
                                  height: isLandscape ? 32.0.h : 36.h,
                                ),
                                splashRadius: isLandscape ? 16.0.r : 18.r,
                              ),
                            ],
                          ),
                        ),

                        // 3. Fullscreen Button (End edge)
                        if (onOpenFullscreen != null)
                          Align(
                            alignment: AlignmentDirectional.centerEnd,
                            child: IconButton(
                              onPressed: onOpenFullscreen,
                              icon: const Icon(Icons.fullscreen_rounded),
                              iconSize: isLandscape ? 19.0.sp : 22.sp,
                              color: AppColors.accentGold,
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(),
                              tooltip: l10n.videoStudioFullscreenPreview,
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
