import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../bible/reference.dart';
import '../home/home_content.dart';
import '../reader/reader_controller.dart';
import '../shell/destination.dart';
import '../theme/app_colors.dart';
import '../theme/app_type.dart';
import '../widgets/round_button.dart';
import '../widgets/stroke_icon.dart';

/// One word followed through the Bible, as a line of places.
class ThreadScreen extends ConsumerWidget {
  const ThreadScreen({required this.id, super.key});

  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = AppColors.of(context);
    final thread = ref
        .watch(threadsProvider)
        .value
        ?.where((thread) => thread.id == id)
        .firstOrNull;
    final current = ref.watch(readerProvider.select((s) => s.selected));

    void open(Reference place) {
      ref.read(readerProvider.notifier).goTo(place);
      context.go(Destination.read.path);
    }

    final small = AppType.sans(size: 12, color: colors.textMuted);
    return SafeArea(
      bottom: false,
      child: Align(
        alignment: Alignment.topLeft,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: ListView(
            padding: const EdgeInsets.only(bottom: 30),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 20, 8),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: RoundButton(
                    label: 'Back',
                    shapes: StrokeIcon.back,
                    onTap: () => context.go(Destination.home.path),
                  ),
                ),
              ),
              if (thread != null) ...[
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        spacing: 12,
                        children: [
                          Text(
                            'THREAD',
                            style: small.copyWith(
                              fontWeight: FontWeight.w500,
                              letterSpacing: 1.2,
                            ),
                          ),
                          Text(
                            '${thread.places.first.place.book.title} to '
                            '${thread.places.last.place.book.title}',
                            style: small,
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Semantics(
                        header: true,
                        child: Text(
                          thread.title,
                          style: AppType.serif(
                            size: 30,
                            weight: FontWeight.w500,
                            height: 1.15,
                            color: colors.text,
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${thread.banner.headline}. '
                        'Tap any to read it in context.',
                        style: AppType.sans(size: 14, color: colors.textMuted),
                      ),
                      const SizedBox(height: 12),
                    ],
                  ),
                ),
                for (final stop in thread.places)
                  _Stop(
                    stop: stop,
                    current: stop.place == current,
                    onTap: () => open(stop.place),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _Stop extends StatelessWidget {
  const _Stop({required this.stop, required this.current, required this.onTap});

  final ThreadPlace stop;
  final bool current;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    // The design's 112 px, wider for large text as far as there is room.
    final names = MediaQuery.textScalerOf(context)
        .scale(112)
        .clamp(112.0, MediaQuery.sizeOf(context).width * 0.35);
    return Semantics(
      button: true,
      selected: current,
      label: '${stop.place.title}. ${stop.snippet}',
      excludeSemantics: true,
      onTap: onTap,
      child: InkWell(
        onTap: onTap,
        child: CustomPaint(
          painter: _LinePainter(
            x: 20 + names + 10 + 11,
            line: colors.threadLine,
            node: colors.accent,
            background: colors.background,
            current: current,
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 64),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
              child: Row(
                children: [
                  SizedBox(
                    width: names,
                    child: Text(
                      stop.place.title,
                      textAlign: TextAlign.right,
                      style: AppType.sans(
                        size: 13,
                        weight: current ? FontWeight.w600 : FontWeight.w500,
                        color: current ? colors.accent : colors.textMuted,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10 + 22 + 10),
                  Expanded(
                    child: Text(
                      stop.snippet,
                      style: AppType.serif(
                        size: current ? 19 : 16,
                        height: 1.3,
                        color: current ? colors.text : colors.textDim,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The part of the line that runs through one place, with its node.
class _LinePainter extends CustomPainter {
  const _LinePainter({
    required this.x,
    required this.line,
    required this.node,
    required this.background,
    required this.current,
  });

  final double x;
  final Color line;
  final Color node;
  final Color background;
  final bool current;

  @override
  void paint(Canvas canvas, Size size) {
    final centre = Offset(x, size.height / 2);
    canvas.drawRect(
      Rect.fromLTRB(x - 1, 0, x + 1, size.height),
      Paint()..color = line,
    );
    if (current) {
      canvas.drawCircle(centre, 9, Paint()..color = node);
    } else {
      canvas
        ..drawCircle(centre, 5, Paint()..color = background)
        ..drawCircle(
          centre,
          4,
          Paint()
            ..color = node
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2,
        );
    }
  }

  @override
  bool shouldRepaint(_LinePainter old) =>
      old.x != x ||
      old.line != line ||
      old.node != node ||
      old.background != background ||
      old.current != current;
}
