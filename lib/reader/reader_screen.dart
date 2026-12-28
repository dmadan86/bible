import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../bible/bible_providers.dart';
import '../bible/reference.dart';
import '../settings/reading_settings_sheet.dart';
import '../settings/settings.dart';
import '../theme/app_colors.dart';
import '../theme/app_type.dart';
import '../user/reading_progress.dart';
import 'book_picker.dart';
import 'chapter_scrubber.dart';
import 'paged_text.dart';
import 'reader_controller.dart';
import 'scrolling_text.dart';
import 'verse_actions.dart';

class ReaderScreen extends ConsumerStatefulWidget {
  const ReaderScreen({super.key});

  /// How long a chapter stays open before it counts as being read, so that
  /// chapters passed on the way to another do not fill up Home.
  static const dwell = Duration(seconds: 2);

  @override
  ConsumerState<ReaderScreen> createState() => _ReaderScreenState();
}

class _ReaderScreenState extends ConsumerState<ReaderScreen> {
  // 14 px and 32 px in the design, less the 8 px that a verse block bleeds.
  static const _textPadding = EdgeInsets.only(left: 6, right: 24, bottom: 24);
  static const _maxWidth = 680.0;

  Timer? _dwell;

  @override
  void initState() {
    super.initState();
    // A jump counts even when it leads to the chapter that is already open.
    ref.listenManual(
      readerProvider.select((state) => (state.place, state.jumps)),
      fireImmediately: true,
      (_, next) {
        _dwell?.cancel();
        _dwell = Timer(
          ReaderScreen.dwell,
          () => ref.read(readingProgressProvider.notifier).record(next.$1),
        );
      },
    );
  }

  @override
  void dispose() {
    _dwell?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final database = ref.watch(bibleProvider);
    final place = ref.watch(readerProvider.select((state) => state.place));
    final selected = ref.watch(
      readerProvider.select((state) => state.selected),
    );
    // Only read when the text opens: a selected verse is where to open it.
    final start = selected?.wholeChapter == place ? selected! : place;
    final jumps = ref.watch(readerProvider.select((state) => state.jumps));
    final mode = ref.watch(settingsProvider.select((s) => s.readingMode));
    final controller = ref.read(readerProvider.notifier);

    return SafeArea(
      bottom: false,
      child: LayoutBuilder(
        builder: (context, constraints) {
          // The text keeps to a column, but scrolling and swiping work across
          // the whole screen, where thumbs rest on a tablet.
          final margin = math
              .max(0, (constraints.maxWidth - _maxWidth) / 2)
              .toDouble();
          final padding =
              _textPadding + EdgeInsets.symmetric(horizontal: margin);
          return Column(
            children: [
              Padding(
                padding: EdgeInsets.symmetric(horizontal: margin),
                child: const _Header(),
              ),
              Expanded(
                child: switch (database) {
                  AsyncValue(:final value?) => Stack(
                    children: [
                      // A new key opens the text afresh at the chosen place.
                      Positioned.fill(
                        child: switch (mode) {
                          ReadingMode.scroll => ScrollingText(
                            key: ValueKey((value, jumps)),
                            database: value,
                            start: start,
                            padding: padding,
                            onChapterChanged: controller.arrivedAt,
                          ),
                          ReadingMode.swipe => PagedText(
                            key: ValueKey((value, jumps)),
                            database: value,
                            start: start,
                            padding: padding,
                            onChapterChanged: controller.arrivedAt,
                          ),
                        },
                      ),
                      if (place.book.chapterCount > 1)
                        Positioned(
                          top: 30,
                          right: margin,
                          bottom: 10,
                          width: 28,
                          child: ChapterScrubber(
                            chapter: place.chapter,
                            chapterCount: place.book.chapterCount,
                            onChanged: (chapter) =>
                                controller.goTo(Reference(place.book, chapter)),
                          ),
                        ),
                    ],
                  ),
                  AsyncError() => _OpenError(
                    onRetry: () => ref.invalidate(bibleProvider),
                  ),
                  _ => const SizedBox.shrink(),
                },
              ),
              if (selected != null)
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: margin),
                  child: VerseActions(verse: selected),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _Header extends ConsumerWidget {
  const _Header();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = AppColors.of(context);
    final place = ref.watch(readerProvider.select((state) => state.place));
    final translation = ref.watch(currentTranslationProvider).value;
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 10, 14, 6),
      child: Row(
        children: [
          Expanded(
            child: Align(
              alignment: Alignment.centerLeft,
              child: Semantics(
                button: true,
                hint: 'Choose book and chapter',
                child: InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: () => showBookPicker(context),
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 44),
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    // Very large text shrinks to fit rather than wrapping.
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        spacing: 8,
                        children: [
                          Text(
                            place.title,
                            style: AppType.serif(
                              size: 22,
                              weight: FontWeight.w500,
                              color: colors.text,
                            ),
                          ),
                          Text(
                            translation?.abbreviation ?? '',
                            style: AppType.sans(
                              size: 12.5,
                              weight: FontWeight.w600,
                              letterSpacing: 0.75,
                              color: colors.accent,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          Semantics(
            button: true,
            label: 'Reading settings',
            excludeSemantics: true,
            onTap: () => showReadingSettings(context),
            child: InkWell(
              borderRadius: BorderRadius.circular(22),
              onTap: () => showReadingSettings(context),
              child: SizedBox.square(
                dimension: 44,
                child: Center(
                  child: Text(
                    'Aa',
                    textScaler: TextScaler.noScaling,
                    style: AppType.serif(size: 18, color: colors.text),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _OpenError extends StatelessWidget {
  const _OpenError({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: 8,
        children: [
          Text(
            "This translation couldn't be opened.",
            style: AppType.sans(
              size: 14,
              color: AppColors.of(context).textMuted,
            ),
          ),
          TextButton(onPressed: onRetry, child: const Text('Try again')),
        ],
      ),
    );
  }
}
