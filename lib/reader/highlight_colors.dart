import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import '../user/bookmark.dart';
import '../widgets/stroke_icon.dart';

/// The highlighters, in one row. The one in use has a tick and a ring.
class HighlightColors extends StatelessWidget {
  const HighlightColors({
    required this.selected,
    required this.onSelected,
    super.key,
  });

  static const height = 48.0;

  /// Null while the verses have no highlight, or not all the same one.
  final MarkColor? selected;
  final ValueChanged<MarkColor> onSelected;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 360),
        child: Row(
          children: [
            for (final color in MarkColor.highlighters)
              Expanded(
                child: Semantics(
                  button: true,
                  toggled: color == selected,
                  label: 'Highlight, ${color.label.toLowerCase()}',
                  excludeSemantics: true,
                  onTap: () => onSelected(color),
                  child: InkResponse(
                    onTap: () => onSelected(color),
                    radius: 24,
                    child: SizedBox(
                      height: height,
                      child: Center(
                        child: Container(
                          width: 32,
                          height: 32,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: color.on(colors),
                            shape: BoxShape.circle,
                            border: color == selected
                                ? Border.all(color: colors.text, width: 2)
                                : null,
                          ),
                          child: color == selected
                              ? StrokeIcon(
                                  StrokeIcon.check,
                                  size: 16,
                                  color: colors.onAccent,
                                )
                              : null,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
