import 'package:material_ui/material_ui.dart';

/// Colour tokens from docs/design. Read them with `AppColors.of(context)`.
@immutable
class AppColors extends ThemeExtension<AppColors> {
  const AppColors({
    required this.background,
    required this.accent,
    required this.onAccent,
    required this.accentTint,
    required this.threadLine,
    this.brightness = Brightness.dark,
    this.glow,
    Color? cloth,
    Color? onCloth,
    this.surface = const Color(0xFF1C1D20),
    this.surface2 = const Color(0xFF0E0F11),
    this.hairline = const Color(0xFF26272B),
    this.track = const Color(0xFF35363B),
    this.text = const Color(0xFFECEAE4),
    this.textDim = const Color(0xFFC4C1B8),
    this.textMuted = const Color(0xFFA3A199),
  }) : cloth = cloth ?? accent,
       onCloth = onCloth ?? onAccent;

  static const amber = AppColors(
    background: Color(0xFF000000),
    accent: Color(0xFFF2B544),
    onAccent: Color(0xFF1A1300),
    accentTint: Color(0xFF2A2110),
    threadLine: Color(0xFF5A4A22),
  );

  static const green = AppColors(
    background: Color(0xFF0E0E0E),
    accent: Color(0xFF7CCB5B),
    onAccent: Color(0xFF0B1A06),
    accentTint: Color(0xFF18250F),
    threadLine: Color(0xFF35523A),
    glow: Color(0xFF1C3511),
  );

  /// Ink on warm paper. Not in the designs.
  static const amberDay = AppColors(
    brightness: Brightness.light,
    background: Color(0xFFFBF5E8),
    accent: Color(0xFF875400),
    onAccent: Color(0xFFFFFFFF),
    accentTint: Color(0xFFF6E7C6),
    threadLine: Color(0xFFC9A766),
    glow: Color(0xFFFFE9BC),
    cloth: Color(0xFFF2B544),
    onCloth: Color(0xFF1A1300),
    surface: Color(0xFFF0E7D3),
    surface2: Color(0xFFF7EFDE),
    hairline: Color(0xFFE2D7BF),
    track: Color(0xFFDDD1B8),
    text: Color(0xFF241D10),
    textDim: Color(0xFF41382A),
    textMuted: Color(0xFF5E5442),
  );

  static const greenDay = AppColors(
    brightness: Brightness.light,
    background: Color(0xFFF6F8F1),
    accent: Color(0xFF2F661D),
    onAccent: Color(0xFFFFFFFF),
    accentTint: Color(0xFFE0EED7),
    threadLine: Color(0xFFA5C497),
    glow: Color(0xFFDDEECF),
    cloth: Color(0xFF7CCB5B),
    onCloth: Color(0xFF0B1A06),
    surface: Color(0xFFE8ECE0),
    surface2: Color(0xFFF0F3E9),
    hairline: Color(0xFFD8DECE),
    track: Color(0xFFD0D8C6),
    text: Color(0xFF192014),
    textDim: Color(0xFF343D2D),
    textMuted: Color(0xFF505A48),
  );

  /// Light is the day look, dark the night look.
  final Brightness brightness;

  final Color background;
  final Color accent;
  final Color onAccent;
  final Color accentTint;

  /// The accent on covers and banners, which is as bright by day as by night.
  final Color cloth;
  final Color onCloth;

  /// Line that joins the places of a thread.
  final Color threadLine;

  /// Centre colour of the soft light at the top of the screen, if any.
  final Color? glow;

  final Color surface;
  final Color surface2;
  final Color hairline;

  /// Unfilled part of the chapter scrubber and progress bars.
  final Color track;

  final Color text;
  final Color textDim;
  final Color textMuted;

  bool get isDay => brightness == Brightness.light;

  /// A bright [color] of the night look, dark enough by day for signs and
  /// large letters on the background.
  Color ink(Color color) {
    if (!isDay) return color;
    var darker = HSLColor.fromColor(color);
    while (darker.toColor().computeLuminance() > 0.14) {
      darker = darker.withLightness(darker.lightness - 0.02);
    }
    return darker.toColor();
  }

  static AppColors of(BuildContext context) =>
      Theme.of(context).extension<AppColors>()!;

  @override
  AppColors copyWith({
    Brightness? brightness,
    Color? cloth,
    Color? onCloth,
    Color? background,
    Color? accent,
    Color? onAccent,
    Color? accentTint,
    Color? threadLine,
    Color? glow,
    Color? surface,
    Color? surface2,
    Color? hairline,
    Color? track,
    Color? text,
    Color? textDim,
    Color? textMuted,
  }) {
    return AppColors(
      brightness: brightness ?? this.brightness,
      cloth: cloth ?? this.cloth,
      onCloth: onCloth ?? this.onCloth,
      background: background ?? this.background,
      accent: accent ?? this.accent,
      onAccent: onAccent ?? this.onAccent,
      accentTint: accentTint ?? this.accentTint,
      threadLine: threadLine ?? this.threadLine,
      glow: glow ?? this.glow,
      surface: surface ?? this.surface,
      surface2: surface2 ?? this.surface2,
      hairline: hairline ?? this.hairline,
      track: track ?? this.track,
      text: text ?? this.text,
      textDim: textDim ?? this.textDim,
      textMuted: textMuted ?? this.textMuted,
    );
  }

  @override
  AppColors lerp(AppColors? other, double t) {
    if (other == null) return this;
    Color mix(Color a, Color b) => Color.lerp(a, b, t)!;
    return AppColors(
      brightness: t < 0.5 ? brightness : other.brightness,
      cloth: mix(cloth, other.cloth),
      onCloth: mix(onCloth, other.onCloth),
      background: mix(background, other.background),
      accent: mix(accent, other.accent),
      onAccent: mix(onAccent, other.onAccent),
      accentTint: mix(accentTint, other.accentTint),
      threadLine: mix(threadLine, other.threadLine),
      glow: Color.lerp(glow, other.glow, t),
      surface: mix(surface, other.surface),
      surface2: mix(surface2, other.surface2),
      hairline: mix(hairline, other.hairline),
      track: mix(track, other.track),
      text: mix(text, other.text),
      textDim: mix(textDim, other.textDim),
      textMuted: mix(textMuted, other.textMuted),
    );
  }
}
