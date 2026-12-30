import 'dart:math';

import 'package:bible_app/theme/accent_theme.dart';
import 'package:bible_app/theme/app_colors.dart';
import 'package:bible_app/theme/app_type.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

double contrast(Color a, Color b) {
  final (x, y) = (a.computeLuminance(), b.computeLuminance());
  return (max(x, y) + 0.05) / (min(x, y) + 0.05);
}

void main() {
  for (final (name, c) in [
    for (final theme in AccentTheme.values) ...[
      ('${theme.name} night', theme.night),
      ('${theme.name} day', theme.day),
    ],
  ]) {
    test('$name: text colours reach 4.5:1 where they are used', () {
      final pairs = {
        'text on background': (c.text, c.background),
        'text on surface': (c.text, c.surface),
        'text on accent tint': (c.text, c.accentTint),
        'dim text on background': (c.textDim, c.background),
        'dim text on side pane': (c.textDim, c.surface2),
        'muted text on background': (c.textMuted, c.background),
        'muted text on side pane': (c.textMuted, c.surface2),
        'accent on background': (c.accent, c.background),
        'accent on accent tint': (c.accent, c.accentTint),
        'on-accent on accent': (c.onAccent, c.accent),
        'lettering on cloth': (c.onCloth, c.cloth),
        if (c.glow case final glow?) ...{
          'text on glow': (c.text, glow),
          'muted text on glow': (c.textMuted, glow),
        },
      };
      pairs.forEach((name, pair) {
        expect(
          contrast(pair.$1, pair.$2),
          greaterThanOrEqualTo(4.5),
          reason: name,
        );
      });
    });
  }

  test('themes blend from one end to the other', () {
    final start = AppColors.amber.lerp(AppColors.green, 0);
    final end = AppColors.amber.lerp(AppColors.green, 1);
    expect(start.accent, AppColors.amber.accent);
    expect(end.accent, AppColors.green.accent);
    expect(end.background, AppColors.green.background);
  });

  test('Literata optical size follows font size within the font range', () {
    double opticalSize(double size) =>
        AppType.serif(size: size).fontVariations!.single.value;
    expect(opticalSize(26), 26);
    expect(opticalSize(96), 72);
  });
}
