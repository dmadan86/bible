import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../bible/book.dart';
import '../bible/reference.dart';
import '../listen/listen_controller.dart';
import '../reader/reader_controller.dart';
import '../shell/destination.dart';
import '../theme/app_colors.dart';
import '../theme/app_type.dart';
import '../theme/section_colors.dart';
import '../widgets/round_button.dart';
import '../widgets/stroke_icon.dart';
import 'book_scenes.dart';
import 'chapter_square.dart';
import 'progress.dart';
import 'progress_ring.dart';
import 'scenes_view.dart';

/// One book, and every chapter with how much of it was read.
class ProgressScreen extends ConsumerWidget {
  const ProgressScreen({required this.book, super.key});

  final Book book;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = AppColors.of(context);
    final color = colors.ink(sectionColor(book.section));
    final read = ref.watch(chaptersReadProvider);
    final progress = Progress.of([book], read);

    void open(Reference place) {
      ref.read(readerProvider.notifier).goTo(place);
      context.go(Destination.read.path);
    }

    if (BookScenes.of(book) case final scenes?) {
      return Align(
        alignment: Alignment.topLeft,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: ScenesView(
            book: book,
            scenes: scenes,
            onBack: () => context.go(Destination.home.path),
            onRead: open,
            onListen: (place) {
              ref.read(listenProvider.notifier).play(from: place);
              context.go(Destination.listen.path);
            },
          ),
        ),
      );
    }

    return SafeArea(
      bottom: false,
      child: Align(
        alignment: Alignment.topLeft,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: ListView(
            padding: EdgeInsets.only(
              bottom: 30 + MediaQuery.paddingOf(context).bottom,
            ),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 20, 8),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: RoundButton(
                    label: 'Back',
                    shapes: StrokeIcon.back,
                    onTap: () => context.go(Destination.home.path),
                  ),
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
                              book.title,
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
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 26, 20, 0),
                child: Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (var i = 1; i <= book.chapterCount; i++)
                      ChapterSquare(
                        chapter: i,
                        read: read[Reference(book, i)],
                        color: color,
                        onTap: () => open(Reference(book, i)),
                      ),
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
