import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import '../theme/motion.dart';

/// A page that fades in once the page before it has faded out. The two never
/// show through each other, as the pages have no background of their own.
class FadePage extends CustomTransitionPage<void> {
  FadePage({required super.child, required super.key})
    : super(
        transitionDuration: Motion.page,
        reverseTransitionDuration: Motion.page,
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          if (MediaQuery.disableAnimationsOf(context)) return child;
          return FadeTransition(
            opacity: animation.drive(_arriving),
            child: FadeTransition(
              opacity: secondaryAnimation.drive(_leaving),
              child: child,
            ),
          );
        },
      );

  static final _arriving = CurveTween(
    curve: const Interval(0.35, 1, curve: Motion.curve),
  );
  static final _leaving = Tween<double>(
    begin: 1,
    end: 0,
  ).chain(CurveTween(curve: const Interval(0, 0.35)));
}
