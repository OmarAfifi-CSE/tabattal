import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../../core/constants/quran_metadata.dart';
import '../../../../../../core/theme/app_colors.dart';
import '../../../../../../core/utils/arabic_text_utils.dart';
import '../../../../../../l10n/app_localizations.dart';
import '../shared/quran_index_logic_mixin.dart';

class QuranIndexViewDesktop extends StatefulWidget {
  final int initialIndex;

  const QuranIndexViewDesktop({super.key, this.initialIndex = 0});

  @override
  State<QuranIndexViewDesktop> createState() => _QuranIndexViewDesktopState();
}

class _QuranIndexViewDesktopState extends State<QuranIndexViewDesktop>
    with
        SingleTickerProviderStateMixin,
        QuranIndexLogicMixin<QuranIndexViewDesktop> {
  @override
  int get initialTabIndex => widget.initialIndex;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final isAr = Localizations.localeOf(context).languageCode == 'ar';
    return Scaffold(
      backgroundColor: AppColors.surfaceCream,
      appBar: AppBar(
        backgroundColor: AppColors.surfaceCream,
        elevation: 0.r,
        centerTitle: true,
        title: Text(
          l10n.indexTitle,
          style: TextStyle(
            color: AppColors.textPrimary,
            fontWeight: FontWeight.w600,
            fontSize: 24.sp,
          ),
        ),
        leading: IconButton(
          icon: Icon(
            Icons.arrow_back_rounded,
            color: AppColors.textPrimary,
            size: 26.sp,
          ),
          onPressed: () => Navigator.pop(context),
        ),
        bottom: TabBar(
          controller: tabController,
          labelColor: AppColors.accentGold,
          unselectedLabelColor: AppColors.textPrimary.withValues(alpha: 0.54),
          indicatorColor: AppColors.accentGold,
          labelStyle: TextStyle(fontSize: 20.sp, fontWeight: FontWeight.w600),
          tabs: [
            Tab(text: l10n.indexSurahsTab),
            Tab(text: l10n.indexJuzsTab),
          ],
        ),
      ),
      body: Directionality(
        textDirection: isAr ? TextDirection.rtl : TextDirection.ltr,
        child: Column(
          children: [
            _IndexSearchBarDesktop(
              controller: searchController,
              hasQuery: activeSearchQuery.isNotEmpty,
              hintText: isOnSurahsTab
                  ? l10n.verseCardSearchSurahHint
                  : l10n.indexSearchJuzHint,
              onChanged: onSearchQueryChanged,
              onClear: clearSearch,
            ),
            Expanded(
              child: TabBarView(
                controller: tabController,
                children: [
                  _SurahListTab(
                    surahNumbers: filteredSurahs,
                    scrollController: surahScrollController,
                    getStartPage: getStartPageForSurah,
                    onSelectPage: navigateToPage,
                  ),
                  _JuzListTab(
                    juzNumbers: filteredJuzs,
                    scrollController: juzScrollController,
                    getStartPage: getStartPageForJuz,
                    onSelectPage: navigateToPage,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _IndexSearchBarDesktop extends StatelessWidget {
  final TextEditingController controller;
  final bool hasQuery;
  final String hintText;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;

  const _IndexSearchBarDesktop({
    required this.controller,
    required this.hasQuery,
    required this.hintText,
    required this.onChanged,
    required this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    final isLandscape =
        MediaQuery.sizeOf(context).width > MediaQuery.sizeOf(context).height;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        16.w,
        isLandscape ? 10.h : 12.h,
        16.w,
        isLandscape ? 4.h : 6.h,
      ),
      child: TapRegion(
        groupId: EditableText,
        child: Container(
          height: (isLandscape ? 44.0 : 50.0).h,
          decoration: BoxDecoration(
            color: AppColors.cardCream,
            borderRadius: BorderRadius.circular(14.r),
            border: Border.all(
              color: hasQuery
                  ? AppColors.accentGold
                  : AppColors.accentGold.withValues(alpha: 0.28),
              width: 1.2,
            ),
          ),
          padding: EdgeInsets.symmetric(horizontal: 14.w),
          child: Row(
            children: [
              Icon(
                Icons.search_rounded,
                color: AppColors.accentGold,
                size: (isLandscape ? 20.0 : 22.0).sp,
              ),
              SizedBox(width: 10.w),
              Expanded(
                child: TextField(
                  controller: controller,
                  onChanged: onChanged,
                  onTapOutside: (_) =>
                      FocusManager.instance.primaryFocus?.unfocus(),
                  style: TextStyle(
                    fontSize: (isLandscape ? 15.0 : 17.0).sp,
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.w500,
                  ),
                  decoration: InputDecoration(
                    hintText: hintText,
                    hintStyle: TextStyle(
                      fontSize: (isLandscape ? 14.0 : 16.0).sp,
                      color: AppColors.textSecondary.withValues(alpha: 0.65),
                    ),
                    border: InputBorder.none,
                    isDense: true,
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
              ),
              if (hasQuery)
                MouseRegion(
                  cursor: SystemMouseCursors.click,
                  child: GestureDetector(
                    onTap: onClear,
                    child: Padding(
                      padding: EdgeInsets.all(4.r),
                      child: Icon(
                        Icons.cancel_rounded,
                        color: AppColors.accentGold,
                        size: (isLandscape ? 19.0 : 21.0).sp,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _IndexEmptyStateDesktop extends StatelessWidget {
  final String message;

  const _IndexEmptyStateDesktop({required this.message});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: EdgeInsets.all(24.r),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.search_off_rounded,
              size: 46.sp,
              color: AppColors.accentGold.withValues(alpha: 0.55),
            ),
            SizedBox(height: 12.h),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 17.sp,
                fontWeight: FontWeight.w600,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SurahListTab extends StatefulWidget {
  final List<int> surahNumbers;
  final ScrollController scrollController;
  final int Function(int surahNumber) getStartPage;
  final ValueChanged<int> onSelectPage;

  const _SurahListTab({
    required this.surahNumbers,
    required this.scrollController,
    required this.getStartPage,
    required this.onSelectPage,
  });

  @override
  State<_SurahListTab> createState() => _SurahListTabState();
}

class _SurahListTabState extends State<_SurahListTab>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final l10n = AppLocalizations.of(context)!;
    final isAr = Localizations.localeOf(context).languageCode == 'ar';
    final isLandscape =
        MediaQuery.sizeOf(context).width > MediaQuery.sizeOf(context).height;

    if (widget.surahNumbers.isEmpty) {
      return _IndexEmptyStateDesktop(message: l10n.verseCardNoSurahResults);
    }

    return Directionality(
      textDirection: isAr ? TextDirection.rtl : TextDirection.ltr,
      child: isLandscape
          ? GridView.builder(
              controller: widget.scrollController,
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: EdgeInsets.fromLTRB(
                16.w,
                10.h,
                16.w,
                16.h + MediaQuery.paddingOf(context).bottom,
              ),
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                childAspectRatio: 4.2,
                mainAxisSpacing: 8.h,
                crossAxisSpacing: 16.w,
              ),
              itemCount: widget.surahNumbers.length,
              itemBuilder: (context, index) {
                final surahNum = widget.surahNumbers[index];
                final startPage = widget.getStartPage(surahNum);
                final surahName = isAr
                    ? QuranMetadata.getSurahName(surahNum)
                    : QuranMetadata.getSurahNameEnglish(surahNum);

                return Material(
                  color: AppColors.surfaceCream,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12.r),
                    side: BorderSide(
                      color: AppColors.accentGold.withValues(alpha: 0.2),
                    ),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: _IndexSurahTile(
                    surahNum: surahNum,
                    startPage: startPage,
                    surahName: surahName,
                    isAr: isAr,
                    l10n: l10n,
                    onTap: () => widget.onSelectPage(startPage),
                  ),
                );
              },
            )
          : ListView.separated(
              controller: widget.scrollController,
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: EdgeInsets.fromLTRB(
                16.w,
                8.h,
                16.w,
                16.h + MediaQuery.paddingOf(context).bottom,
              ),
              itemCount: widget.surahNumbers.length,
              separatorBuilder: (context, index) =>
                  Divider(color: AppColors.divider, height: 1.h),
              itemBuilder: (context, index) {
                final surahNum = widget.surahNumbers[index];
                final startPage = widget.getStartPage(surahNum);
                final surahName = isAr
                    ? QuranMetadata.getSurahName(surahNum)
                    : QuranMetadata.getSurahNameEnglish(surahNum);

                return _IndexSurahTile(
                  surahNum: surahNum,
                  startPage: startPage,
                  surahName: surahName,
                  isAr: isAr,
                  l10n: l10n,
                  onTap: () => widget.onSelectPage(startPage),
                );
              },
            ),
    );
  }
}

class _IndexSurahTile extends StatelessWidget {
  final int surahNum;
  final int startPage;
  final String surahName;
  final bool isAr;
  final AppLocalizations l10n;
  final VoidCallback onTap;

  const _IndexSurahTile({
    required this.surahNum,
    required this.startPage,
    required this.surahName,
    required this.isAr,
    required this.l10n,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isLandscape =
        MediaQuery.sizeOf(context).width > MediaQuery.sizeOf(context).height;

    return ListTile(
      onTap: onTap,
      contentPadding: EdgeInsets.symmetric(
        horizontal: (isLandscape ? 12.0 : 16.0).w,
        vertical: (isLandscape ? 4.0 : 8.0).h,
      ),
      leading: _IndexNumberBadge(label: '$surahNum', filled: true),
      title: Text(
        l10n.surahListItem(surahName),
        style: TextStyle(
          fontSize: (isLandscape ? 15.5 : 21.0).sp,
          fontWeight: FontWeight.w500,
          color: AppColors.textPrimary,
        ),
      ),
      trailing: Text(
        l10n.pageListItem(
          isAr ? startPage.toArabicDigits : startPage.toString(),
        ),
        style: TextStyle(
          fontSize: (isLandscape ? 13.0 : 16.5).sp,
          color: AppColors.textPrimary.withValues(alpha: 0.6),
        ),
      ),
    );
  }
}

class _JuzListTab extends StatefulWidget {
  final List<int> juzNumbers;
  final ScrollController scrollController;
  final int Function(int juzNumber) getStartPage;
  final ValueChanged<int> onSelectPage;

  const _JuzListTab({
    required this.juzNumbers,
    required this.scrollController,
    required this.getStartPage,
    required this.onSelectPage,
  });

  @override
  State<_JuzListTab> createState() => _JuzListTabState();
}

class _JuzListTabState extends State<_JuzListTab>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final l10n = AppLocalizations.of(context)!;
    final isAr = Localizations.localeOf(context).languageCode == 'ar';
    final isLandscape =
        MediaQuery.sizeOf(context).width > MediaQuery.sizeOf(context).height;

    if (widget.juzNumbers.isEmpty) {
      return _IndexEmptyStateDesktop(message: l10n.indexNoJuzResults);
    }

    return Directionality(
      textDirection: isAr ? TextDirection.rtl : TextDirection.ltr,
      child: isLandscape
          ? GridView.builder(
              controller: widget.scrollController,
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: EdgeInsets.fromLTRB(
                16.w,
                10.h,
                16.w,
                16.h + MediaQuery.paddingOf(context).bottom,
              ),
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                childAspectRatio: 4.2,
                mainAxisSpacing: 8.h,
                crossAxisSpacing: 16.w,
              ),
              itemCount: widget.juzNumbers.length,
              itemBuilder: (context, index) {
                final juzNum = widget.juzNumbers[index];
                final startPage = widget.getStartPage(juzNum);

                return Material(
                  color: AppColors.surfaceCream,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12.r),
                    side: BorderSide(
                      color: AppColors.accentGold.withValues(alpha: 0.2),
                    ),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: _IndexJuzTile(
                    juzNum: juzNum,
                    startPage: startPage,
                    isAr: isAr,
                    l10n: l10n,
                    onTap: () => widget.onSelectPage(startPage),
                  ),
                );
              },
            )
          : ListView.separated(
              controller: widget.scrollController,
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: EdgeInsets.fromLTRB(
                16.w,
                8.h,
                16.w,
                16.h + MediaQuery.paddingOf(context).bottom,
              ),
              itemCount: widget.juzNumbers.length,
              separatorBuilder: (context, index) =>
                  Divider(color: AppColors.divider, height: 1.h),
              itemBuilder: (context, index) {
                final juzNum = widget.juzNumbers[index];
                final startPage = widget.getStartPage(juzNum);

                return _IndexJuzTile(
                  juzNum: juzNum,
                  startPage: startPage,
                  isAr: isAr,
                  l10n: l10n,
                  onTap: () => widget.onSelectPage(startPage),
                );
              },
            ),
    );
  }
}

class _IndexJuzTile extends StatelessWidget {
  final int juzNum;
  final int startPage;
  final bool isAr;
  final AppLocalizations l10n;
  final VoidCallback onTap;

  const _IndexJuzTile({
    required this.juzNum,
    required this.startPage,
    required this.isAr,
    required this.l10n,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isLandscape =
        MediaQuery.sizeOf(context).width > MediaQuery.sizeOf(context).height;

    return ListTile(
      onTap: onTap,
      contentPadding: EdgeInsets.symmetric(
        horizontal: (isLandscape ? 12.0 : 16.0).w,
        vertical: (isLandscape ? 4.0 : 8.0).h,
      ),
      leading: _IndexNumberBadge(label: '$juzNum', filled: false),
      title: Text(
        l10n.juzListItem(
          isAr ? QuranMetadata.getJuzName(juzNum) : juzNum.toString(),
        ),
        style: TextStyle(
          fontSize: (isLandscape ? 15.5 : 21.0).sp,
          fontWeight: FontWeight.w500,
          color: AppColors.textPrimary,
        ),
      ),
      trailing: Text(
        l10n.pageListItem(
          isAr ? startPage.toArabicDigits : startPage.toString(),
        ),
        style: TextStyle(
          fontSize: (isLandscape ? 13.0 : 16.5).sp,
          color: AppColors.textPrimary.withValues(alpha: 0.6),
        ),
      ),
    );
  }
}

class _IndexNumberBadge extends StatelessWidget {
  final String label;
  final bool filled;

  const _IndexNumberBadge({required this.label, this.filled = true});

  @override
  Widget build(BuildContext context) {
    final isLandscape =
        MediaQuery.sizeOf(context).width > MediaQuery.sizeOf(context).height;

    return Container(
      width: (isLandscape ? 34.0 : 46.0).r,
      height: (isLandscape ? 34.0 : 46.0).r,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: AppColors.accentGold.withValues(alpha: filled ? 0.12 : 0.1),
        shape: BoxShape.circle,
        border: filled
            ? Border.all(
                color: AppColors.accentGold.withValues(alpha: 0.4),
                width: (isLandscape ? 0.8 : 1.0).w,
              )
            : null,
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: (isLandscape ? 13.0 : 16.0).sp,
          fontWeight: FontWeight.w600,
          color: AppColors.accentGold,
        ),
      ),
    );
  }
}
