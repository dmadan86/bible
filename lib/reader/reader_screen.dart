import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../bible/bible_providers.dart';
import '../bible/reference.dart';
import '../settings/reading_settings_sheet.dart';
import '../settings/settings.dart';
import '../shell/bars.dart';
import '../theme/app_colors.dart';
import '../theme/app_type.dart';
import '../theme/motion.dart';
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
  static const _textPadding = EdgeInsets.only(left: 6, right: 24);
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

  // Nothing is watched here, so that a new selection or chapter rebuilds only
  // the parts that show it and not every verse.
  @override
  Widget build(BuildContext context) => SafeArea(
    bottom: false,
    child: LayoutBuilder(
      builder: (context, constraints) {
        // The text keeps to a column, but scrolling and swiping work across
        // the whole screen, where thumbs rest on a tablet.
        final margin = math
            .max(0, (constraints.maxWidth - _maxWidth) / 2)
            .toDouble();
        final sides = EdgeInsets.symmetric(horizontal: margin);
        final top = _Header.heightOf(context);
        final bottom = MediaQuery.paddingOf(context).bottom;
        final room = EdgeInsets.only(top: top, bottom: bottom);
        return ClipRect(
          child: Stack(
            children: [
              Positioned.fill(
                child: _Text(
                  padding:
                      _textPadding +
                      sides +
                      room +
                      // The buttons for a selected verse float over the text.
                      const EdgeInsets.only(bottom: VerseActions.height),
                  margin: margin,
                  room: room,
                ),
              ),
              Positioned(
                top: 0,
                left: margin,
                right: margin,
                height: top,
                child: const _SlidingHeader(),
              ),
              Positioned(
                left: margin,
                right: margin,
                bottom: 0,
                child: const _SelectedVerseActions(),
              ),
            ],
          ),
        );
      },
    ),
  );
}

class _Text extends ConsumerWidget {
  const _Text({
    required this.padding,
    required this.margin,
    required this.room,
  });

  final EdgeInsets padding;
  final double margin;

  /// What the bars above and below cover while they are shown.
  final EdgeInsets room;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final database = ref.watch(bibleProvider);
    final jumps = ref.watch(readerProvider.select((state) => state.jumps));
    final mode = ref.watch(settingsProvider.select((s) => s.readingMode));
    final controller = ref.read(readerProvider.notifier);
    final bars = BarsScope.of(context).bars;
    ref.listen(readerProvider.select((state) => state.jumps), (_, _) {
      bars.show();
    });
    // Only read when the text opens: a selected verse is where to open it.
    final ReaderState(:place, :selected) = ref.read(readerProvider);
    final start = selected?.wholeChapter == place ? selected! : place;
    return switch (database) {
      AsyncValue(:final value?) => Stack(
        children: [
          // A new key opens the text afresh at the chosen place.
          Positioned.fill(
            child: ClipRect(
              clipper: _BelowHeader(bars.shown, room.top),
              child: _BarMover(
                child: FadeIn(
                  key: ValueKey((value, jumps, mode)),
                  child: switch (mode) {
                    ReadingMode.scroll => ScrollingText(
                      database: value,
                      start: start,
                      padding: padding,
                      topEdge: () => room.top * bars.shown.value,
                      onChapterChanged: controller.arrivedAt,
                    ),
                    ReadingMode.swipe => PagedText(
                      database: value,
                      start: start,
                      padding: padding,
                      onChapterChanged: (place) {
                        bars.show();
                        controller.arrivedAt(place);
                      },
                    ),
                  },
                ),
              ),
            ),
          ),
          Positioned(
            top: 30 + room.top,
            right: margin,
            bottom: 10 + room.bottom,
            width: 28,
            child: const _Scrubber(),
          ),
        ],
      ),
      AsyncError() => _OpenError(onRetry: () => ref.invalidate(bibleProvider)),
      _ => const SizedBox.shrink(),
    };
  }
}

/// Slides the bars away while the reader scrolls on by hand, and back again.
class _BarMover extends StatefulWidget {
  const _BarMover({required this.child});

  final Widget child;

