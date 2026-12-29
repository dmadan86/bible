import 'package:flutter/painting.dart';

import '../bible/book.dart';

/// The bright colour of each kind of book where progress is shown. Covers have
/// colours of their own.
Color sectionColor(Section section) => switch (section) {
  Section.law => const Color(0xFFFF8A5B),
  Section.history => const Color(0xFFFFD05A),
  Section.poetry => const Color(0xFFB18CFF),
  Section.prophet => const Color(0xFF4DB8FF),
  Section.gospel => const Color(0xFFFF6B93),
  Section.acts => const Color(0xFF5EE0A0),
  Section.letter => const Color(0xFF3FD8D4),
  Section.revelation => const Color(0xFFF08CFF),
};

/// [sectionColor], light enough for text on a surface tinted with it.
Color sectionTextColor(Section section) =>
    Color.lerp(sectionColor(section), const Color(0xFFFFFFFF), 0.3)!;
