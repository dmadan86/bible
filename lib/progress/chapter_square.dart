import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import '../theme/app_type.dart';
import 'chapter_read.dart';

/// Fills up from below as the chapter is read. A finished one is solid.
class ChapterSquare extends StatelessWidget {
  const ChapterSquare({
    required this.chapter,
    required this.read,
    required this.color,
    required this.onTap,
    this.round = false,
    this.next = false,
    super.key,
  });

  final int chapter;
  final ChapterRead? read;
  final Color color;
  final VoidCallback onTap;
  final bool round;

  /// Where reading goes on, which gets a ring.
  final bool next;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final whole = read?.isWhole ?? false;
    final part = read?.part ?? 0;
    final fill = whole ? color : color.withValues(alpha: 0.4);
    return Semantics(
      button: true,
      label:
          'Chapter $chapter, '
          '${whole
              ? 'read'
              : part > 0
              ? '${(part * 100).ceil()}% read'
              : 'not read'}',
      excludeSemantics: true,
      onTap: onTap,
      child: Material(
        clipBehavior: Clip.antiAlias,
        borderRadius: BorderRadius.circular(round ? 24 : 10),
        child: Ink(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(round ? 24 : 10),
            border: next ? Border.all(color: color, width: 2) : null,
            gradient: part == 0
                ? null
                : LinearGradient(
                    begin: Alignment.bottomCenter,
                    end: Alignment.topCenter,
                    stops: [part, part],
                    colors: [fill, whole ? fill : colors.surface],
                  ),
          ),
          child: InkWell(
            onTap: onTap,
            child: Center(
              child: FittedBox(
                child: Text(
                  '$chapter',
                  style: AppType.sans(
                    size: 15,
                    weight: FontWeight.w500,
                    color: !whole
                        ? colors.text
                        : colors.isDay
                        ? const Color(0xFFFFFFFF)
                        : const Color(0xFF111214),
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
