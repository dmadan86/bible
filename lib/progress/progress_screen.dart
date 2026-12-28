import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../bible/book.dart';
import '../bible/reference.dart';
import '../reader/reader_controller.dart';
import '../shell/destination.dart';
import '../theme/app_colors.dart';
import '../theme/app_type.dart';
import '../theme/section_colors.dart';
import '../widgets/round_button.dart';
import '../widgets/stroke_icon.dart';
import 'chapter_read.dart';
import 'progress.dart';
import 'progress_ring.dart';

/// Every book of one section, and every chapter with how much of it was read.
class ProgressScreen extends ConsumerWidget {
  const ProgressScreen({required this.section, super.key});

  final Section section;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = AppColors.of(context);
    final color = sectionColor(section);
    final read = ref.watch(chaptersReadProvider);
    final books = section.books.toList();
    final progress = Progress.of(books, read);

    void open(Reference place) {
      ref.read(readerProvider.notifier).goTo(place);
      context.go(Destination.read.path);
    }

    return SafeArea(
      bottom: false,
      child: Align(
        alignment: Alignment.topLeft,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: ListView.builder(
            padding: EdgeInsets.only(
              bottom: 30 + MediaQuery.paddingOf(context).bottom,
            ),
            itemCount: books.length + 1,
            itemBuilder: (context, i) => i > 0
                ? _BookProgress(
                    book: books[i - 1],
                    color: color,
                    read: read,
                    onOpen: open,
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(12, 10, 20, 8),
                        child: RoundButton(
                          label: 'Back',
                          shapes: StrokeIcon.back,
                          onTap: () => context.go(Destination.home.path),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        child: Row(
                          spacing: 16,
                          children: [
                            ProgressRing(
                              part: progress.part,
                              color: color,
                              size: 64,
                              child: Padding(
                                padding: const EdgeInsets.all(12),
                                child: FittedBox(
                                  child: Text(
                                    progress.percent,
                                    style: AppType.sans(
                                      size: 16,
                                      weight: FontWeight.w600,
                                      color: colors.text,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Semantics(
                                    container: true,
                                    header: true,
                                    child: Text(
                                      section.title,
                                      style: AppType.serif(
                                        size: 28,
                                        weight: FontWeight.w500,
                                        color: color,
                                      ),
                                    ),
                                  ),
                                  Text(
                                    '${progress.inChapters} chapters read',
                                    style: AppType.sans(
                                      size: 14,
                                      color: colors.textMuted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}

class _BookProgress extends StatelessWidget {
  const _BookProgress({
    required this.book,
    required this.color,
    required this.read,
    required this.onOpen,
  });

  final Book book;
  final Color color;
  final Map<Reference, ChapterRead> read;
  final ValueChanged<Reference> onOpen;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final progress = Progress.of([book], read);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 26, 20, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 10,
        children: [
          Semantics(
            container: true,
            header: true,
            label: '${book.title}, ${progress.percent} read',
            excludeSemantics: true,
            child: Row(
              spacing: 12,
              children: [
                Expanded(
                  child: Text(
                    book.title,
                    style: AppType.serif(
                      size: 18,
                      weight: FontWeight.w500,
                      color: colors.text,
                    ),
                  ),
                ),
                Text(
                  progress.percent,
                  style: AppType.sans(size: 13, color: colors.textDim),
                ),
              ],
            ),
          ),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (var chapter = 1; chapter <= book.chapterCount; chapter++)
                _ChapterSquare(
                  chapter: chapter,
                  read: read[Reference(book, chapter)],
                  color: color,
                  onTap: () => onOpen(Reference(book, chapter)),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Fills up from below as the chapter is read. A finished one is solid.
class _ChapterSquare extends StatelessWidget {
  const _ChapterSquare({
    required this.chapter,
    required this.read,
    required this.color,
    required this.onTap,
  });

  final int chapter;
  final ChapterRead? read;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final whole = read?.isWhole ?? false;
    final part = read?.part ?? 0;
    final fill = whole ? color : color.withValues(alpha: 0.4);
    return Semantics(
      button: true,
      label:
          'Chapter $chapter, '
          '${whole
              ? 'read'
              : part > 0
              ? '${(part * 100).ceil()}% read'
              : 'not read'}',
      excludeSemantics: true,
      onTap: onTap,
      child: Material(
        clipBehavior: Clip.antiAlias,
        borderRadius: BorderRadius.circular(10),
        child: Ink(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: colors.surface,
            gradient: part == 0
                ? null
                : LinearGradient(
                    begin: Alignment.bottomCenter,
                    end: Alignment.topCenter,
                    stops: [part, part],
                    colors: [fill, whole ? fill : colors.surface],
                  ),
          ),
          child: InkWell(
            onTap: onTap,
            child: Center(
              child: FittedBox(
                child: Text(
                  '$chapter',
                  style: AppType.sans(
                    size: 15,
                    weight: FontWeight.w500,
                    color: whole ? const Color(0xFF111214) : colors.text,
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
