import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../app/routes.dart';
import '../bible/book.dart';
import '../bible/reference.dart';
import '../home/cover_card.dart';
import '../home/shelf.dart';
import '../theme/app_colors.dart';
import '../theme/app_type.dart';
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: MergeSemantics(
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
        ),
        for (final old in [true, false]) ...[
          SizedBox(height: old ? 16 : 24),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: _TestamentTitle(
              title: old ? 'Old Testament' : 'New Testament',
              progress: Progress.of(_booksOf(old: old), read),
            ),
          ),
          const SizedBox(height: 12),
          _Books(_booksOf(old: old), read),
        ],
      ],
    );
  }

  static List<Book> _booksOf({required bool old}) => [
    for (final book in Book.values)
      if (book.isOldTestament == old) book,
  ];
}

class _Books extends StatelessWidget {
  const _Books(this.books, this.read);

  final List<Book> books;
  final Map<Reference, ChapterRead> read;

  @override
  Widget build(BuildContext context) => SidewaysRow.builder(
    // The longest line under a cover is the one of the most chapters.
    tallest: _BookCard(
      book: Book.psalms,
      progress: Progress.of([Book.psalms], const {}),
      plain: true,
    ),
    count: books.length,
    itemBuilder: (context, index) => _BookCard(
      book: books[index],
      progress: Progress.of([books[index]], read),
    ),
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

/// The cover of a book, as on the other shelves, over how far it is read.
class _BookCard extends StatelessWidget {
  const _BookCard({
    required this.book,
    required this.progress,
    this.plain = false,
  });

  final Book book;
  final Progress progress;

  /// Without its picture.
  final bool plain;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    void open() => context.go(AppRoutes.progress(book));
    final chapters = book.chapterCount;
    return Semantics(
      button: true,
      label:
          '${book.title}, ${progress.percent} read, '
          '${progress.inChapters} chapters finished',
      excludeSemantics: true,
      onTap: open,
      child: InkWell(
        onTap: open,
        borderRadius: BorderRadius.circular(6),
        child: SizedBox(
          width: CoverCard.width * CoverCard.scaleOf(context),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 8,
            children: [
              CoverFace(
                section: book.section,
                photo: plain ? null : Cover.photoOf(book),
                lettering: book.title,
                caption: chapters == 1 ? '1 chapter' : '$chapters chapters',
              ),
              Row(
                spacing: 8,
                children: [
                  ProgressRing(
                    part: progress.part,
                    color: colors.ink(sectionColor(book.section)),
                    size: 24,
                  ),
                  Expanded(
                    child: Text(
                      progress.inChapters,
                      style: AppType.sans(size: 12.5, color: colors.textDim),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
