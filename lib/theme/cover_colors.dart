import 'package:flutter/painting.dart';

import '../bible/book.dart';
import 'app_colors.dart';

/// Cloth and lettering of a cover, by kind of book.
class CoverColors {
  const CoverColors(this.background, this.foreground);

  factory CoverColors.of(
    Section section,
    AppColors colors,
  ) => switch (section) {
    Section.poetry => CoverColors(colors.accent, colors.onAccent),
    Section.gospel => const CoverColors(Color(0xFF8E2B2B), Color(0xFFFBEDE2)),
    Section.prophet => const CoverColors(Color(0xFF1F5E5A), Color(0xFFE6F3EF)),
    Section.letter => const CoverColors(Color(0xFF2F3E8C), Color(0xFFE8ECFB)),
    // Not in the design. Approved separately.
    Section.law => const CoverColors(Color(0xFFDDD0B8), Color(0xFF2A2114)),
    Section.history => const CoverColors(Color(0xFF6B7440), Color(0xFFFFFFFF)),
    Section.acts => const CoverColors(Color(0xFFE8835A), Color(0xFF2B0E03)),
    Section.revelation => const CoverColors(
      Color(0xFF4A2160),
      Color(0xFFF3E6FA),
    ),
  };

  final Color background;
  final Color foreground;
}
