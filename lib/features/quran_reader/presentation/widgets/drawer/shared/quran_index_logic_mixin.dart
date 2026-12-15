import 'package:material_ui/material_ui.dart';

import '../../../../../../core/constants/quran_metadata.dart';
import '../../../../../../core/utils/quran_index_filter.dart';

/// Shared tab controller, per-tab search state, Surah/Juz filtering, and page
/// navigation logic for Quran Index screens across Mobile, Tablet, Desktop, and
/// Web. Platform widgets keep their own `build()` trees and styling untouched.
mixin QuranIndexLogicMixin<T extends StatefulWidget>
    on State<T>, TickerProvider {
  int get initialTabIndex;

  late final TabController tabController;
  final TextEditingController searchController = TextEditingController();
  final ScrollController surahScrollController = ScrollController();
  final ScrollController juzScrollController = ScrollController();

  late int activeTabIndex;
  String _surahQuery = '';
  String _juzQuery = '';

  List<int> filteredSurahs = QuranIndexFilter.filterSurahs('');
  List<int> filteredJuzs = QuranIndexFilter.filterJuzs('');

  bool get isOnSurahsTab => activeTabIndex == 0;
  String get activeSearchQuery => isOnSurahsTab ? _surahQuery : _juzQuery;

  @override
  void initState() {
    super.initState();
    activeTabIndex = initialTabIndex.clamp(0, 1);
    tabController = TabController(
      length: 2,
      vsync: this,
      initialIndex: activeTabIndex,
    );
    tabController.addListener(_handleTabChanged);
  }

  @override
  void dispose() {
    tabController.removeListener(_handleTabChanged);
    tabController.dispose();
    searchController.dispose();
    surahScrollController.dispose();
    juzScrollController.dispose();
    super.dispose();
  }

  void _handleTabChanged() {
    final nextIndex = tabController.index;
    if (nextIndex == activeTabIndex) return;
    final nextQuery = nextIndex == 0 ? _surahQuery : _juzQuery;
    if (searchController.text != nextQuery) {
      searchController.value = TextEditingValue(
        text: nextQuery,
        selection: TextSelection.collapsed(offset: nextQuery.length),
      );
    }
    setState(() {
      activeTabIndex = nextIndex;
    });
  }

  void _resetScrollToTop(ScrollController controller) {
    if (controller.positions.length == 1 && controller.offset > 0) {
      controller.jumpTo(0.0);
    }
  }

  void onSearchQueryChanged(String value) {
    if (isOnSurahsTab) {
      if (value == _surahQuery) return;
      _resetScrollToTop(surahScrollController);
      setState(() {
        _surahQuery = value;
        filteredSurahs = QuranIndexFilter.filterSurahs(value);
      });
    } else {
      if (value == _juzQuery) return;
      _resetScrollToTop(juzScrollController);
      setState(() {
        _juzQuery = value;
        filteredJuzs = QuranIndexFilter.filterJuzs(value);
      });
    }
  }

  void clearSearch() {
    searchController.clear();
    onSearchQueryChanged('');
  }

  int getStartPageForSurah(int surahNumber) =>
      QuranMetadata.getStartPageForSurah(surahNumber);

  int getStartPageForJuz(int juzNumber) =>
      QuranMetadata.juzStartPages[(juzNumber - 1).clamp(0, 29)];

  void navigateToPage(int pageNumber) => Navigator.pop(context, pageNumber);
}
