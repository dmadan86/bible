import 'dart:math' as math;
import 'dart:typed_data';

/// Takes away the silence that a voice leaves around what it says, which can
/// be more than a second. A short pause stays at the end.
Float32List withoutSilence(Float32List samples, int rate) {
  const quiet = 0.01;
  bool isHeard(double sample) => sample.abs() > quiet;
  final first = samples.indexWhere(isHeard);
  if (first < 0) return samples;
  final last = samples.lastIndexWhere(isHeard);
  return Float32List.sublistView(
    samples,
    math.max(0, first - rate ~/ 20),
    math.min(samples.length, last + rate ~/ 4),
  );
}
