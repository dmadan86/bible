import 'package:material_ui/material_ui.dart';

import 'app_colors.dart';
import 'app_type.dart';

ThemeData buildAppTheme(AppColors colors) {
  return ThemeData(
    brightness: colors.brightness,
    fontFamily: AppType.sansFamily,
    scaffoldBackgroundColor: colors.background,
    colorScheme:
        (colors.isDay ? const ColorScheme.light() : const ColorScheme.dark())
            .copyWith(
              primary: colors.accent,
              onPrimary: colors.onAccent,
              secondary: colors.accent,
              onSecondary: colors.onAccent,
              surface: colors.background,
              onSurface: colors.text,
              onSurfaceVariant: colors.textMuted,
              surfaceContainerHighest: colors.surface,
              outlineVariant: colors.hairline,
            ),
    extensions: [colors],
  );
}
