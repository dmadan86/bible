import 'package:material_ui/material_ui.dart';

import '../bible/chapter.dart';
import '../bible/reference.dart';
import '../theme/app_colors.dart';
import '../theme/app_type.dart';
import '../theme/cover_colors.dart';
import 'scripture_text.dart';

/// A verse set as a square picture, in the cloth of its book's cover.
class VerseCard extends StatelessWidget {
  const VerseCard({
    required this.place,
    required this.verse,
    required this.translation,
    super.key,
  });

  /// Shared at three times this size.
  static const side = 360.0;
  static const _padding = 28.0;
  static const _textArea = Size(side - 2 * _padding, 230);

  final Reference place;
  final Verse verse;
  final String translation;

  TextSpan _text(double size, Color color) {
    final style = AppType.serif(
      size: size,
      weight: FontWeight.w500,
      height: 1.35,
      color: color,
    );
    return TextSpan(
      style: style,
      children: [
        for (final (index, line) in verse.lines.indexed) ...[
          if (index > 0) const TextSpan(text: '\n'),
          ...scriptureSpans(line.text, style),
        ],
      ],
    );
  }

  /// The largest size at which the whole verse fits.
  double get _size {
    for (var size = 30.0; size > 10; size--) {
      final painter = TextPainter(
        text: _text(size, const Color(0xFF000000)),
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: _textArea.width);
      final fits = painter.height <= _textArea.height;
      painter.dispose();
      if (fits) return size;
    }
    return 10;
  }

  @override
  Widget build(BuildContext context) {
    final cloth = CoverColors.of(place.book.section, AppColors.of(context));
    return MediaQuery.withNoTextScaling(
      child: Container(
        width: side,
        height: side,
        color: cloth.background,
        padding: const EdgeInsets.all(_padding),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: _textArea.height,
              child: Align(
                alignment: Alignment.topLeft,
                child: Text.rich(_text(_size, cloth.foreground)),
              ),
            ),
            const Spacer(),
            Container(height: 1.5, color: cloth.foreground),
            const SizedBox(height: 10),
            Text(
              '${place.title} · $translation',
              style: AppType.sans(
                size: 14,
                weight: FontWeight.w600,
                color: cloth.foreground,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
