import 'dart:async';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

import '../theme/app_type.dart';
import 'app_info.dart';

/// The first moments of the app: the light of the icon opens into a dawn, the
/// name comes up, and the app appears from behind it.
///
/// The app gets ready behind it from the first frame, so nothing waits for this.
/// A tap ends it early. It stays away from screen readers, and from readers who
/// asked their device for less motion.
class Opening extends StatefulWidget {
  const Opening({required this.child, super.key});

  static const length = Duration(milliseconds: 2600);

  /// The icon stands still while the app does its first and hardest work.
  /// Moving at the same time would make the start longer.
  static const stillness = Duration(milliseconds: 250);

  final Widget child;

  @override
  State<Opening> createState() => _OpeningState();
}

class _OpeningState extends State<Opening> with SingleTickerProviderStateMixin {
  late final AnimationController _time =
      AnimationController(vsync: this, duration: Opening.length)
        ..addStatusListener((status) {
          if (status.isCompleted) setState(() => _over = true);
        })
        ..addListener(() {
          if (!_painted && _time.value > OpeningPicture.leaving - 0.08) {
            setState(() => _painted = true);
          }
        });
  Timer? _still;
  bool _over = false;

  /// The app is painted only shortly before it is seen.
  bool _painted = false;
  bool _asked = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_asked) return;
    _asked = true;
    final device = MediaQuery.maybeOf(context);
    if (device != null &&
        (device.disableAnimations || device.accessibleNavigation)) {
      _over = true;
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _still = Timer(Opening.stillness, _time.forward);
    });
  }

  @override
  void dispose() {
    _still?.cancel();
    _time.dispose();
    super.dispose();
  }

  void _skip() {
    _still?.cancel();
    if (_time.value < OpeningPicture.leaving) {
      _time.forward(from: OpeningPicture.leaving);
    }
  }

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.ltr,
    child: Stack(
      fit: StackFit.expand,
      children: [
        // Everything but painting goes on in here.
        Offstage(offstage: !_over && !_painted, child: widget.child),
        if (!_over)
          ExcludeSemantics(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _skip,
              child: OpeningPicture(_time),
            ),
          ),
      ],
    ),
  );
}

/// What is seen at each moment of [time], which goes from 0 to 1.
class OpeningPicture extends StatelessWidget {
  const OpeningPicture(this.time, {super.key});

  /// From here on the app shows through.
  static const leaving = 0.82;

  final Animation<double> time;

  Animation<double> _part(
    double from,
    double to, [
    Curve curve = Curves.ease,
  ]) => CurvedAnimation(
    parent: time,
    curve: Interval(from, to, curve: curve),
  );

  @override
  Widget build(BuildContext context) {
    final name = _part(0.18, 0.5, Curves.easeOutCubic);
    return FadeTransition(
      opacity: ReverseAnimation(_part(leaving, 1)),
      child: RepaintBoundary(
        child: CustomPaint(
          painter: _Dawn(time),
          child: Align(
            alignment: const Alignment(0, 0.06),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 32),
              child: FadeTransition(
                opacity: name,
                child: SlideTransition(
                  position: Tween(
                    begin: const Offset(0, 0.25),
                    end: Offset.zero,
                  ).animate(name),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      spacing: 14,
                      children: [
                        Text(
                          appName,
                          style: AppType.serif(
                            size: 44,
                            weight: FontWeight.w300,
                            color: const Color(0xFFF7E3BC),
                          ),
                        ),
                        FadeTransition(
                          opacity: _part(0.36, 0.62),
                          child: Text(
                            'Read, listen and remember.',
                            style: AppType.sans(
                              size: 14,
                              letterSpacing: 0.2,
                              color: const Color(0xFFB9B2A4),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Lights that drift over each other at the top. They are plain gradients, as
/// blurring a whole screen on every frame is too much for older phones.
class _Dawn extends CustomPainter {
  _Dawn(this.time) : super(repaint: time);

  final Animation<double> time;

  static const _night = Color(0xFF000000);

  /// The shape of the icon, in its square of 1024.
  static final _wave = Path()
    ..moveTo(186, 508)
    ..cubicTo(300, 462, 430, 470, 512, 556)
    ..cubicTo(594, 470, 724, 462, 838, 508);
  static const _waves = [
    (0.0, Color(0xFFF2B544)),
    (98.0, Color(0xFFC48F32)),
    (196.0, Color(0xFF8A6422)),
  ];

  /// Falls off like a soft bell, in steps small enough that no ring is seen.
  static final _fall = [
    for (var i = 0; i <= 16; i++) pow(cos(pi / 2 * i / 16), 2.6).toDouble(),
  ];
  static final _stops = [for (var i = 0; i <= 16; i++) i / 16];

  void _light(Canvas canvas, Offset at, double radius, Color color) {
    canvas.drawCircle(
      at,
      radius,
      Paint()
        // Other ways to mix light make a graphics chip copy the picture first.
        ..blendMode = BlendMode.plus
        ..shader = ui.Gradient.radial(at, radius, [
          for (final part in _fall) color.withValues(alpha: color.a * part),
        ], _stops),
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = _night);
    final t = time.value;
    final open = Curves.easeInOutCubic.transform((t / 0.52).clamp(0, 1));
    final turn = t * 2.4;
    final wide = min(size.width, size.height * 0.75);
    final middle = size.width / 2;
    final mark = min(192.0, size.shortestSide * 0.6);
    // Where the light of the icon is on the start screen.
    final sun = Offset(middle, size.height / 2 + (322 - 512) / 1024 * mark);

    // From the light of the icon to a place at the top, slowly circling.
    Offset drift(double x, double y, double phase) => Offset.lerp(
      sun,
      Offset(
        middle + wide * (x + 0.14 * sin(turn + phase)),
        size.height * (y + 0.045 * cos(turn * 1.2 + phase)),
      ),
      open,
    )!;

    void glow(Offset at, double radius, Color color) => _light(
      canvas,
      at,
      wide * radius * (0.12 + 0.88 * open),
      color.withValues(alpha: open),
    );
    if (open > 0) {
      glow(drift(-0.42, 0.06, 0), 0.95, const Color(0xFF1D3C8F));
      glow(drift(0.40, 0.04, 2.1), 0.85, const Color(0xFF80322A));
      glow(drift(0.10, 0.12, 4.0), 0.72, const Color(0xFF965A14));
      glow(drift(0.16, 0.22, 5.2), 0.36, const Color(0xFF8F7C58));
    }

    // The icon stands still at first, as the start screen of the system left it.
    final left = 1 - Curves.easeOut.transform((t / 0.24).clamp(0, 1));
    if (left == 0) return;
    canvas
      ..save()
      ..translate(middle - mark / 2, size.height / 2 - mark / 2)
      ..scale(mark / 1024);
    for (final (down, color) in _waves) {
      canvas.drawPath(
        _wave.shift(Offset(0, down)),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 46
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..color = color.withValues(alpha: left),
      );
    }
    canvas
      ..drawCircle(
        const Offset(512, 322),
        92,
        Paint()..color = const Color(0xFFFFE2A6).withValues(alpha: left),
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_Dawn old) => old.time != time;
}
