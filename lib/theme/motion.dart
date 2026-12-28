import 'package:flutter/widgets.dart';

/// How things move. Everything is quick, and starts fast and ends softly.
abstract final class Motion {
  static const quick = Duration(milliseconds: 180);
  static const page = Duration(milliseconds: 240);
  static const Curve curve = Curves.easeOutCubic;

  /// [duration], or nothing for people who asked their device for less motion.
  static Duration of(BuildContext context, Duration duration) =>
      MediaQuery.disableAnimationsOf(context) ? Duration.zero : duration;
}

/// Lets its child appear softly, once, when it is first built.
class FadeIn extends StatelessWidget {
  const FadeIn({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: 1),
    duration: Motion.of(context, Motion.page),
    curve: Motion.curve,
    builder: (context, opacity, child) =>
        Opacity(opacity: opacity, alwaysIncludeSemantics: true, child: child),
    child: child,
  );
}
