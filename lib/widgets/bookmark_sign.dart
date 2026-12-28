import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import '../user/bookmark.dart';
import 'stroke_icon.dart';

/// A bookmark in its own colour, or its emoji.
class BookmarkSign extends StatelessWidget {
  const BookmarkSign(this.look, {this.size = 18, this.color, super.key});

  final BookmarkLook look;
  final double size;

  /// Replaces the colour of the bookmark, for use on top of it.
  final Color? color;

  @override
  Widget build(BuildContext context) => switch (look.emoji) {
    final emoji? => SizedBox.square(
      dimension: size,
      child: FittedBox(
        child: Text(
          emoji,
          textScaler: TextScaler.noScaling,
          style: TextStyle(
            fontSize: size,
            height: 1.2,
            color: AppColors.of(context).text,
          ),
        ),
      ),
    ),
    null => StrokeIcon(
      StrokeIcon.bookmark,
      size: size,
      color: color ?? look.color.on(AppColors.of(context)),
    ),
  };
}

/// Bookmark looks to choose from, each in a circle. The chosen one has a ring.
class BookmarkLooks extends StatelessWidget {
  const BookmarkLooks({
    required this.looks,
    required this.selected,
    required this.onSelected,
    this.semanticPrefix = '',
    super.key,
  });

  final List<BookmarkLook> looks;
  final BookmarkLook? selected;
  final ValueChanged<BookmarkLook> onSelected;
  final String semanticPrefix;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final look in looks)
          Semantics(
            button: true,
            inMutuallyExclusiveGroup: true,
            selected: look == selected,
            label: '$semanticPrefix${look.label}',
            excludeSemantics: true,
            onTap: () => onSelected(look),
            child: Material(
              color: colors.surface,
              shape: CircleBorder(
                side: look == selected
                    ? BorderSide(color: colors.text, width: 2)
                    : BorderSide.none,
              ),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: () => onSelected(look),
                child: SizedBox.square(
                  dimension: 48,
                  child: Center(child: BookmarkSign(look, size: 22)),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
