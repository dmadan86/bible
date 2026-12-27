import 'package:flutter/painting.dart';

abstract final class AppType {
  static const serifFamily = 'Literata';
  static const sansFamily = 'IBM Plex Sans';

  /// Literata, for scripture, titles and cover lettering.
  ///
  /// Browsers pick the optical size from the font size; Flutter does not, so
  /// it is set here to keep the letterforms the same as in the designs.
  static TextStyle serif({
    required double size,
    FontWeight weight = FontWeight.w400,
    double? height,
    double? letterSpacing,
    Color? color,
  }) {
    return TextStyle(
      fontFamily: serifFamily,
      fontSize: size,
      fontWeight: weight,
      fontVariations: [FontVariation.opticalSize(size.clamp(7, 72))],
      height: height,
      letterSpacing: letterSpacing,
      color: color,
    );
  }

  /// IBM Plex Sans, for the interface.
  static TextStyle sans({
    required double size,
    FontWeight weight = FontWeight.w400,
    double? height,
    double? letterSpacing,
    Color? color,
  }) {
    return TextStyle(
      fontFamily: sansFamily,
      fontSize: size,
      fontWeight: weight,
      height: height,
      letterSpacing: letterSpacing,
      color: color,
    );
  }
}