  @override
  State<_BarMover> createState() => _BarMoverState();
}

class _BarMoverState extends State<_BarMover> {
  /// False while the app moves the text itself.
  bool _byHand = false;

  bool _onScroll(ScrollNotification notification) {
    final BarsScope(:bars, :canHide) = BarsScope.of(context);
    final metrics = notification.metrics;
    // Turning a page moves sideways, and leaves the bars alone.
    if (!canHide || metrics.axis != Axis.vertical) return false;
    switch (notification) {
      case ScrollStartNotification(:final dragDetails):
        _byHand = dragDetails != null;
      // Text that bounces back at either end is not being read on.
      case ScrollUpdateNotification(:final scrollDelta?)
          when _byHand && !metrics.outOfRange:
        bars.follow(scrollDelta);
      case ScrollEndNotification():
        bars.settle();
      default:
    }
    return false;
  }

  @override
  Widget build(BuildContext context) =>
      NotificationListener(onNotification: _onScroll, child: widget.child);
}

/// Cuts off text that has scrolled up under the header. The header has no
/// background, as the glow of the green theme shines through it.
class _BelowHeader extends CustomClipper<Rect> {
  _BelowHeader(this.shown, this.height) : super(reclip: shown);

  final Animation<double> shown;
  final double height;

  @override
  Rect getClip(Size size) =>
      Rect.fromLTRB(0, height * shown.value, size.width, size.height);

  @override
  bool shouldReclip(_BelowHeader oldClipper) =>
      shown != oldClipper.shown || height != oldClipper.height;
}

class _SlidingHeader extends StatelessWidget {
  const _SlidingHeader();

  @override
  Widget build(BuildContext context) {
    final shown = BarsScope.of(context).bars.shown;
    return SlideTransition(
      position: shown.drive(
        Tween(begin: const Offset(0, -1), end: Offset.zero),
      ),
      child: FadeTransition(opacity: shown, child: const _Header()),
    );
  }
}

class _Scrubber extends ConsumerWidget {
  const _Scrubber();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final place = ref.watch(readerProvider.select((state) => state.place));
    if (place.book.chapterCount == 1) return const SizedBox.shrink();
    return ChapterScrubber(
      chapter: place.chapter,
      chapterCount: place.book.chapterCount,
      onChanged: (chapter) => ref
          .read(readerProvider.notifier)
          .goTo(Reference(place.book, chapter)),
    );
  }
}

class _SelectedVerseActions extends ConsumerWidget {
  const _SelectedVerseActions();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selected = ref.watch(
      readerProvider.select((state) => state.selected),
    );
    final background = AppColors.of(context).background;
    final scope = BarsScope.of(context);
    return AnimatedBuilder(
      animation: scope.bars.shown,
      builder: (context, child) => Transform.translate(
        offset: Offset(0, -scope.roomBelow(context)),
        child: child,
      ),
      child: AnimatedSwitcher(
        duration: Motion.of(context, Motion.quick),
        switchInCurve: Motion.curve,
        switchOutCurve: Motion.curve.flipped,
        transitionBuilder: (child, animation) => FadeTransition(
          opacity: animation,
          child: SlideTransition(
            position: animation.drive(
              Tween(begin: const Offset(0, 0.5), end: Offset.zero),
            ),
            child: child,
          ),
        ),
        // The same key for every verse: going from one to the next is no
        // reason to bring the buttons in again.
        child: selected == null
            ? const SizedBox.shrink()
            : DecoratedBox(
                key: const ValueKey('actions'),
                // Text fades out behind the buttons, not halfway through a line.
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    stops: const [0, 0.6],
                    colors: [background.withValues(alpha: 0), background],
                  ),
                ),
                child: VerseActions(verse: selected),
              ),
      ),
    );
  }
}

class _Header extends ConsumerWidget {
  const _Header();

  static const _titleSize = 22.0;

  /// The text underneath has to know this before the header is laid out.
  static double heightOf(BuildContext context) =>
      16 +
      math.max(44, MediaQuery.textScalerOf(context).scale(_titleSize) * 1.4);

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
                              size: _titleSize,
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
