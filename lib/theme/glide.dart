import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

/// Scrolling that glides on without a pause when the finger lifts.
class GlideScrollBehavior extends MaterialScrollBehavior {
  const GlideScrollBehavior();

  @override
  ScrollPhysics getScrollPhysics(BuildContext context) =>
      GlideScrollPhysics.on(context, parent: super.getScrollPhysics(context));
}

/// Flutter counts the time of a glide from the first frame after the finger
/// lifts, so the text stands still for that one frame. Here the glide is a
/// frame further on, and that first frame moves like the others.
class GlideScrollPhysics extends ScrollPhysics {
  const GlideScrollPhysics({required this.frame, super.parent});

  /// Made for the screen that shows [context].
  factory GlideScrollPhysics.on(BuildContext context, {ScrollPhysics? parent}) {
    final rate = View.of(context).display.refreshRate;
    return GlideScrollPhysics(
      frame: 1 / (rate > 0 ? rate : 60),
      parent: parent,
    );
  }

  /// Length of a frame in seconds.
  final double frame;

  @override
  GlideScrollPhysics applyTo(ScrollPhysics? ancestor) =>
      GlideScrollPhysics(frame: frame, parent: buildParent(ancestor));

  @override
  Simulation? createBallisticSimulation(
    ScrollMetrics position,
    double velocity,
  ) {
    final glide = super.createBallisticSimulation(position, velocity);
    if (glide == null) return null;
    // New rows restart a glide in the middle of a frame. Its time then already
    // counts from that frame.
    return switch (SchedulerBinding.instance.schedulerPhase) {
      SchedulerPhase.idle ||
      SchedulerPhase.postFrameCallbacks => _Ahead(glide, frame),
      _ => glide,
    };
  }
}

class _Ahead extends Simulation {
  _Ahead(this._glide, this._by) : super(tolerance: _glide.tolerance);

  final Simulation _glide;
  final double _by;

  @override
  double x(double time) => _glide.x(time + _by);

  @override
  double dx(double time) => _glide.dx(time + _by);

  @override
  bool isDone(double time) => _glide.isDone(time + _by);
}
