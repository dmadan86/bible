import 'package:material_ui/material_ui.dart';

import '../bible/bible_database.dart';
import '../bible/canon.dart';
import '../bible/reference.dart';
import '../theme/app_colors.dart';
import '../theme/app_type.dart';
import 'chapter_rows.dart';
import 'verse_block.dart';

/// The whole Bible as one page. It opens at [start] and builds only the verses
/// near the screen, in both directions.
class ScrollingText extends StatefulWidget {
  const ScrollingText({
    required this.database,
    required this.start,
    required this.padding,
    required this.topEdge,
    required this.onChapterChanged,
    super.key,
  });

  final BibleDatabase database;
  final Reference start;

  /// The top and bottom are the room that the bars over the text take.
  final EdgeInsets padding;

  /// Where the text comes out from under the bar above it right now.
  final ValueGetter<double> topEdge;
  final ValueChanged<Reference> onChapterChanged;

  @override
  State<ScrollingText> createState() => _ScrollingTextState();
}

class _ScrollingTextState extends State<ScrollingText> {
  static const _centre = ValueKey('opening verse');

  late final _rows = ChapterRows(widget.database);

  /// Row number of each chapter's title. Its verses are the rows after it.
  late final List<int> _titleRows = () {
    var next = 0;
    // A chapter that the translation does not have takes no rows at all.
    return [
      for (final count in widget.database.verseCounts)
        if (count == 0) next else (next += count + 1) - count - 1,
    ];
  }();
  late final int _rowCount = widget.database.verseCounts.fold(
    0,
    (sum, count) => count == 0 ? sum : sum + count + 1,
  );

  /// The verse to open at. Whatever comes before it sits just above, out of
  /// sight. For the first verse that is the chapter title, which the bar over
  /// the text already shows.
  late final int _firstRow =
      _titleRows[Canon.indexOf(widget.start)] +
      1 +
      _rows.positionOf(widget.start);

  /// The opening verse starts below the bar.
  late final _scroll = ScrollController(
    initialScrollOffset: -widget.padding.top,
  );

  final _mounted = <int, BuildContext>{};
  bool _checkPending = false;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  int _chapterOfRow(int row) {
    var low = 0;
    var high = _titleRows.length - 1;
    while (low < high) {
      final middle = (low + high + 1) >> 1;
      if (_titleRows[middle] <= row) {
        low = middle;
      } else {
        high = middle - 1;
      }
    }
    return low;
  }

  bool _onScroll(ScrollNotification notification) {
    if (notification.depth != 0 || _checkPending) return false;
    // Rows are only in their new places once this frame has been laid out.
    _checkPending = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkPending = false;
      if (mounted) _reportChapter();
    });
    return false;
  }

  void _reportChapter() {
    final viewport = context.findRenderObject()! as RenderBox;
    // The chapter in view is the one that holds the first row reaching below
    // the top edge.
    final edge = widget.topEdge() + 1;
    int? top;
    for (final MapEntry(key: row, value: rowContext) in _mounted.entries) {
      if (top != null && row >= top) continue;
      final box = rowContext.findRenderObject();
      if (box is! RenderBox || !box.attached || !box.hasSize) continue;
      final bottom = box
          .localToGlobal(Offset(0, box.size.height), ancestor: viewport)
          .dy;
      if (bottom > edge) top = row;
    }
    if (top != null) {
      widget.onChapterChanged(Canon.chapterAt(_chapterOfRow(top)));
    }
  }

  Widget _row(int row) {
    final chapter = _chapterOfRow(row);
    final position = row - _titleRows[chapter] - 1;
    return _Tracked(
      key: ValueKey(row),
      row: row,
      mounted: _mounted,
      child: position < 0
          ? _ChapterTitle(Canon.chapterAt(chapter))
          : _rows.verse(chapter, position),
    );
  }

  @override
  Widget build(BuildContext context) {
    return NotificationListener<ScrollNotification>(
      onNotification: _onScroll,
      child: CustomScrollView(
        controller: _scroll,
        center: _centre,
        slivers: [
          SliverPadding(
            padding: widget.padding.copyWith(bottom: 0),
            sliver: SliverList.builder(
              itemCount: _firstRow,
              itemBuilder: (context, i) => _row(_firstRow - 1 - i),
            ),
          ),
          SliverPadding(
            key: _centre,
            padding: widget.padding.copyWith(top: 0),
            sliver: SliverList.builder(
              itemCount: _rowCount - _firstRow,
              itemBuilder: (context, i) => _row(_firstRow + i),
            ),
          ),
        ],
      ),
    );
  }
}

/// Keeps a list of the rows that exist right now.
class _Tracked extends StatefulWidget {
  const _Tracked({
    required this.row,
    required this.mounted,
    required this.child,
    super.key,
  });

  final int row;
  final Map<int, BuildContext> mounted;
  final Widget child;

  @override
  State<_Tracked> createState() => _TrackedState();
}

class _TrackedState extends State<_Tracked> {
  @override
  void initState() {
    super.initState();
    widget.mounted[widget.row] = context;
  }

  @override
  void dispose() {
    widget.mounted.remove(widget.row);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class _ChapterTitle extends StatelessWidget {
  const _ChapterTitle(this.place);

  final Reference place;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        VerseBlock.bleed,
        34,
        VerseBlock.bleed,
        10,
      ),
      child: Semantics(
        header: true,
        child: Text(
          place.title,
          style: AppType.serif(
            size: 22,
            weight: FontWeight.w500,
            color: AppColors.of(context).text,
          ),
        ),
      ),
    );
  }
}
