import 'package:material_ui/material_ui.dart';

import '../bible/chapter.dart';
import '../reader/scripture_text.dart';
import '../theme/app_colors.dart';
import '../theme/app_type.dart';

/// A verse in a list: its place, its words and whatever belongs to it.
class VerseRow extends StatelessWidget {
  const VerseRow({
    required this.title,
    required this.text,
    required this.onTap,
    this.emphasis = const [],
    this.signs = const [],
    this.detail,
    this.note = '',
    this.maxLines,
    this.spoken = '',
    super.key,
  });

  final String title;
  final String text;

  /// Parts of [text] to bring out, as start and end.
  final List<(int, int)> emphasis;

  /// Small icons after the title.
  final List<Widget> signs;

  /// Muted text at the end of the title line.
  final String? detail;
  final String note;
  final int? maxLines;

  /// Read out after the verse by screen readers, in place of [signs] and
  /// [note].
  final String spoken;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final style = AppType.serif(size: 16, height: 1.45, color: colors.textDim);
    return Semantics(
      container: true,
      button: true,
      label: '$title. ${Verse.spoken(text)} $spoken'.trimRight(),
      excludeSemantics: true,
      onTap: onTap,
      child: InkWell(
        onTap: onTap,
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 20),
          padding: const EdgeInsets.symmetric(vertical: 14),
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: colors.hairline)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 6,
            children: [
              Row(
                spacing: 8,
                children: [
                  Expanded(
                    child: Row(
                      spacing: 8,
                      children: [
                        Flexible(
                          child: Text(
                            title,
                            style: AppType.sans(
                              size: 13,
                              weight: FontWeight.w600,
                              color: colors.accent,
                            ),
                          ),
                        ),
                        ...signs,
                      ],
                    ),
                  ),
                  if (detail case final detail?)
                    Text(
                      detail,
                      style: AppType.sans(size: 12, color: colors.textMuted),
                    ),
                ],
              ),
              Text.rich(
                TextSpan(
                  children: emphasise(
                    scriptureSpans(text, style),
                    emphasis,
                    TextStyle(color: colors.accent),
                  ),
                ),
                style: style,
                maxLines: maxLines,
                overflow: maxLines == null ? null : TextOverflow.ellipsis,
              ),
              if (note.isNotEmpty)
                Text(
                  note,
                  maxLines: 4,
                  overflow: TextOverflow.ellipsis,
                  style: AppType.sans(
                    size: 14,
                    height: 1.5,
                    color: colors.text,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
