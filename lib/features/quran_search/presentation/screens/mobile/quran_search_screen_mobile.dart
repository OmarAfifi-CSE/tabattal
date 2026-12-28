import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../core/constants/quran_metadata.dart';
import '../../../../../core/constants/quran_topics.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_text_styles.dart';
import '../../../../../core/utils/arabic_text_utils.dart';
import '../../../../../l10n/app_localizations.dart';
import '../shared/quran_search_logic_mixin.dart';

class QuranSearchScreenMobile extends StatefulWidget {
  const QuranSearchScreenMobile({super.key});

  @override
  State<QuranSearchScreenMobile> createState() =>
      _QuranSearchScreenMobileState();
}

class _QuranSearchScreenMobileState extends State<QuranSearchScreenMobile>
    with QuranSearchLogicMixin<QuranSearchScreenMobile> {
  @override
  Widget build(BuildContext context) {
    final isAr = Localizations.localeOf(context).languageCode == 'ar';
    final content = Scaffold(
      backgroundColor: AppColors.surfaceCream,
      body: SafeArea(
        child: Column(
          children: [
            _buildHeader(context),
            SizedBox(height: 10.h),
            Expanded(child: _buildBody()),
          ],
        ),
      ),
    );
    return Directionality(
      textDirection: isAr ? TextDirection.rtl : TextDirection.ltr,
      child: GestureDetector(
        onTap: () => FocusScope.of(context).unfocus(),
        behavior: HitTestBehavior.opaque,
        child: content,
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final isAr = Localizations.localeOf(context).languageCode == 'ar';

    final backButton = GestureDetector(
      onTap: () => Navigator.pop(context),
      child: Container(
        padding: EdgeInsets.all(10.r),
        decoration: BoxDecoration(
          color: AppColors.borderLight,
          borderRadius: BorderRadius.circular(12.r),
          border: Border.all(color: AppColors.borderMedium, width: 1.w),
        ),
        child: Icon(
          Icons.arrow_forward_rounded,
          color: AppColors.textPrimary,
          size: 24.r,
        ),
      ),
    );

    final searchField = Expanded(
      child: TapRegion(
        groupId: EditableText,
        child: Container(
          height: 50.h,
          decoration: BoxDecoration(
            color: AppColors.cardCream,
            borderRadius: BorderRadius.circular(12.r),
            border: Border.all(color: AppColors.borderMedium, width: 1.w),
          ),
          child: Row(
            children: [
              SizedBox(width: 12.w),
              Icon(
                Icons.search_rounded,
                color: AppColors.textPrimary,
                size: 24.r,
              ),
              SizedBox(width: 8.w),
              Expanded(
                child: TextField(
                  controller: searchController,
                  textAlignVertical: TextAlignVertical.center,
                  style: TextStyle(
                    fontSize: 16.sp,
                    color: AppColors.textPrimary,
                  ),
                  onChanged: onSearchChanged,
                  onTapOutside: (_) =>
                      FocusManager.instance.primaryFocus?.unfocus(),
                  textDirection: isAr ? TextDirection.rtl : TextDirection.ltr,
                  textAlign: isAr ? TextAlign.right : TextAlign.left,
                  autofocus: false,
                  decoration: InputDecoration(
                    hintText: l10n.searchHint,
                    hintStyle: TextStyle(
                      color: AppColors.textPrimary.withValues(alpha: 0.38),
                      fontSize: 16.sp,
                    ),
                    border: InputBorder.none,
                    isDense: true,
                    contentPadding: EdgeInsets.symmetric(vertical: 10.h),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 16.0.w, vertical: 8.0.h),
      child: Row(
        children: isAr
            ? [backButton, SizedBox(width: 12.w), searchField]
            : [searchField, SizedBox(width: 12.w), backButton],
      ),
    );
  }

  Widget _buildTopicsSection(AppLocalizations l10n) {
    return SingleChildScrollView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 16.h),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(height: 16.h),
          Center(
            child: Icon(
              Icons.search_rounded,
              size: 150.r,
              color: AppColors.accentGold.withValues(alpha: 0.5),
            ),
          ),
          SizedBox(height: 12.h),
          Center(
            child: Text(
              l10n.searchByHint,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 18.sp,
                height: 1.6,
                color: AppColors.textPrimary.withValues(alpha: 0.6),
              ),
            ),
          ),
          SizedBox(height: 90.h),
          Row(
            children: [
              Icon(
                Icons.grid_view_rounded,
                size: 26.r,
                color: AppColors.accentGold,
              ),
              SizedBox(width: 8.w),
              Flexible(
                child: Text(
                  l10n.topicSectionsTitle,
                  style: TextStyle(
                    fontSize: 20.sp,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: 20.h),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              crossAxisSpacing: 10.w,
              mainAxisSpacing: 10.h,
              mainAxisExtent: 48.h,
            ),
            itemCount: QuranTopics.topics.length,
            itemBuilder: (context, index) {
              final topic = QuranTopics.topics[index];
              final title = topic.getTitle(l10n);
              return GestureDetector(
                onTap: () => selectTopic(topic),
                child: Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: 10.w,
                    vertical: 8.h,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.cardCream,
                    borderRadius: BorderRadius.circular(12.r),
                    border: Border.all(
                      color: AppColors.accentGold.withValues(alpha: 0.3),
                      width: 1.w,
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(topic.icon, size: 20.r, color: AppColors.accentGold),
                      SizedBox(width: 8.w),
                      Flexible(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            title,
                            maxLines: 1,
                            style: TextStyle(
                              fontSize: 16.sp,
                              fontWeight: FontWeight.w500,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildTopicHeader(AppLocalizations l10n) {
    final topicTitle = selectedTopic!.getTitle(l10n);
    final langCode = Localizations.localeOf(context).languageCode;

    return Container(
      color: AppColors.cardCream.withValues(alpha: 0.5),
      padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 10.h),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    selectedTopic!.icon,
                    size: 20.r,
                    color: AppColors.accentGold,
                  ),
                  SizedBox(width: 8.w),
                  Text(
                    topicTitle,
                    style: TextStyle(
                      fontSize: 16.sp,
                      fontWeight: FontWeight.w600,
                      color: AppColors.accentGold,
                    ),
                  ),
                ],
              ),
              IconButton(
                icon: Icon(
                  Icons.close_rounded,
                  size: 22.r,
                  color: AppColors.textPrimary,
                ),
                onPressed: clearSelectedTopic,
              ),
            ],
          ),
          if (selectedTopic!.subTopics != null &&
              selectedTopic!.subTopics!.isNotEmpty) ...[
            SizedBox(height: 8.h),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  GestureDetector(
                    onTap: () => selectSubTopic(null),
                    child: Container(
                      padding: EdgeInsets.symmetric(
                        horizontal: 12.w,
                        vertical: 6.h,
                      ),
                      margin: EdgeInsets.only(left: 4.w, right: 4.w),
                      decoration: BoxDecoration(
                        color: selectedSubTopic == null
                            ? AppColors.accentGold
                            : AppColors.cardCream,
                        borderRadius: BorderRadius.circular(20.r),
                        border: Border.all(
                          color: AppColors.accentGold.withValues(alpha: 0.3),
                          width: 1.w,
                        ),
                      ),
                      child: Text(
                        l10n.searchFilterAll,
                        style: TextStyle(
                          fontSize: 12.sp,
                          fontWeight: selectedSubTopic == null
                              ? FontWeight.w600
                              : FontWeight.w500,
                          color: selectedSubTopic == null
                              ? Colors.white
                              : AppColors.textPrimary,
                        ),
                      ),
                    ),
                  ),
                  ...selectedTopic!.subTopics!.map((sub) {
                    final isSelected = selectedSubTopic?.id == sub.id;
                    return GestureDetector(
                      onTap: () => selectSubTopic(sub),
                      child: Container(
                        padding: EdgeInsets.symmetric(
                          horizontal: 12.w,
                          vertical: 6.h,
                        ),
                        margin: EdgeInsets.only(left: 4.w, right: 4.w),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? AppColors.accentGold
                              : AppColors.cardCream,
                          borderRadius: BorderRadius.circular(20.r),
                          border: Border.all(
                            color: AppColors.accentGold.withValues(alpha: 0.3),
                            width: 1.w,
                          ),
                        ),
                        child: Text(
                          sub.getNameForLocale(langCode),
                          style: TextStyle(
                            fontSize: 12.sp,
                            fontWeight: isSelected
                                ? FontWeight.w600
                                : FontWeight.w500,
                            color: isSelected
                                ? Colors.white
                                : AppColors.textPrimary,
                          ),
                        ),
                      ),
                    );
                  }),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildBody() {
    final l10n = AppLocalizations.of(context)!;
    final langCode = Localizations.localeOf(context).languageCode;
    final isAr = langCode == 'ar';

    if (selectedTopic != null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildTopicHeader(l10n),
          if (isLoading)
            Expanded(
              child: Center(
                child: CupertinoActivityIndicator(
                  color: AppColors.accentGold,
                  radius: 14.r,
                ),
              ),
            )
          else if (results.isEmpty)
            Expanded(
              child: Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.search_off_rounded,
                      size: 52.r,
                      color: AppColors.textPrimary.withValues(alpha: 0.3),
                    ),
                    SizedBox(height: 12.h),
                    Text(
                      l10n.noResults,
                      style: TextStyle(
                        fontSize: 18.sp,
                        color: AppColors.textPrimary.withValues(alpha: 0.6),
                      ),
                    ),
                  ],
                ),
              ),
            )
          else
            Expanded(
              child: ListView.separated(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: EdgeInsets.all(16.r),
                itemCount: results.length,
                separatorBuilder: (_, _) =>
                    Divider(color: AppColors.divider, height: 1.h),
                itemBuilder: (context, index) {
                  final verse = results[index];
                  return GestureDetector(
                    onTap: () =>
                        navigateToPage(verse.page, verseKey: verse.verseKey),
                    child: Padding(
                      padding: EdgeInsets.symmetric(vertical: 12.0.h),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                l10n.pageListItem(
                                  !isAr
                                      ? verse.page.toString()
                                      : verse.page.toArabicDigits,
                                ),
                                style: TextStyle(
                                  fontSize: 12.sp,
                                  color: AppColors.textPrimary.withValues(
                                    alpha: 0.6,
                                  ),
                                ),
                              ),
                              Text(
                                l10n.surahAndAyah(
                                  !isAr
                                      ? QuranMetadata.getSurahNameForLocale(
                                          langCode,
                                          verse.surah,
                                        )
                                      : QuranMetadata.getSurahName(verse.surah),
                                  !isAr
                                      ? verse.ayah.toString()
                                      : verse.ayah.toArabicDigits,
                                ),
                                style: TextStyle(
                                  fontSize: 14.sp,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.accentGold,
                                ),
                              ),
                            ],
                          ),
                          SizedBox(height: 8.h),
                          RichText(
                            textAlign: TextAlign.right,
                            textDirection: TextDirection.rtl,
                            text: TextSpan(
                              style: AppTextStyles.quranText.copyWith(
                                fontSize: 22.sp,
                                height: 1.5,
                                color: AppColors.textPrimary,
                              ),
                              children: [
                                TextSpan(
                                  text:
                                      ArabicTextUtils.removeExtendedUthmaniChars(
                                        verse.textUthmani,
                                      ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
        ],
      );
    }

    if (searchController.text.trim().isEmpty) {
      return _buildTopicsSection(l10n);
    }

    if (isLoading) {
      return Center(
        child: CupertinoActivityIndicator(
          color: AppColors.accentGold,
          radius: 14.r,
        ),
      );
    }

    if (isNumericSearch) {
      return _buildNumericResults();
    }

    final matchingSurahs = getMatchingSurahs(searchController.text);

    if (results.isEmpty && matchingSurahs.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.search_off_rounded,
              size: 52.r,
              color: AppColors.textPrimary.withValues(alpha: 0.3),
            ),
            SizedBox(height: 12.h),
            Text(
              l10n.noResults,
              style: TextStyle(
                fontSize: 18.sp,
                color: AppColors.textPrimary.withValues(alpha: 0.6),
              ),
            ),
          ],
        ),
      );
    }

    final surahCards = matchingSurahs.map((surahNum) {
      final surahName = QuranMetadata.getSurahNameForLocale(langCode, surahNum);
      final surahPage = surahPageMap[surahNum] ?? 1;
      return _buildActionCard(
        title: l10n.goToSurahTitle(surahName, surahNum, surahPage),
        icon: Icons.menu_book_rounded,
        onTap: () => navigateToPage(surahPage),
      );
    }).toList();

    final totalCount = surahCards.length + results.length;

    return ListView.separated(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: EdgeInsets.all(16.r),
      itemCount: totalCount,
      separatorBuilder: (_, _) =>
          Divider(color: AppColors.divider, height: 1.h),
      itemBuilder: (context, index) {
        if (index < surahCards.length) {
          return surahCards[index];
        }

        final verse = results[index - surahCards.length];
        return GestureDetector(
          onTap: () => navigateToPage(verse.page, verseKey: verse.verseKey),
          child: Padding(
            padding: EdgeInsets.symmetric(vertical: 12.0.h),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      l10n.pageListItem(
                        !isAr
                            ? verse.page.toString()
                            : verse.page.toArabicDigits,
                      ),
                      style: TextStyle(
                        fontSize: 12.sp,
                        color: AppColors.textPrimary.withValues(alpha: 0.6),
                      ),
                    ),
                    Text(
                      l10n.surahAndAyah(
                        !isAr
                            ? QuranMetadata.getSurahNameForLocale(
                                langCode,
                                verse.surah,
                              )
                            : QuranMetadata.getSurahName(verse.surah),
                        !isAr
                            ? verse.ayah.toString()
                            : verse.ayah.toArabicDigits,
                      ),
                      style: TextStyle(
                        fontSize: 14.sp,
                        fontWeight: FontWeight.w600,
                        color: AppColors.accentGold,
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 8.h),
                RichText(
                  textAlign: TextAlign.right,
                  textDirection: TextDirection.rtl,
                  text: TextSpan(
                    style: AppTextStyles.quranText.copyWith(
                      fontSize: 22.sp,
                      height: 1.5,
                      color: AppColors.textPrimary,
                    ),
                    children: getHighlightedUthmani(
                      verse.textClean,
                      ArabicTextUtils.removeExtendedUthmaniChars(
                        verse.textUthmani,
                      ),
                      searchController.text,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildNumericResults() {
    final l10n = AppLocalizations.of(context)!;
    final langCode = Localizations.localeOf(context).languageCode;
    final isAr = langCode == 'ar';
    final number =
        int.tryParse(normalizeArabicNumbers(searchController.text.trim())) ?? 1;
    final cards = <Widget>[];

    if (number >= 1 && number <= 604) {
      cards.add(
        _buildActionCard(
          title: l10n.goToPageTitle(number),
          icon: Icons.menu_book_rounded,
          onTap: () => navigateToPage(number),
        ),
      );
    }

    if (number >= 1 && number <= 30) {
      final juzPage = QuranSearchLogicMixin.juzStartPages[number - 1];
      final juzName = QuranMetadata.getJuzNameForLocale(langCode, number);
      cards.add(
        _buildActionCard(
          title: l10n.goToJuzTitle(juzName, number, juzPage),
          icon: Icons.pie_chart_rounded,
          onTap: () => navigateToPage(juzPage),
        ),
      );
    }

    if (number >= 1 && number <= 114) {
      final surahName = QuranMetadata.getSurahNameForLocale(langCode, number);
      final surahPage = surahPageMap[number];
      if (surahPage != null) {
        cards.add(
          _buildActionCard(
            title: l10n.goToSurahTitle(surahName, number, surahPage),
            icon: Icons.my_library_books_rounded,
            onTap: () => navigateToPage(surahPage),
          ),
        );
      } else if (!surahMapLoaded) {
        cards.add(
          Center(
            child: Padding(
              padding: EdgeInsets.all(8.0.r),
              child: CupertinoActivityIndicator(
                color: AppColors.accentGold,
                radius: 10.r,
              ),
            ),
          ),
        );
      }
    }

    if (cards.isEmpty) {
      return Center(
        child: Text(
          l10n.outOfRange(!isAr ? number.toString() : number.toArabicDigits),
          style: TextStyle(
            fontSize: 16.sp,
            color: AppColors.textPrimary.withValues(alpha: 0.6),
          ),
        ),
      );
    }

    return ListView(
      padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.h),
      children: cards,
    );
  }

  Widget _buildActionCard({
    required String title,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    final isAr = Localizations.localeOf(context).languageCode == 'ar';
    return Card(
      margin: EdgeInsets.only(bottom: 12.h),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14.r)),
      color: AppColors.cardCream,
      elevation: 0.r,
      child: ListTile(
        onTap: onTap,
        contentPadding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.h),
        leading: Container(
          width: 44.w,
          height: 44.h,
          decoration: BoxDecoration(
            color: AppColors.accentGold.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(10.r),
          ),
          child: Icon(icon, color: AppColors.accentGold, size: 22.r),
        ),
        title: Text(
          title,
          textAlign: isAr ? TextAlign.right : TextAlign.left,
          textDirection: isAr ? TextDirection.rtl : TextDirection.ltr,
          style: TextStyle(
            fontSize: 16.sp,
            fontWeight: FontWeight.w500,
            color: AppColors.textPrimary,
          ),
        ),
        trailing: Icon(
          Icons.arrow_back_ios_rounded,
          size: 16.r,
          color: AppColors.textPrimary.withValues(alpha: 0.4),
        ),
      ),
    );
  }
}
