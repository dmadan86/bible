import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import '../theme/app_type.dart';

/// Vertical track for moving through the chapters of a book. While it is
/// dragged it only says where it would go: opening every chapter on the way
/// would be too much work to stay smooth.
class ChapterScrubber extends StatefulWidget {
  const ChapterScrubber({
    required this.chapter,
    required this.chapterCount,
    required this.onChanged,
    super.key,
  });

  final int chapter;
  final int chapterCount;
  final ValueChanged<int> onChanged;

  @override
  State<ChapterScrubber> createState() => _ChapterScrubberState();
}

class _ChapterScrubberState extends State<ChapterScrubber> {
  static const _dot = 9.0;

  /// The chapter under the finger during a drag.
  int? _dragged;

  void _finish() {
    final target = _dragged;
    if (target == null) return;
    setState(() => _dragged = null);
    if (target != widget.chapter) widget.onChanged(target);
  }

  @override
  Widget build(BuildContext context) {
    final ChapterScrubber(:chapterCount, :onChanged) = widget;
    final chapter = _dragged ?? widget.chapter;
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
                void dragTo(Offset finger) {
                  final position = (finger.dy / constraints.maxHeight).clamp(
                    0,
                    1,
                  );
                  final target = 1 + (position * (chapterCount - 1)).round();
                  if (target == _dragged) return;
                  if (target != chapter) {
                    HapticFeedback.selectionClick().ignore();
                  }
                  setState(() => _dragged = target);
                }

                return GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapUp: (details) {
                    dragTo(details.localPosition);
                    _finish();
                  },
                  onVerticalDragUpdate: (details) =>
                      dragTo(details.localPosition),
                  onVerticalDragEnd: (_) => _finish(),
                  onVerticalDragCancel: () => setState(() => _dragged = null),
                  child: Stack(
                    fit: StackFit.expand,
                    clipBehavior: Clip.none,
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
                      if (_dragged != null)
                        Positioned(
                          right: constraints.maxWidth + 4,
                          top: fraction * (constraints.maxHeight - _dot) - 16,
                          child: _Bubble('$chapter'),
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

/// The number of the chapter, beside the finger that would hide it.
class _Bubble extends StatelessWidget {
  const _Bubble(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Container(
      height: 40,
      constraints: const BoxConstraints(minWidth: 48),
      padding: const EdgeInsets.symmetric(horizontal: 14),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        text,
        textScaler: TextScaler.noScaling,
        style: AppType.sans(
          size: 18,
          weight: FontWeight.w600,
          height: 1,
          color: colors.accent,
        ),
      ),
    );
  }
}
