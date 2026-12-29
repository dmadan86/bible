import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../app/routes.dart';
import '../bible/book.dart';
import '../bible/reference.dart';
import '../theme/app_colors.dart';
import '../theme/app_type.dart';
import '../theme/glide.dart';
import '../theme/section_colors.dart';
import 'chapter_read.dart';
import 'progress.dart';
import 'progress_ring.dart';

/// Both testaments on Home, with how much of every book has been read.
class HomeProgress extends ConsumerWidget {
  const HomeProgress({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = AppColors.of(context);
    final read = ref.watch(chaptersReadProvider);
    final all = Progress.of(Book.values, read);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          MergeSemantics(
            child: Semantics(
              header: true,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 2,
                children: [
                  Text(
                    '${all.inChapters} chapters read',
                    style: AppType.sans(size: 14, color: colors.textMuted),
                  ),
                  Text(
                    'Your way through the Bible',
                    style: AppType.sans(
                      size: 20,
                      weight: FontWeight.w600,
                      color: colors.text,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          LayoutBuilder(
            builder: (context, constraints) {
              final lists = [
                for (final old in [true, false])
                  _Testament(
                    title: old ? 'Old Testament' : 'New Testament',
                    books: [
                      for (final book in Book.values)
                        if (book.isOldTestament == old) book,
                    ],
                    read: read,
                  ),
              ];
              final least = 280 * MediaQuery.textScalerOf(context).scale(1);
              return constraints.maxWidth < least * 2 + 20
                  ? Column(spacing: 20, children: lists)
                  : Row(
                      spacing: 20,
                      children: [
                        for (final list in lists) Expanded(child: list),
                      ],
                    );
            },
          ),
        ],
      ),
    );
  }
}

/// The name of a testament over all its books.
class _Testament extends StatelessWidget {
  const _Testament({
    required this.title,
    required this.books,
    required this.read,
  });

  final String title;
  final List<Book> books;
  final Map<Reference, ChapterRead> read;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 10,
    children: [
      _TestamentTitle(title: title, progress: Progress.of(books, read)),
      _BookList(books: books, read: read),
    ],
  );
}

class _TestamentTitle extends StatelessWidget {
  const _TestamentTitle({required this.title, required this.progress});

  final String title;
  final Progress progress;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Semantics(
      container: true,
      header: true,
      label: '$title, ${progress.percent} read',
      excludeSemantics: true,
      child: Row(
        spacing: 12,
        children: [
          Expanded(
            child: Text(
              title,
              style: AppType.serif(
                size: 17,
                weight: FontWeight.w500,
                color: colors.text,
              ),
            ),
          ),
          Text(
            progress.percent,
            style: AppType.sans(
              size: 14,
              weight: FontWeight.w600,
              color: colors.textDim,
            ),
          ),
        ],
      ),
    );
  }
}

/// Scrolls inside Home, with a bar that always shows how far down it is.
class _BookList extends StatefulWidget {
  const _BookList({required this.books, required this.read});

  final List<Book> books;
  final Map<Reference, ChapterRead> read;

  @override
  State<_BookList> createState() => _BookListState();
}

class _BookListState extends State<_BookList> {
  static const _rowHeight = 56.0;

  /// The half row tells that there are more.
  static const _rowsShown = 5.5;

  final _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// At the first or last book, the finger moves Home instead.
  bool _passOn(OverscrollNotification notification) {
    final home = Scrollable.of(context).position;
    home.jumpTo(
      (home.pixels + notification.overscroll).clamp(
        home.minScrollExtent,
        home.maxScrollExtent,
      ),
    );
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final extent =
        _rowHeight * max(1, MediaQuery.textScalerOf(context).scale(1));
    return SizedBox(
      height: min(
        extent * _rowsShown,
        max(extent, MediaQuery.sizeOf(context).height * 0.55),
      ),
      child: Material(
        color: AppColors.of(context).surface,
        clipBehavior: Clip.antiAlias,
        borderRadius: BorderRadius.circular(16),
        child: NotificationListener<OverscrollNotification>(
          onNotification: _passOn,
          child: ScrollbarTheme(
            // Clear of the round corners.
            data: ScrollbarTheme.of(context).copyWith(
              mainAxisMargin: 12,
              crossAxisMargin: 4,
              radius: const Radius.circular(4),
            ),
            child: Scrollbar(
              controller: _scroll,
              thumbVisibility: true,
              child: ScrollConfiguration(
                behavior: ScrollConfiguration.of(context)
                    .copyWith(scrollbars: false, overscroll: false),
                child: ListView.builder(
                  controller: _scroll,
                  physics: GlideScrollPhysics.on(
                    context,
                    parent: const ClampingScrollPhysics(),
                  ),
                  padding: EdgeInsets.zero,
                  itemExtent: extent,
                  itemCount: widget.books.length,
                  itemBuilder: (context, i) => _BookRow(
                    book: widget.books[i],
                    progress: Progress.of([widget.books[i]], widget.read),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _BookRow extends StatelessWidget {
  const _BookRow({required this.book, required this.progress});

  final Book book;
  final Progress progress;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    void open() => context.go(AppRoutes.progress(book));
    return Semantics(
      button: true,
      label:
          '${book.title}, ${progress.percent} read, '
          '${progress.inChapters} chapters finished',
      excludeSemantics: true,
      onTap: open,
      child: InkWell(
        onTap: open,
        child: Padding(
          // Leaves the right edge to the scrollbar.
          padding: const EdgeInsets.fromLTRB(16, 0, 20, 0),
          child: Row(
            spacing: 12,
            children: [
              Expanded(
                child: Text(
                  book.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppType.sans(
                    size: 16,
                    weight: FontWeight.w500,
                    color: sectionTextColor(book.section),
                  ),
                ),
              ),
              Text(
                progress.inChapters,
                style: AppType.sans(size: 13, color: colors.textDim),
              ),
              ProgressRing(
                part: progress.part,
                color: sectionColor(book.section),
                size: 28,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
