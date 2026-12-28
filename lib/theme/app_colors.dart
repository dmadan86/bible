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
    this.glow,
    this.surface = const Color(0xFF1C1D20),
    this.surface2 = const Color(0xFF0E0F11),
    this.hairline = const Color(0xFF26272B),
    this.track = const Color(0xFF35363B),
    this.text = const Color(0xFFECEAE4),
    this.textDim = const Color(0xFFC4C1B8),
    this.textMuted = const Color(0xFFA3A199),
  });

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

  final Color background;
  final Color accent;
  final Color onAccent;
  final Color accentTint;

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

  static AppColors of(BuildContext context) =>
      Theme.of(context).extension<AppColors>()!;

  @override
  AppColors copyWith({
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
