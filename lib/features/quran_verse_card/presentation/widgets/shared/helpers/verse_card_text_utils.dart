import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:material_ui/material_ui.dart';

import '../models/verse_card_theme.dart';

/// Pure text and style helper methods for the Verse Card Generator.
class VerseCardTextUtils {
  const VerseCardTextUtils._();

  static final RegExp _quranicStopMarksRegex = RegExp(r'[\u06D6-\u06ED]');
  static final RegExp _multiWhitespaceRegex = RegExp(r'\s+');

  /// Converts standard digits to Arabic-Indic numeral glyphs.
  static String toArabicDigits(int number) {
    const englishDigits = ['0', '1', '2', '3', '4', '5', '6', '7', '8', '9'];
    const arabicDigits = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];
    String str = number.toString();
    for (int i = 0; i < englishDigits.length; i++) {
      str = str.replaceAll(englishDigits[i], arabicDigits[i]);
    }
    return str;
  }

  /// Cleans raw text for sharing by removing non-essential diacritics and multiple spaces.
  static String cleanTextForSharing(String text) {
    return text
        .replaceAll('ٱ', 'ا')
        .replaceAll(_quranicStopMarksRegex, '')
        .replaceAll(_multiWhitespaceRegex, ' ')
        .trim();
  }

  /// Groups consecutive word glyphs by their Mushaf page number so verses
  /// spanning a page boundary render each word with its exact `QCF_Pxxx` font.
  static List<TextSpan> buildQcfSpans({
    required Iterable<({String glyph, int page})> entries,
  }) {
    final spans = <TextSpan>[];
    int? currentPage;
    final buffer = StringBuffer();

    void flush() {
      if (currentPage == null || buffer.isEmpty) return;
      if (spans.isNotEmpty) {
        spans.add(const TextSpan(text: ' '));
      }
      final pageStr = currentPage.toString().padLeft(3, '0');
      spans.add(
        TextSpan(
          text: buffer.toString(),
          style: TextStyle(fontFamily: 'QCF_P$pageStr'),
        ),
      );
      buffer.clear();
    }

    for (final entry in entries) {
      if (entry.glyph.isEmpty) continue;
      final page = entry.page > 0 ? entry.page : 1;
      if (currentPage != null && currentPage != page) {
        flush();
      }
      if (buffer.isNotEmpty) buffer.write(' ');
      buffer.write(entry.glyph);
      currentPage = page;
    }
    flush();
    return spans;
  }

  static TextStyle getDynamicVerseTextStyle({
    required bool hasQcfFont,
    required String verseText,
    required VerseCardTheme theme,
  }) {
    final int length = verseText.length;
    double fontSize;
    double lineHeight;

    if (length <= 100) {
      fontSize = hasQcfFont ? 34.sp : 30.sp;
      lineHeight = 1.90;
    } else if (length <= 180) {
      fontSize = hasQcfFont ? 29.sp : 26.sp;
      lineHeight = 1.85;
    } else if (length <= 300) {
      fontSize = hasQcfFont ? 25.sp : 22.sp;
      lineHeight = 1.80;
    } else if (length <= 480) {
      fontSize = hasQcfFont ? 21.sp : 19.sp;
      lineHeight = 1.75;
    } else if (length <= 750) {
      fontSize = hasQcfFont ? 17.sp : 15.sp;
      lineHeight = 1.70;
    } else if (length <= 1050) {
      fontSize = hasQcfFont ? 15.sp : 13.5.sp;
      lineHeight = 1.65;
    } else {
      fontSize = hasQcfFont ? 13.5.sp : 12.sp;
      lineHeight = 1.60;
    }

    return TextStyle(
      fontFamily: 'Amiri',
      fontSize: fontSize,
      height: lineHeight,
      fontWeight: hasQcfFont ? FontWeight.normal : FontWeight.w600,
      color: theme.primaryTextColor,
    );
  }
}
