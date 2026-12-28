import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme/accent_theme.dart';
import '../theme/app_colors.dart';
import '../theme/app_type.dart';
import 'cover_card.dart';
import 'home_content.dart';

/// Large invitation at the top of Home, with the thread's line of places.
class HeroBanner extends StatelessWidget {
  const HeroBanner({
    required this.banner,
    required this.accent,
    required this.onTap,
    super.key,
  });

  final ThreadBanner banner;
  final AccentTheme accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final style = _BannerStyle.of(accent, colors);
    final scale = CoverCard.scaleOf(context);
    final width = math.min(330 * scale, MediaQuery.sizeOf(context).width - 40);
    return Semantics(
      button: true,
      label: '${banner.headline}. ${banner.body} ${banner.action}',
      excludeSemantics: true,
      onTap: onTap,
      child: Material(
        color: style.background,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: style.border == null
              ? BorderSide.none
              : BorderSide(color: style.border!),
        ),
        child: InkWell(
          onTap: onTap,
          child: CustomPaint(
            painter: _ThreadPainter(style),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minWidth: width,
                maxWidth: width,
                minHeight: 204,
              ),
              child: Padding(
                // The right side leaves room for the line of places.
                padding: const EdgeInsets.fromLTRB(22, 20, 70, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      banner.label,
                      style: AppType.sans(
                        size: 11.5,
                        weight: FontWeight.w600,
                        letterSpacing: 11.5 * 0.12,
                        color: style.label,
                      ),
                    ),
                    const SizedBox(height: 8),
                    ConstrainedBox(
                      constraints: BoxConstraints(maxWidth: 210 * scale),
                      child: style.headline(banner.headline),
                    ),
                    const SizedBox(height: 8),
                    ConstrainedBox(
                      constraints: BoxConstraints(maxWidth: 190 * scale),
                      child: Text(
                        banner.body,
                        style: AppType.sans(
                          size: 13.5,
                          height: 1.35,
                          color: style.body,
                        ),
                      ),
                    ),
                    Container(
                      constraints: const BoxConstraints(minHeight: 40),
                      padding: const EdgeInsets.symmetric(horizontal: 18),
                      decoration: BoxDecoration(
                        color: style.button,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Flexible(
                            child: Text(
                              banner.action,
                              style: AppType.sans(
                                size: 13.5,
                                weight: FontWeight.w600,
                                color: style.onButton,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The two designs differ in more than colour: B-Home and B-Home-Green.
class _BannerStyle {
  const _BannerStyle({
    required this.background,
    required this.label,
    required this.body,
    required this.button,
    required this.onButton,
    required this.line,
    required this.node,
    required this.headline,
    this.border,
    this.glow,
  });

  factory _BannerStyle.of(AccentTheme accent, AppColors colors) =>
      switch (accent) {
        AccentTheme.amber => _BannerStyle(
          background: colors.accent,
          label: colors.onAccent,
          body: colors.onAccent,
          button: colors.onAccent,
          onButton: colors.accent,
          line: colors.onAccent,
          node: colors.onAccent,
          headline: (text) => Text(
            text,
            style: AppType.serif(
              size: 30,
              weight: FontWeight.w600,
              height: 1.08,
              color: colors.onAccent,
            ),
          ),
        ),
        AccentTheme.green => _BannerStyle(
          background: const Color(0xFF111411),
          border: const Color(0xFF263322),
          glow: const Color(0xFF213F15),
          label: colors.accent,
          body: colors.textDim,
          button: colors.accent,
          onButton: colors.onAccent,
          line: const Color(0xFF35523A),
          node: colors.accent,
          headline: (text) {
            // What follows the first comma stands on its own line, in green.
            final comma = text.indexOf(', ') + 1;
            return Text.rich(
              TextSpan(
                text: comma == 0 ? text : '${text.substring(0, comma)}\n',
                children: [
                  if (comma > 0)
                    TextSpan(
                      text: text.substring(comma + 1),
                      style: TextStyle(color: colors.accent),
                    ),
                ],
              ),
              style: AppType.sans(
                size: 28,
                weight: FontWeight.w600,
                height: 1.12,
                letterSpacing: -0.28,
                color: colors.text,
              ),
            );
          },
        ),
      };

  final Color background;
  final Color? border;
  final Color? glow;
  final Color label;
  final Color body;
  final Color button;
  final Color onButton;
  final Color line;
  final Color node;
  final Widget Function(String text) headline;
}

/// A line down the right side with five places on it, the second one current.
class _ThreadPainter extends CustomPainter {
  const _ThreadPainter(this.style);

  final _BannerStyle style;

  static const _places = [32.0, 106.0, 138.0, 170.0];
  static const _current = 69.0;

  @override
  void paint(Canvas canvas, Size size) {
    if (style.glow case final glow?) {
      // radial-gradient(ellipse 120% 150px at 30% 0)
      const radius = 150.0;
      canvas
        ..save()
        ..translate(size.width * 0.3, 0)
        ..scale(size.width * 1.2 / radius, 1)
        ..drawCircle(
          Offset.zero,
          radius,
          Paint()
            ..shader = RadialGradient(colors: [glow, style.background])
                .createShader(
                  Rect.fromCircle(center: Offset.zero, radius: radius),
                ),
        )
        ..restore();
    }
    final x = size.width - 47;
    canvas.drawRect(
      Rect.fromLTRB(x - 1, 0, x + 1, size.height),
      Paint()..color = style.line,
    );
    final ring = Paint()
      ..color = style.node
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    for (final y in _places) {
      canvas
        ..drawCircle(Offset(x, y), 6, Paint()..color = style.background)
        ..drawCircle(Offset(x, y), 5, ring);
    }
    canvas.drawCircle(Offset(x, _current), 11, Paint()..color = style.node);
  }

  @override
  bool shouldRepaint(_ThreadPainter oldDelegate) =>
      oldDelegate.style.background != style.background;
}
