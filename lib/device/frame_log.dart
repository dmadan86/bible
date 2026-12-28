import 'dart:developer';
import 'dart:ui' show FramePhase, FrameTiming;

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';

/// Diagnostic builds only: writes slow frames, and what the app did shortly
/// before them, to the device log. It holds no text and no places.
abstract final class FrameLog {
  static final _work = <(int, String)>[];
  static var _frames = 0;

  static void start() {
    SchedulerBinding.instance.addTimingsCallback(_onTimings);
    debugPrint('FRAMELOG started');
  }

  /// Runs [work] and remembers how long it took.
  static T time<T>(String name, T Function() work) {
    final begin = Timeline.now;
    try {
      return work();
    } finally {
      final took = Timeline.now - begin;
      if (took > 500) _work.add((begin, '$name=${_ms(took)}'));
      if (_work.length > 60) _work.removeAt(0);
    }
  }

  static String _ms(int micros) => (micros / 1000).toStringAsFixed(1);

  static void _onTimings(List<FrameTiming> timings) {
    for (final t in timings) {
      _frames++;
      final build = t.buildDuration.inMicroseconds;
      final raster = t.rasterDuration.inMicroseconds;
      final wait = t.vsyncOverhead.inMicroseconds;
      final total = t.totalSpan.inMicroseconds;
      if (build > 8000 || raster > 8000 || wait > 8000 || total > 24000) {
        final from = t.timestampInMicroseconds(FramePhase.vsyncStart) - 34000;
        final to = t.timestampInMicroseconds(FramePhase.rasterFinish);
        final near = [
          for (final (at, what) in _work)
            if (at >= from && at <= to) what,
        ];
        debugPrint(
          'FRAMELOG #${t.frameNumber} build=${_ms(build)} '
          'raster=${_ms(raster)} wait=${_ms(wait)} total=${_ms(total)} $near',
        );
      }
      if (_frames % 300 == 0) debugPrint('FRAMELOG frames=$_frames');
    }
  }
}
