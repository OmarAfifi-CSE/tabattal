import 'package:equatable/equatable.dart';

import '../../../../core/constants/quran_metadata.dart';

/// Immutable configuration for repeating a contiguous range of ayahs
/// (`[startAyah..endAyah]`) inside a single Surah.
class AyahRepeatRange extends Equatable {
  final int surahNumber;
  final int startAyah;
  final int endAyah;

  /// How many times to play the full `[startAyah..endAyah]` range:
  /// - `-1` = continuous / infinite loop
  /// - `1`  = play the range once and stop cleanly
  /// - `>1` = repeat the full range [repeatCount] times then stop cleanly
  final int repeatCount;

  const AyahRepeatRange({
    required this.surahNumber,
    required this.startAyah,
    required this.endAyah,
    this.repeatCount = 3,
  });

  /// Returns a safely clamped copy guaranteed to satisfy
  /// `1 <= surahNumber <= 114` and `1 <= startAyah <= endAyah <= surahLength`.
  AyahRepeatRange normalized() {
    final safeSurah = surahNumber.clamp(1, 114);
    final maxAyah = QuranMetadata.surahLengthOf(safeSurah);
    final safeStart = startAyah.clamp(1, maxAyah);
    final safeEnd = endAyah.clamp(safeStart, maxAyah);
    final safeRepeat = repeatCount == -1
        ? -1
        : (repeatCount < 1 ? 1 : repeatCount);
    return AyahRepeatRange(
      surahNumber: safeSurah,
      startAyah: safeStart,
      endAyah: safeEnd,
      repeatCount: safeRepeat,
    );
  }

  bool get isInfinite => repeatCount == -1;

  int get ayahCount => endAyah - startAyah + 1;

  bool contains(int surah, int ayah) =>
      surah == surahNumber && ayah >= startAyah && ayah <= endAyah;

  AyahRepeatRange copyWith({
    int? surahNumber,
    int? startAyah,
    int? endAyah,
    int? repeatCount,
  }) {
    return AyahRepeatRange(
      surahNumber: surahNumber ?? this.surahNumber,
      startAyah: startAyah ?? this.startAyah,
      endAyah: endAyah ?? this.endAyah,
      repeatCount: repeatCount ?? this.repeatCount,
    );
  }

  @override
  List<Object> get props => [surahNumber, startAyah, endAyah, repeatCount];
}

/// Live playback progress snapshot for an active [AyahRepeatRange].
class AyahRepeatRangeProgress extends Equatable {
  final AyahRepeatRange range;

  /// 1-based index of the current cycle being played (`1..range.repeatCount`,
  /// or `1, 2, 3, ...` when [range.isInfinite] is true).
  final int currentCycle;

  const AyahRepeatRangeProgress({
    required this.range,
    required this.currentCycle,
  });

  bool get isInfinite => range.isInfinite;

  @override
  List<Object> get props => [range, currentCycle];
}
