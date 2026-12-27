import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../l10n/app_localizations.dart';
import '../../../domain/entities/ayah_repeat_range.dart';
import '../../bloc/audio_bloc.dart';
import '../../bloc/audio_event.dart';

/// Compact indicator badge shown inside `MediaControlBar` ONLY when an
/// [AyahRepeatRange] is active. Renders `SizedBox.shrink()` during normal
/// continuous playback so zero extra pixels or rebuilds occur.
class AudioRangeActivePill extends StatelessWidget {
  final bool compact;
  final EdgeInsetsGeometry? margin;

  const AudioRangeActivePill({super.key, this.compact = false, this.margin});

  static String _formatNum(int value, bool isAr) {
    final s = value.toString();
    if (!isAr) return s;
    const digits = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];
    final buf = StringBuffer();
    for (int i = 0; i < s.length; i++) {
      final c = s.codeUnitAt(i);
      if (c >= 48 && c <= 57) {
        buf.write(digits[c - 48]);
      } else {
        buf.writeCharCode(c);
      }
    }
    return buf.toString();
  }

  @override
  Widget build(BuildContext context) {
    final audioBloc = context.read<AudioBloc>();
    return ValueListenableBuilder<AyahRepeatRangeProgress?>(
      valueListenable: audioBloc.repeatRangeProgressListenable,
      builder: (context, progress, _) {
        if (progress == null) return const SizedBox.shrink();

        final isAr = Localizations.localeOf(context).languageCode == 'ar';
        final l10n = AppLocalizations.of(context);
        final r = progress.range;
        final startStr = _formatNum(r.startAyah, isAr);
        final endStr = _formatNum(r.endAyah, isAr);
        final rangeText = r.startAyah == r.endAyah
            ? startStr
            : '$startStr–$endStr';
        final cycleText = progress.isInfinite
            ? '∞'
            : '${_formatNum(progress.currentCycle, isAr)}/${_formatNum(r.repeatCount, isAr)}';

        final pill = Container(
          margin: margin,
          padding: EdgeInsets.symmetric(
            horizontal: compact ? 7.w : 10.w,
            vertical: compact ? 2.5.h : 3.5.h,
          ),
          decoration: BoxDecoration(
            color: AppColors.accentGold.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(12.r),
            border: Border.all(
              color: AppColors.accentGold.withValues(alpha: 0.45),
              width: 0.9,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.repeat_rounded,
                size: compact ? 12.sp : 13.5.sp,
                color: AppColors.bronzeDark,
              ),
              SizedBox(width: 4.w),
              Text(
                '$rangeText  •  $cycleText',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: compact ? 10.5.sp : 11.5.sp,
                  fontWeight: FontWeight.w700,
                  color: AppColors.inkBrown,
                ),
              ),
              SizedBox(width: 5.w),
              Tooltip(
                message: l10n?.audioRangeClearTooltip ?? '',
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => audioBloc.add(const ClearAyahRepeatRange()),
                  child: Container(
                    padding: EdgeInsets.all(1.5.r),
                    decoration: BoxDecoration(
                      color: AppColors.inkBrown.withValues(alpha: 0.08),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.close_rounded,
                      size: compact ? 11.5.sp : 13.sp,
                      color: AppColors.inkBrown,
                    ),
                  ),
                ),
              ),
            ],
          ),
        );

        return compact ? pill : Center(child: pill);
      },
    );
  }
}
