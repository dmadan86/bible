import 'package:flutter/widgets.dart';

import '../theme/motion.dart';

/// The bars around the text. They slide away under the finger while reading on
/// and come back as soon as the reader scrolls the other way.
class Bars {
  Bars({required TickerProvider vsync})
    : _shown = AnimationController(vsync: vsync, value: 1);

  /// How far the text moves while the bars go from shown to hidden.
  static const _travel = 96.0;

  final AnimationController _shown;

  /// 1 while the bars are there, 0 once they are gone.
  Animation<double> get shown => _shown;

  /// Moves along with text that was scrolled by [delta].
  void follow(double delta) {
    _shown.value = (_shown.value - delta / _travel).clamp(0, 1);
  }

  /// Finishes the way to the nearest end, once the text has come to rest.
  void settle() {
    if (_shown.value == 0 || _shown.value == 1) return;
    _shown.animateTo(
      _shown.value.roundToDouble(),
      duration: Motion.quick,
      curve: Motion.curve,
    );
  }

  void show() {
    if (_shown.value == 1) return;
    _shown.animateTo(1, duration: Motion.quick, curve: Motion.curve);
  }

  void dispose() => _shown.dispose();
}

class BarsScope extends InheritedWidget {
  const BarsScope({
    required this.bars,
    required this.canHide,
    required this.systemInset,
    required super.child,
    super.key,
  });

  final Bars bars;

  /// False where there is room for the bars, and for people who asked for less
  /// motion or have the screen read to them.
  final bool canHide;

  /// Height of the system's own buttons, which never leave. The shell passes it
  /// on, as a `Scaffold` tells its body that there are none.
  final double systemInset;

  /// What is covered at the bottom right now.
  double roomBelow(BuildContext context) {
    final whole = MediaQuery.paddingOf(context).bottom;
    return systemInset + (whole - systemInset) * bars.shown.value;
  }

  static BarsScope of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<BarsScope>()!;

  @override
  bool updateShouldNotify(BarsScope oldWidget) =>
      bars != oldWidget.bars ||
      canHide != oldWidget.canHide ||
      systemInset != oldWidget.systemInset;
}
