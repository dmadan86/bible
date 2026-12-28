import 'package:flutter/widgets.dart';

import '../bible/bible_database.dart';
import '../bible/canon.dart';
import '../bible/reference.dart';
import 'chapter_rows.dart';
import 'missing_chapter.dart';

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

  /// The top and bottom are the room that the bars over the text take.
  final EdgeInsets padding;
  final ValueChanged<Reference> onChapterChanged;

  @override
  State<PagedText> createState() => _PagedTextState();
}

class _PagedTextState extends State<PagedText> {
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
      itemBuilder: (context, page) => _Page(
        rows: _rows,
        page: page,
        first: page == _firstPage ? _firstPosition : 0,
        padding: widget.padding,
      ),
    );
  }
}

/// One chapter, opened at the verse in position [first].
class _Page extends StatefulWidget {
  const _Page({
    required this.rows,
    required this.page,
    required this.first,
    required this.padding,
  });

  final ChapterRows rows;
  final int page;
  final int first;
  final EdgeInsets padding;

  @override
  State<_Page> createState() => _PageState();
}

class _PageState extends State<_Page> {
  static const _centre = ValueKey('opening verse');

  /// The opening verse starts below the bar.
  late final _scroll = ScrollController(
    initialScrollOffset: -widget.padding.top,
  );

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final _Page(:rows, :page, :first, :padding) = widget;
    if (rows.chapter(page).verses.isEmpty) {
      return MissingChapter(
        Canon.chapterAt(page),
        database: rows.database,
        padding: padding,
      );
    }
    return CustomScrollView(
      controller: _scroll,
      center: _centre,
      slivers: [
        SliverPadding(
          padding: padding.copyWith(bottom: 0),
          sliver: SliverList.builder(
            itemCount: first,
            itemBuilder: (context, i) => rows.verse(page, first - 1 - i),
          ),
        ),
        SliverPadding(
          key: _centre,
          padding: padding.copyWith(top: 0),
          sliver: SliverList.builder(
            itemCount: rows.chapter(page).verses.length - first,
            itemBuilder: (context, i) => rows.verse(page, first + i),
          ),
        ),
      ],
    );
  }
}
