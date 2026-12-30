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
    Section.poetry => CoverColors(colors.cloth, colors.onCloth),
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

  /// Lettering on a photo, and what is behind the photo until it is there.
  static const onPhoto = CoverColors(Color(0xFF101114), Color(0xFFECEAE4));

  /// Darkens a photo where the lettering is.
  static const photoShade = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    stops: [0, 0.16, 0.4, 0.52, 0.76, 1],
    colors: [
      Color(0xA3000000),
      Color(0x96000000),
      Color(0x4D000000),
      Color(0x59000000),
      Color(0xA6000000),
      Color(0xCC000000),
    ],
  );

  /// The same for a cover with nothing at its top.
  static const photoShadeBelow = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    stops: [0.3, 0.52, 0.76, 1],
    colors: [
      Color(0x00000000),
      Color(0x59000000),
      Color(0xA6000000),
      Color(0xCC000000),
    ],
  );

  final Color background;
  final Color foreground;
}
