import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import '../theme/app_type.dart';

/// Vertical track for moving through the chapters of a book.
class ChapterScrubber extends StatelessWidget {
  const ChapterScrubber({
    required this.chapter,
    required this.chapterCount,
    required this.onChanged,
    super.key,
  });

  static const _dot = 9.0;

  final int chapter;
  final int chapterCount;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final fraction = chapterCount == 1
        ? 0.0
        : (chapter - 1) / (chapterCount - 1);
    final label = AppType.sans(size: 10, height: 1, color: colors.textMuted);
    return Semantics(
      slider: true,
      label: 'Chapter',
      value: '$chapter of $chapterCount',
      increasedValue: chapter < chapterCount ? '${chapter + 1}' : null,
      decreasedValue: chapter > 1 ? '${chapter - 1}' : null,
      onIncrease: chapter < chapterCount ? () => onChanged(chapter + 1) : null,
      onDecrease: chapter > 1 ? () => onChanged(chapter - 1) : null,
      excludeSemantics: true,
      child: Column(
        spacing: 6,
        children: [
          Text('1', style: label, textScaler: TextScaler.noScaling),
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                void moveTo(double y) {
                  final position = (y / constraints.maxHeight).clamp(0, 1);
                  final target = 1 + (position * (chapterCount - 1)).round();
                  if (target == chapter) return;
                  HapticFeedback.selectionClick().ignore();
                  onChanged(target);
                }

                return GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapUp: (details) => moveTo(details.localPosition.dy),
                  onVerticalDragUpdate: (details) =>
                      moveTo(details.localPosition.dy),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Center(
                        child: Container(
                          width: 1,
                          height: double.infinity,
                          color: colors.track,
                        ),
                      ),
                      Align(
                        alignment: Alignment(0, fraction * 2 - 1),
                        child: Container(
                          width: _dot,
                          height: _dot,
                          decoration: BoxDecoration(
                            color: colors.accent,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
          Text('$chapterCount', style: label, textScaler: TextScaler.noScaling),
        ],
      ),
    );
  }
}
