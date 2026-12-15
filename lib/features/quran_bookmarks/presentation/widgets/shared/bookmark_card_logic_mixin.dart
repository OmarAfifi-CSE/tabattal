import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../quran_reader/domain/repositories/quran_repository.dart';

/// Shared page-lookup & caching logic for Bookmark Card states across
/// Mobile, Tablet, Desktop, and Web. Platform widgets keep their own `build()`
/// trees untouched.
mixin BookmarkCardLogicMixin<T extends StatefulWidget>
    on State<T>, AutomaticKeepAliveClientMixin<T> {
  static final Map<String, int> _versePageCache = {};

  String get bookmarkVerseKey;

  bool isLoadingPage = true;
  bool hasError = false;
  int surahStartPage = 1;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    final key = bookmarkVerseKey;
    if (_versePageCache.containsKey(key)) {
      surahStartPage = _versePageCache[key]!;
      isLoadingPage = false;
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _loadVersePage();
        }
      });
    }
  }

  /// Call from `didUpdateWidget` whenever `oldWidget.verseKey != widget.verseKey`.
  void handleBookmarkVerseKeyChanged() {
    final key = bookmarkVerseKey;
    if (_versePageCache.containsKey(key)) {
      surahStartPage = _versePageCache[key]!;
      isLoadingPage = false;
      hasError = false;
    } else {
      isLoadingPage = true;
      hasError = false;
      _loadVersePage();
    }
  }

  Future<void> _loadVersePage() async {
    final key = bookmarkVerseKey;
    final result = await context.read<QuranRepository>().getPageForVerse(key);
    if (!mounted || bookmarkVerseKey != key) return;
    result.fold(
      (failure) {
        setState(() {
          isLoadingPage = false;
          hasError = true;
        });
      },
      (page) {
        _versePageCache[key] = page;
        setState(() {
          isLoadingPage = false;
          surahStartPage = page;
        });
      },
    );
  }
}
