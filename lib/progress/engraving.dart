import 'package:material_ui/material_ui.dart';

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

  static const unlit = Color(0xFF7A808B);

  /// Darkens the picture where the title is, and joins it to its neighbours.
  static const shade = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    stops: [0, 0.16, 0.36, 0.62, 1],
    colors: [
      Color(0xFF000000),
      Color(0x00000000),
      Color(0x00000000),
      Color(0xB8000000),
      Color(0xFF000000),
    ],
  );

  static const _edge = 0.08;

  Widget _picture(Color color) => Image.asset(
    'assets/engravings/$name.jpg',
    fit: BoxFit.cover,
    color: color,
    colorBlendMode: BlendMode.modulate,
    excludeFromSemantics: true,
  );

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: Stack(
      fit: StackFit.expand,
      children: [
        if (lit < 1) _picture(unlit),
        if (lit >= 1)
          _picture(color)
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
            child: _picture(color),
          ),
        const DecoratedBox(decoration: BoxDecoration(gradient: shade)),
      ],
    ),
  );
}
