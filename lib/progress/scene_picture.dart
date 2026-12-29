import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import '../theme/motion.dart';

/// A picture that is dim and grey, and takes on its colours from the left, as
/// far as [lit].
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

  /// Grey, at a bit more than half the light.
  static const _unlit = ColorFilter.matrix([
    ...[0.13, 0.42, 0.05, 0, 6],
    ...[0.13, 0.42, 0.05, 0, 7],
    ...[0.13, 0.42, 0.05, 0, 10],
    ...[0, 0, 0, 1, 0],
  ]);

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

  static const _edge = 0.08;

  @override
  Widget build(BuildContext context) {
    // The shade reaches a little further than the picture. Otherwise the
    // picture shows as a line where its edge falls between two pixels.
    final whole = Padding(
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
          if (lit < 1) ColorFiltered(colorFilter: _unlit, child: whole),
          if (lit >= 1)
            whole
          else if (lit > 0)
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: lit),
              duration: Motion.of(context, const Duration(milliseconds: 700)),
              curve: Motion.curve,
              builder: (context, lit, child) => ShaderMask(
                blendMode: BlendMode.dstIn,
                shaderCallback: (bounds) => LinearGradient(
                  stops: [(lit - _edge).clamp(0, 1), (lit + _edge).clamp(0, 1)],
                  colors: const [Color(0xFFFFFFFF), Color(0x00FFFFFF)],
                ).createShader(bounds),
                child: child,
              ),
              child: whole,
            ),
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: _shade(colorsOf(context).background),
            ),
          ),
        ],
      ),
    );
  }
}
