import 'package:flutter/widgets.dart';

import '../bible/bible_database.dart';
import '../bible/canon.dart';
import '../bible/reference.dart';
import 'chapter_rows.dart';

/// One chapter to a page, turned by swiping sideways.
class PagedText extends StatefulWidget {
  const PagedText({
    required this.database,
    required this.start,
    required this.padding,
    required this.onChapterChanged,
    super.key,
  });

  final BibleDatabase database;
  final Reference start;
  final EdgeInsets padding;
  final ValueChanged<Reference> onChapterChanged;

  @override
  State<PagedText> createState() => _PagedTextState();
}

class _PagedTextState extends State<PagedText> {
  static const _centre = ValueKey('opening verse');

  late final _rows = ChapterRows(widget.database);
  late final int _firstPage = Canon.indexOf(widget.start);
  late final int _firstPosition = _rows.positionOf(widget.start);
  late final _pages = PageController(initialPage: _firstPage);

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PageView.builder(
      controller: _pages,
      itemCount: Canon.chapterCount,
      onPageChanged: (page) => widget.onChapterChanged(Canon.chapterAt(page)),
      itemBuilder: (context, page) =>
          _page(page, page == _firstPage ? _firstPosition : 0),
    );
  }

  /// One chapter, opened at the verse in position [first].
  Widget _page(int page, int first) {
    final sides = widget.padding.copyWith(top: 0, bottom: 0);
    return CustomScrollView(
      primary: false,
      center: _centre,
      slivers: [
        SliverPadding(
          padding: sides,
          sliver: SliverList.builder(
            itemCount: first,
            itemBuilder: (context, i) => _rows.verse(page, first - 1 - i),
          ),
        ),
        SliverPadding(
          key: _centre,
          padding: widget.padding,
          sliver: SliverList.builder(
            itemCount: _rows.chapter(page).verses.length - first,
            itemBuilder: (context, i) => _rows.verse(page, first + i),
          ),
        ),
      ],
    );
  }
}
