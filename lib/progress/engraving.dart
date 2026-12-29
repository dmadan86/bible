import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import '../theme/motion.dart';

/// A grey picture that takes on [color] from the left, as far as [lit].
class Engraving extends StatelessWidget {
  const Engraving(
    this.name, {
    required this.color,
    required this.lit,
    super.key,
  });

  /// Name of a picture in `assets/engravings`.
  final String name;
  final Color color;

  /// From 0 to 1.
  final double lit;

  static const _unlit = Color(0xFF7A808B);
  static const _unlitDay = Color(0xFFA59B88);

  /// By day the lines are ink on paper, and lighter than they were printed.
  static const _lighter = 1.45;

  static ColorFilter _filter(Color color, AppColors colors) {
    if (!colors.isDay) return ColorFilter.mode(color, BlendMode.modulate);
    final paper = colors.background;
    List<double> row(double ink, double paper) => [
      (paper - ink) * _lighter,
      0,
      0,
      0,
      ink * 255,
    ];
    return ColorFilter.matrix([
      ...row(color.r, paper.r),
      ...row(color.g, paper.g),
      ...row(color.b, paper.b),
      ...[0, 0, 0, 1, 0],
    ]);
  }

  /// Hides the picture where the title is, and joins it to its neighbours.
  static LinearGradient _shade(Color background) => LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    stops: const [0, 0.16, 0.36, 0.62, 1],
    colors: [
      background,
      background.withValues(alpha: 0),
      background.withValues(alpha: 0),
      background.withValues(alpha: 0.72),
      background,
    ],
  );

  static const _edge = 0.08;

  Widget _picture(Color color, AppColors colors) => ColorFiltered(
    colorFilter: _filter(color, colors),
    child: Image.asset(
      'assets/engravings/$name.jpg',
      fit: BoxFit.cover,
      excludeFromSemantics: true,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final unlit = _picture(colors.isDay ? _unlitDay : _unlit, colors);
    final whole = _picture(colors.ink(color), colors);
    return RepaintBoundary(
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (lit < 1) unlit,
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
            decoration: BoxDecoration(gradient: _shade(colors.background)),
          ),
        ],
      ),
    );
  }
}
