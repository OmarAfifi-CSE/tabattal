import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../../core/constants/quran_metadata.dart';
import '../../../../../../core/theme/app_colors.dart';
import '../../../../../../core/utils/arabic_text_utils.dart';
import '../../../../../../l10n/app_localizations.dart';
import '../shared/quran_index_logic_mixin.dart';

class QuranIndexViewMobile extends StatefulWidget {
  final int initialIndex;

  const QuranIndexViewMobile({super.key, this.initialIndex = 0});

  @override
  State<QuranIndexViewMobile> createState() => _QuranIndexViewMobileState();
}

class _QuranIndexViewMobileState extends State<QuranIndexViewMobile>
    with
        SingleTickerProviderStateMixin,
        QuranIndexLogicMixin<QuranIndexViewMobile> {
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
            fontSize: 22.sp,
          ),
        ),
        leading: IconButton(
          icon: Icon(
            Icons.arrow_back_rounded,
            color: AppColors.textPrimary,
            size: 24.sp,
          ),
          onPressed: () => Navigator.pop(context),
        ),
        bottom: TabBar(
          controller: tabController,
          labelColor: AppColors.accentGold,
          unselectedLabelColor: AppColors.textPrimary.withValues(alpha: 0.54),
          indicatorColor: AppColors.accentGold,
          labelStyle: TextStyle(fontSize: 18.sp, fontWeight: FontWeight.w600),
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
            _IndexSearchBarMobile(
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

class _IndexSearchBarMobile extends StatelessWidget {
  final TextEditingController controller;
  final bool hasQuery;
  final String hintText;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;

  const _IndexSearchBarMobile({
    required this.controller,
    required this.hasQuery,
    required this.hintText,
    required this.onChanged,
    required this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(16.w, 10.h, 16.w, 6.h),
      child: TapRegion(
        groupId: EditableText,
        child: Container(
          height: 44.h,
          decoration: BoxDecoration(
            color: AppColors.cardCream,
            borderRadius: BorderRadius.circular(12.r),
            border: Border.all(
              color: hasQuery
                  ? AppColors.accentGold
                  : AppColors.accentGold.withValues(alpha: 0.28),
              width: 1.2,
            ),
          ),
          padding: EdgeInsets.symmetric(horizontal: 12.w),
          child: Row(
            children: [
              Icon(
                Icons.search_rounded,
                color: AppColors.accentGold,
                size: 20.sp,
              ),
              SizedBox(width: 8.w),
              Expanded(
                child: TextField(
                  controller: controller,
                  onChanged: onChanged,
                  onTapOutside: (_) =>
                      FocusManager.instance.primaryFocus?.unfocus(),
                  style: TextStyle(
                    fontSize: 14.sp,
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.w500,
                  ),
                  decoration: InputDecoration(
                    hintText: hintText,
                    hintStyle: TextStyle(
                      fontSize: 13.sp,
                      color: AppColors.textSecondary.withValues(alpha: 0.65),
                    ),
                    border: InputBorder.none,
                    isDense: true,
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
              ),
              if (hasQuery)
                GestureDetector(
                  onTap: onClear,
                  child: Padding(
                    padding: EdgeInsets.all(4.r),
                    child: Icon(
                      Icons.cancel_rounded,
                      color: AppColors.accentGold,
                      size: 18.sp,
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

class _IndexEmptyStateMobile extends StatelessWidget {
  final String message;

  const _IndexEmptyStateMobile({required this.message});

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
              size: 42.sp,
              color: AppColors.accentGold.withValues(alpha: 0.55),
            ),
            SizedBox(height: 10.h),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 15.sp,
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

    if (widget.surahNumbers.isEmpty) {
      return _IndexEmptyStateMobile(message: l10n.verseCardNoSurahResults);
    }

    return Directionality(
      textDirection: isAr ? TextDirection.rtl : TextDirection.ltr,
      child: ListView.builder(
        controller: widget.scrollController,
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: EdgeInsets.fromLTRB(
          16.w,
          4.h,
          16.w,
          MediaQuery.paddingOf(context).bottom,
        ),
        itemCount: widget.surahNumbers.length,
        itemExtent: 66.h,
        itemBuilder: (context, index) {
          final surahNum = widget.surahNumbers[index];
          final startPage = widget.getStartPage(surahNum);
          final surahName = isAr
              ? QuranMetadata.getSurahName(surahNum)
              : QuranMetadata.getSurahNameEnglish(surahNum);

          return _IndexSurahTile(
            key: ValueKey('surah_$surahNum'),
            surahNum: surahNum,
            startPage: startPage,
            surahName: surahName,
            isAr: isAr,
            l10n: l10n,
            showDivider: index < widget.surahNumbers.length - 1,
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
  final bool showDivider;
  final VoidCallback onTap;

  const _IndexSurahTile({
    super.key,
    required this.surahNum,
    required this.startPage,
    required this.surahName,
    required this.isAr,
    required this.l10n,
    this.showDivider = true,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 4.h),
        decoration: BoxDecoration(
          border: showDivider
              ? Border(
                  bottom: BorderSide(color: AppColors.divider, width: 1.h),
                )
              : null,
        ),
        child: Row(
          children: [
            _IndexNumberBadge(label: '$surahNum', filled: true),
            SizedBox(width: 14.w),
            Expanded(
              child: Text(
                l10n.surahListItem(surahName),
                style: TextStyle(
                  fontSize: 18.sp,
                  fontWeight: FontWeight.w500,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
            Text(
              l10n.pageListItem(
                isAr ? startPage.toArabicDigits : startPage.toString(),
              ),
              style: TextStyle(
                fontSize: 14.sp,
                color: AppColors.textPrimary.withValues(alpha: 0.6),
              ),
            ),
          ],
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

    if (widget.juzNumbers.isEmpty) {
      return _IndexEmptyStateMobile(message: l10n.indexNoJuzResults);
    }

    return Directionality(
      textDirection: isAr ? TextDirection.rtl : TextDirection.ltr,
      child: ListView.builder(
        controller: widget.scrollController,
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: EdgeInsets.fromLTRB(
          16.w,
          4.h,
          16.w,
          MediaQuery.paddingOf(context).bottom,
        ),
        itemCount: widget.juzNumbers.length,
        itemExtent: 66.h,
        itemBuilder: (context, index) {
          final juzNum = widget.juzNumbers[index];
          final startPage = widget.getStartPage(juzNum);

          return _IndexJuzTile(
            key: ValueKey('juz_$juzNum'),
            juzNum: juzNum,
            startPage: startPage,
            isAr: isAr,
            l10n: l10n,
            showDivider: index < widget.juzNumbers.length - 1,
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
  final bool showDivider;
  final VoidCallback onTap;

  const _IndexJuzTile({
    super.key,
    required this.juzNum,
    required this.startPage,
    required this.isAr,
    required this.l10n,
    this.showDivider = true,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 4.h),
        decoration: BoxDecoration(
          border: showDivider
              ? Border(
                  bottom: BorderSide(color: AppColors.divider, width: 1.h),
                )
              : null,
        ),
        child: Row(
          children: [
            _IndexNumberBadge(label: '$juzNum', filled: false),
            SizedBox(width: 14.w),
            Expanded(
              child: Text(
                l10n.juzListItem(
                  isAr ? QuranMetadata.getJuzName(juzNum) : juzNum.toString(),
                ),
                style: TextStyle(
                  fontSize: 18.sp,
                  fontWeight: FontWeight.w500,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
            Text(
              l10n.pageListItem(
                isAr ? startPage.toArabicDigits : startPage.toString(),
              ),
              style: TextStyle(
                fontSize: 14.sp,
                color: AppColors.textPrimary.withValues(alpha: 0.6),
              ),
            ),
          ],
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
    return Container(
      width: 40.r,
      height: 40.r,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: AppColors.accentGold.withValues(alpha: filled ? 0.12 : 0.1),
        shape: BoxShape.circle,
        border: filled
            ? Border.all(
                color: AppColors.accentGold.withValues(alpha: 0.4),
                width: 1.w,
              )
            : null,
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 14.sp,
          fontWeight: FontWeight.w600,
          color: AppColors.accentGold,
        ),
      ),
    );
  }
}
