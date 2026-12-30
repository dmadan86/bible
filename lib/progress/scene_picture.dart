import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import '../theme/motion.dart';

/// A picture that is a little dark, and gets brighter with [lit].
class ScenePicture extends StatelessWidget {
  const ScenePicture(this.name, {required this.lit, super.key});

  /// Name of a picture in `assets/scenes`.
  final String name;

  /// From 0 to 1.
  final double lit;

  /// The colours of what is on a picture. Pictures are dark by day too.
  static AppColors colorsOf(BuildContext context) {
    final colors = AppColors.of(context);
    return colors.isDay ? AppColors.amber : colors;
  }

  /// How dark a picture is before it is lit.
  static const _dark = 0.22;

  /// Hides the picture where the title is, and joins it to its neighbours.
  static LinearGradient _shade(Color background) => LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    stops: const [0, 0.14, 0.45, 0.68, 1],
    colors: [
      background,
      background.withValues(alpha: 0),
      background.withValues(alpha: 0),
      background.withValues(alpha: 0.6),
      background,
    ],
  );

  @override
  Widget build(BuildContext context) {
    final background = colorsOf(context).background;
    // The shade reaches a little further than the picture. Otherwise the
    // picture shows as a line where its edge falls between two pixels.
    final picture = Padding(
      padding: const EdgeInsets.symmetric(vertical: 1),
      child: Image.asset(
        'assets/scenes/$name.jpg',
        fit: BoxFit.cover,
        excludeFromSemantics: true,
      ),
    );
    return RepaintBoundary(
      child: Stack(
        fit: StackFit.expand,
        children: [
          picture,
          AnimatedContainer(
            duration: Motion.of(context, const Duration(milliseconds: 700)),
            curve: Motion.curve,
            color: background.withValues(alpha: _dark * (1 - lit)),
          ),
          DecoratedBox(decoration: BoxDecoration(gradient: _shade(background))),
        ],
      ),
    );
  }
}
