import 'dart:math' as math;

import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../core/theme/app_colors.dart';

/// A reusable, styled selector dropdown button with auto-scroll and centering
/// used across Audio Settings bottom sheets and the Audio Download Manager view.
class AudioSelectorButton<T> extends StatelessWidget {
  final IconData icon;
  final String label;
  final T value;
  final List<T> items;
  final ValueChanged<T> onChanged;
  final String Function(T) labelBuilder;
  final double height;
  final double? maxHeight;
  final double? itemHeight;
  final double labelFontSize;
  final double valueFontSize;
  final double itemFontSize;
  final double iconSize;
  final double? borderRadius;
  final double? horizontalPadding;
  final double? labelValueGap;
  final bool flipIconInRtl;
  final VoidCallback? onTap;

  const AudioSelectorButton({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
    required this.items,
    required this.onChanged,
    required this.labelBuilder,
    this.height = 50.0,
    this.maxHeight,
    this.itemHeight,
    this.labelFontSize = 10.0,
    this.valueFontSize = 14.0,
    this.itemFontSize = 14.5,
    this.iconSize = 18.0,
    this.borderRadius,
    this.horizontalPadding,
    this.labelValueGap,
    this.flipIconInRtl = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final itemH = itemHeight ?? 42.0;
    final maxH = math.min(maxHeight ?? 210.0, items.length * itemH);
    final effectiveRadius = borderRadius ?? 10.r;
    final effectiveHorizontalPadding = horizontalPadding ?? 12.w;

    final isRtl = Directionality.of(context) == TextDirection.rtl;
    final Widget leadingIcon = flipIconInRtl && isRtl
        ? Transform.flip(
            flipX: true,
            child: Icon(icon, color: AppColors.accentGold, size: iconSize),
          )
        : Icon(icon, color: AppColors.accentGold, size: iconSize);

    final buttonContent = Container(
      constraints: BoxConstraints(minHeight: height),
      width: MediaQuery.sizeOf(context).width,
      padding: EdgeInsets.symmetric(
        horizontal: effectiveHorizontalPadding,
        vertical: 4.5.h,
      ),
      decoration: BoxDecoration(
        color: AppColors.surfaceCream,
        borderRadius: BorderRadius.circular(effectiveRadius),
        border: Border.all(color: AppColors.accentGold.withValues(alpha: 0.4)),
      ),
      child: Row(
        children: [
          leadingIcon,
          SizedBox(width: 8.w),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: labelFontSize,
                    color: AppColors.accentGold,
                    fontWeight: FontWeight.w600,
                    height: 1.25,
                    leadingDistribution: TextLeadingDistribution.even,
                  ),
                ),
                SizedBox(height: labelValueGap ?? 3.h),
                Text(
                  labelBuilder(value),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: valueFontSize,
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.w600,
                    height: 1.28,
                    leadingDistribution: TextLeadingDistribution.even,
                  ),
                ),
              ],
            ),
          ),
          Icon(
            Icons.keyboard_arrow_down_rounded,
            color: AppColors.accentGold,
            size: 20.r,
          ),
        ],
      ),
    );

    if (onTap != null) {
      return InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(effectiveRadius),
        child: buttonContent,
      );
    }

    return LayoutBuilder(
      builder: (context, layoutConstraints) {
        final double menuWidth = layoutConstraints.hasBoundedWidth
            ? layoutConstraints.maxWidth
            : MediaQuery.sizeOf(context).width;
        return PopupMenuButton<T>(
          splashRadius: 0.1,
          position: PopupMenuPosition.under,
          offset: const Offset(0, 4),
          color: AppColors.cardCream,
          elevation: 4,
          menuPadding: EdgeInsets.zero,
          constraints: BoxConstraints(
            minWidth: menuWidth,
            maxWidth: menuWidth,
            maxHeight: maxH,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12.r),
            side: BorderSide(
              color: AppColors.accentGold.withValues(alpha: 0.15),
            ),
          ),
          clipBehavior: Clip.hardEdge,
          onSelected: onChanged,
          itemBuilder: (context) => [
            PopupMenuItem<T>(
              enabled: false,
              padding: EdgeInsets.zero,
              height: maxH,
              child: Directionality(
                textDirection: Directionality.of(context),
                child: _PopupMenuScrollableContent<T>(
                  items: items,
                  value: value,
                  labelBuilder: labelBuilder,
                  menuWidth: menuWidth,
                  maxHeight: maxH,
                  itemHeight: itemH,
                  itemFontSize: itemFontSize,
                ),
              ),
            ),
          ],
          child: buttonContent,
        );
      },
    );
  }
}

