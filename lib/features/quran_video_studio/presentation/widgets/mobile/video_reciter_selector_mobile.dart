import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../core/constants/reciter_catalog.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../../l10n/app_localizations.dart';
import '../../../domain/entities/video_enums.dart';
import '../shared/video_reciter_selector_logic_mixin.dart';

class VideoReciterSelectorMobile extends StatefulWidget {
  final String selectedReciter;
  final String? selectedCategory;
  final VideoTextDisplayMode displayMode;
  final int? surahNumber;
  final void Function(String name, String category, String path)
  onReciterSelected;

  const VideoReciterSelectorMobile({
    super.key,
    required this.selectedReciter,
    this.selectedCategory,
    this.displayMode = VideoTextDisplayMode.lineByLine,
    this.surahNumber,
    required this.onReciterSelected,
  });

  @override
  State<VideoReciterSelectorMobile> createState() =>
      _VideoReciterSelectorMobileState();
}

class _VideoReciterSelectorMobileState extends State<VideoReciterSelectorMobile>
    with VideoReciterSelectorLogicMixin<VideoReciterSelectorMobile> {
  @override
  String get selectorSelectedReciter => widget.selectedReciter;

  @override
  String? get selectorSelectedCategory => widget.selectedCategory;

  @override
  VideoTextDisplayMode get selectorDisplayMode => widget.displayMode;

  @override
  int? get selectorSurahNumber => widget.surahNumber;

  @override
  void Function(String name, String category, String path)
  get selectorOnReciterSelected => widget.onReciterSelected;

  @override
  bool get useDialogForAllReciters => false;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final currentReciters = resolveCurrentRecitersAndScheduleFallback();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 1. Header & View All button
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                Text(
                  l10n.videoStudioReciter,
                  style: TextStyle(
                    fontSize: 13.sp,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
              ],
            ),
            InkWell(
              onTap: () => showAllRecitersModal(context),
              borderRadius: BorderRadius.circular(8.r),
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: 6.w, vertical: 2.h),
                child: Text(
                  l10n.videoStudioViewAll,
                  style: TextStyle(
                    fontSize: 11.sp,
                    fontWeight: FontWeight.w600,
                    color: AppColors.accentGold,
                  ),
                ),
              ),
            ),
          ],
        ),
        SizedBox(height: 8.h),

        // 2. Category Selector Chips (مرتل / مجود / المصحف المعلم)
        SizedBox(
          height: 32.h,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            itemCount: recitersByCategory.keys.length,
            separatorBuilder: (_, _) => SizedBox(width: 8.w),
            itemBuilder: (context, index) {
              final cat = recitersByCategory.keys.elementAt(index);
              final isCatSelected = cat == activeCategory;
              return InkWell(
                onTap: () => selectReciterCategory(cat),
                borderRadius: BorderRadius.circular(16.r),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  padding: EdgeInsets.symmetric(
                    horizontal: 14.w,
                    vertical: 4.h,
                  ),
                  decoration: BoxDecoration(
                    color: isCatSelected
                        ? AppColors.accentGold
                        : AppColors.accentGold.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(16.r),
                    border: Border.all(
                      color: isCatSelected
                          ? AppColors.accentGold
                          : AppColors.accentGold.withValues(alpha: 0.25),
                      width: 1,
                    ),
                  ),
                  child: Center(
                    child: Text(
                      ReciterCatalog.localizeCategory(context, cat),
                      style: TextStyle(
                        fontSize: 11.5.sp,
                        fontWeight: isCatSelected
                            ? FontWeight.w600
                            : FontWeight.w500,
                        color: isCatSelected
                            ? Colors.white
                            : AppColors.textPrimary,
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        SizedBox(height: 8.h),

        // 3. Reciters List for the active category
        SizedBox(
          height: 38.h,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            itemCount: currentReciters.length,
            separatorBuilder: (_, _) => SizedBox(width: 8.w),
            itemBuilder: (context, index) {
              final reciter = currentReciters[index];
              final isSelected = reciter['name'] == widget.selectedReciter;
              final reciterDisplayName = ReciterCatalog.localizeReciter(
                context,
                reciter['name']!,
              );

              return InkWell(
                onTap: () {
                  widget.onReciterSelected(
                    reciter['name']!,
                    activeCategory,
                    reciter['path']!,
                  );
                },
                borderRadius: BorderRadius.circular(20.r),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  padding: EdgeInsets.symmetric(
                    horizontal: 14.w,
                    vertical: 6.h,
                  ),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? AppColors.accentGold.withValues(alpha: 0.15)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(20.r),
                    border: Border.all(
                      color: isSelected
                          ? AppColors.accentGold
                          : AppColors.accentGold.withValues(alpha: 0.25),
                      width: isSelected ? 1.5 : 1,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.record_voice_over_rounded,
                        size: 13.sp,
                        color: isSelected
                            ? AppColors.accentGold
                            : AppColors.textPrimary.withValues(alpha: 0.6),
                      ),
                      SizedBox(width: 6.w),
                      Text(
                        reciterDisplayName,
                        style: TextStyle(
                          fontSize: 11.5.sp,
                          fontWeight: isSelected
                              ? FontWeight.w600
                              : FontWeight.w500,
                          color: isSelected
                              ? AppColors.accentGold
                              : AppColors.textPrimary,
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
}
