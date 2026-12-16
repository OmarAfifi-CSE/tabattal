import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../core/constants/reciter_catalog.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/utils/reciter_localization.dart';
import '../../../../../l10n/app_localizations.dart';

/// A luxury, informative notice banner displayed when an untimed reciter
/// is selected. Clarifies that the recitation plays the full surah audio
/// without synchronized verse-by-verse highlighting, specific to the chosen reciter or surah.
class ListeningOnlyNoticeBanner extends StatelessWidget {
  final EdgeInsetsGeometry? margin;
  final bool compact;
  final String? reciterName;
  final String? reciterPath;
  final int? surahNumber;

  const ListeningOnlyNoticeBanner({
    super.key,
    this.margin,
    this.compact = false,
    this.reciterName,
    this.reciterPath,
    this.surahNumber,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    final String titleText;
    final String descriptionText;

    final isSpecificSurah =
        reciterPath != null &&
        surahNumber != null &&
        (ReciterCatalog.surahSpecificUntimedReciterPaths[reciterPath]?.contains(
              surahNumber,
            ) ??
            false);

    if (reciterName != null && reciterName!.isNotEmpty) {
      final displayName = ReciterLocalization.localize(context, reciterName!);

      if (isSpecificSurah) {
        titleText = l10n.listeningOnlySurahTitle;
        descriptionText = l10n.listeningOnlySurahDesc(displayName);
      } else {
        titleText = l10n.listeningOnlyReciterTitle;
        descriptionText = l10n.listeningOnlyReciterDesc(displayName);
      }
    } else {
      titleText = l10n.listeningOnlyCategoryTitle;
      descriptionText = l10n.listeningOnlyCategoryDesc;
    }

    return Container(
      margin: margin ?? EdgeInsets.symmetric(horizontal: 16.w, vertical: 6.h),
      padding: EdgeInsets.symmetric(
        horizontal: 12.w,
        vertical: compact ? 8.h : 10.h,
      ),
      decoration: BoxDecoration(
        color: AppColors.accentGold.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12.r),
        border: Border.all(
          color: AppColors.accentGold.withValues(alpha: 0.35),
          width: 1.2,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            padding: EdgeInsets.all(compact ? 6.r : 8.r),
            decoration: BoxDecoration(
              color: AppColors.accentGold.withValues(alpha: 0.15),
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.headphones_rounded,
              color: AppColors.accentGold,
              size: compact ? 16.sp : 18.sp,
            ),
          ),
          SizedBox(width: 10.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  titleText,
                  style: TextStyle(
                    fontSize: compact ? 12.sp : 13.sp,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                    height: 1.3,
                  ),
                ),
                SizedBox(height: 4.h),
                Text(
                  descriptionText,
                  style: TextStyle(
                    fontSize: compact ? 10.5.sp : 11.5.sp,
                    color: AppColors.textSecondary,
                    height: 1.55,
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
