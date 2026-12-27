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
  late final _rows = ChapterRows(widget.database);
  late final _pages = PageController(initialPage: Canon.indexOf(widget.start));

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
      itemBuilder: (context, page) => ListView.builder(
        primary: false,
        padding: widget.padding,
        itemCount: _rows.chapter(page).verses.length,
        itemBuilder: (context, i) => _rows.verse(page, i),
      ),
    );
  }
}
