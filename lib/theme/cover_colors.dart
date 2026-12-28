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
    // The design has no colours for these yet; see docs/BUILD_BRIEF.md.
    Section.law ||
    Section.history ||
    Section.acts ||
    Section.revelation => CoverColors(colors.surface, colors.text),
  };

  final Color background;
  final Color foreground;
}
