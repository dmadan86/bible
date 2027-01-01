import 'package:material_ui/material_ui.dart';

import '../bible/chapter.dart';
import '../theme/app_colors.dart';
import '../theme/app_type.dart';
import '../theme/motion.dart';
import '../user/verse_marks.dart';
import '../widgets/bookmark_sign.dart';
import '../widgets/stroke_icon.dart';
import 'scripture_text.dart';

/// One verse: number in a hanging column, text in its printed lines.
class VerseBlock extends StatelessWidget {
  const VerseBlock({
    required this.verse,
    required this.textSize,
    this.headings = const [],
    this.selected = false,
    this.steady = false,
    this.marks = VerseMarks.none,
    this.onTap,
    super.key,
  });

  /// The block reaches this far beyond the text on both sides, which is the
  /// room the highlight of a selected verse needs.
  static const bleed = 8.0;

  /// How much taller a verse gets when it is selected.
  static const growth = 16.0;

  static const _numberWidth = 18.0;
  static const _numberGap = 6.0;
  static const _turnover = 20.0;

  final Verse verse;
  final double textSize;

  /// Labels that fall in the middle of this verse.
  final List<Heading> headings;
  final bool selected;

  /// Whether the block is as tall when it is not selected, and changes calmly.
  /// Text that moves along with a voice would jump otherwise.
  final bool steady;
  final VerseMarks marks;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final tinted = selected || marks.highlighted;
    final style = AppType.serif(
      size: textSize,
      height: 1.45,
      color: selected ? colors.text : colors.textDim,
    );
    return Semantics(
      // Its own stop for screen readers, apart from any heading above it.
      container: true,
      button: onTap != null,
      selected: selected,
      label: [
        'Verse ${verse.label}. ${Verse.spoken(verse.text)}',
        ?marks.spokenHighlight,
        ?marks.spokenBookmark,
        if (marks.hasNote) 'Has a note.',
      ].join(' '),
      onTap: onTap,
      excludeSemantics: true,
      child: _Pressable(
        onTap: onTap,
        child: AnimatedContainer(
          duration: Motion.of(context, steady ? Motion.verse : Motion.quick),
          curve: Motion.curve,
          padding: EdgeInsets.symmetric(
            horizontal: bleed,
            vertical: tinted || steady ? growth / 2 : 0,
          ),
          decoration: BoxDecoration(
            color: switch (marks.highlight) {
              final color? => color.behindText(colors),
              null when selected => colors.accentTint,
              null => colors.accentTint.withValues(alpha: 0),
            },
            borderRadius: BorderRadius.circular(10),
          ),
          // Tells a highlighted verse that is selected from one that isn't.
          foregroundDecoration: BoxDecoration(
            border: Border.all(
              color: colors.accent.withValues(
                alpha: selected && marks.highlighted ? 1 : 0,
              ),
              width: 1.5,
            ),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              SizedBox(
                width: _numberWidth,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Three digits, or large system text, shrink to the column.
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: AlignmentDirectional.centerStart,
                      child: Text(
                        verse.label,
                        style: AppType.sans(
                          size: 11.5,
                          weight: selected ? FontWeight.w600 : FontWeight.w400,
                          color: selected ? colors.accent : colors.textMuted,
                        ),
                      ),
                    ),
                    for (final sign in [
                      if (marks.bookmark case final look?)
                        BookmarkSign(look, size: 12),
                      if (marks.hasNote)
                        StrokeIcon(
                          StrokeIcon.note,
                          size: 12,
                          color: colors.accent,
                        ),
                    ])
                      Padding(
                        padding: const EdgeInsets.only(top: 3),
                        child: sign,
                      ),
                  ],
                ),
              ),
              const SizedBox(width: _numberGap),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final line in verse.lines) ...[
                      for (final heading in headings)
                        if (heading.offset == line.start && line.start > 0)
                          HeadingText(heading),
                      if (line.isPoetry)
                        _HangingLine(
                          text: line.text,
                          style: style,
                          indent: _turnover,
                        )
                      else
                        Text.rich(
                          TextSpan(children: scriptureSpans(line.text, style)),
                          style: style,
                        ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A line of poetry whose overflow is indented, as in a printed Bible.
class _HangingLine extends StatelessWidget {
  const _HangingLine({
    required this.text,
    required this.style,
    required this.indent,
  });

  final String text;
  final TextStyle style;
  final double indent;

  @override
  Widget build(BuildContext context) {
    final resolved = DefaultTextStyle.of(context).style.merge(style);
    return LayoutBuilder(
      builder: (context, constraints) {
        final painter = TextPainter(
          text: TextSpan(
            style: resolved,
            children: scriptureSpans(text, resolved),
          ),
          textDirection: Directionality.of(context),
          textScaler: MediaQuery.textScalerOf(context),
        )..layout(maxWidth: constraints.maxWidth);
        final end = painter.getLineBoundary(const TextPosition(offset: 0)).end;
        painter.dispose();
        final first = text.substring(0, end).trimRight();
        final rest = text.substring(end).trimLeft();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text.rich(
              TextSpan(children: scriptureSpans(first, style)),
              style: style,
            ),
            if (rest.isNotEmpty)
              Padding(
                padding: EdgeInsetsDirectional.only(start: indent),
                child: Text.rich(
                  TextSpan(children: scriptureSpans(rest, style)),
                  style: style,
                ),
              ),
          ],
        );
      },
    );
  }
}

class HeadingText extends StatelessWidget {
  const HeadingText(this.heading, {super.key});

  final Heading heading;

  @override
  Widget build(BuildContext context) {
    final isTranslators = heading.kind == HeadingKind.section;
    // Letters that join, as in Arabic and Hindi, must not be spread out.
    final hasCapitals = heading.text.toUpperCase() != heading.text;
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Semantics(
        container: true,
        header: true,
        label: heading.text,
        excludeSemantics: true,
        child: Text(
          isTranslators
              ? heading.text
              : heading.text.toUpperCase().replaceFirst(RegExp(r'\.$'), ''),
          style: AppType.sans(
            size: 12,
            weight: FontWeight.w500,
            letterSpacing: isTranslators || !hasCapitals ? 0 : 1.2,
            color: AppColors.of(context).textMuted,
          ),
        ),
      ),
    );
  }
}

/// Takes taps, and the Enter key from people who use a keyboard, who see a
/// frame around the verse they are at.
class _Pressable extends StatefulWidget {
  const _Pressable({required this.onTap, required this.child});

  final VoidCallback? onTap;
  final Widget child;

  @override
  State<_Pressable> createState() => _PressableState();
}

class _PressableState extends State<_Pressable> {
  bool _focused = false;

  late final _actions = <Type, Action<Intent>>{
    ActivateIntent: CallbackAction<ActivateIntent>(
      onInvoke: (_) => widget.onTap?.call(),
    ),
  };

  @override
  Widget build(BuildContext context) => FocusableActionDetector(
    enabled: widget.onTap != null,
    actions: _actions,
    onShowFocusHighlight: (focused) => setState(() => _focused = focused),
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: widget.onTap,
      child: _focused
          ? DecoratedBox(
              position: DecorationPosition.foreground,
              decoration: BoxDecoration(
                border: Border.all(color: AppColors.of(context).accent),
                borderRadius: BorderRadius.circular(10),
              ),
              child: widget.child,
            )
          : widget.child,
    ),
  );
}