class _PopupMenuScrollableContent<T> extends StatefulWidget {
  final List<T> items;
  final T value;
  final String Function(T) labelBuilder;
  final double menuWidth;
  final double maxHeight;
  final double itemHeight;
  final double itemFontSize;

  const _PopupMenuScrollableContent({
    required this.items,
    required this.value,
    required this.labelBuilder,
    required this.menuWidth,
    required this.maxHeight,
    required this.itemHeight,
    required this.itemFontSize,
  });

  @override
  State<_PopupMenuScrollableContent<T>> createState() =>
      _PopupMenuScrollableContentState<T>();
}

class _PopupMenuScrollableContentState<T>
    extends State<_PopupMenuScrollableContent<T>> {
  late final ScrollController _scrollController;

  @override
  void initState() {
    super.initState();
    final index = widget.items.indexOf(widget.value);
    double offset = 0;
    final totalHeight = widget.items.length * widget.itemHeight;
    if (index != -1 && totalHeight > widget.maxHeight) {
      offset =
          (index * widget.itemHeight) -
          (widget.maxHeight / 2) +
          (widget.itemHeight / 2);
      if (offset < 0) offset = 0;
      final maxScroll = totalHeight - widget.maxHeight;
      if (offset > maxScroll) offset = maxScroll;
    }
    _scrollController = ScrollController(initialScrollOffset: offset);
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final totalContentHeight = widget.items.length * widget.itemHeight;
    final contentHeight = math.min(widget.maxHeight, totalContentHeight);
    final selectedBgColor = AppColors.accentGold.withValues(alpha: 0.1);

    // Explicit tight SizedBox satisfies PopupMenu's IntrinsicWidth pass while
    // letting ListView.builder lazily inflate only visible rows (120 FPS even
    // for 286-ayah Surahs like Al-Baqarah).
    return RepaintBoundary(
      child: SizedBox(
        width: widget.menuWidth,
        height: contentHeight,
        child: RawScrollbar(
          controller: _scrollController,
          thumbVisibility: totalContentHeight > widget.maxHeight,
          thickness: 4.0.w,
          radius: Radius.circular(8.r),
          thumbColor: AppColors.accentGold.withValues(alpha: 0.5),
          child: ListView.builder(
            controller: _scrollController,
            padding: EdgeInsets.zero,
            physics: const BouncingScrollPhysics(),
            itemCount: widget.items.length,
            itemExtent: widget.itemHeight,
            scrollCacheExtent: ScrollCacheExtent.pixels(widget.itemHeight * 3),
            addAutomaticKeepAlives: false,
            itemBuilder: (context, index) {
              final item = widget.items[index];
              final isSelected = item == widget.value;
              return InkWell(
                onTap: () => Navigator.pop(context, item),
                child: ColoredBox(
                  color: isSelected ? selectedBgColor : Colors.transparent,
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: 14.w),
                    child: Row(
                      children: [
                        if (isSelected)
                          Padding(
                            padding: EdgeInsetsDirectional.only(end: 8.w),
                            child: Icon(
                              Icons.check_rounded,
                              color: AppColors.accentGold,
                              size: 15.r,
                            ),
                          ),
                        Expanded(
                          child: Text(
                            widget.labelBuilder(item),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: widget.itemFontSize,
                              color: AppColors.textPrimary,
                              fontWeight: isSelected
                                  ? FontWeight.w600
                                  : FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
