import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../bible/bible_providers.dart';
import '../bible/chapter.dart';
import '../bible/reference.dart';
import '../reader/chapter_header.dart';
import '../reader/chapter_rows.dart';
import '../reader/missing_chapter.dart';
import '../theme/app_colors.dart';
import '../voices/voices_sheet.dart';
import '../widgets/app_message.dart';
import 'listen_controller.dart';
import 'listen_controls.dart';
import 'verse_stage.dart';
import 'voice_scroll.dart';

/// A chapter that is read aloud, one verse at a time or as a whole.
class ListenScreen extends ConsumerStatefulWidget {
  const ListenScreen({super.key});

  @override
  ConsumerState<ListenScreen> createState() => _ListenScreenState();
}

class _ListenScreenState extends ConsumerState<ListenScreen> {
  static const _maxWidth = 680.0;

  /// Less height than this has no room for both the text and what is under it.
  static const _lowScreen = 520.0;

  bool _wholeChapter = false;

  /// Other tabs stay alive behind the open one, with their tickers off.
  bool _shown = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final shown = TickerMode.valuesOf(context).enabled;
    if (shown && !_shown) _warmUp();
    _shown = shown;
  }

  void _warmUp() => ref.read(listenProvider.notifier).warmUp();

  void _showVoices() {
    // Two voices at once cannot be understood.
    ref.read(listenProvider.notifier).pause();
    showVoices(context);
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(listenProvider.select((s) => s.problem), (_, problem) {
      if (problem != null) appMessenger(context)(problem.message);
    });
    ref.listen(listenProvider.select((s) => (s.place, s.verse)), (_, _) {
      if (_shown) _warmUp();
    });
    final place = ref.watch(listenProvider.select((s) => s.place));
    final chapter = ref
        .watch(bibleProvider)
        .value
        ?.chapter(place.book, place.chapter);
    final controls = chapter == null || chapter.verses.isEmpty
        ? null
        : ListenControls(
            chapter: chapter,
            wholeChapter: _wholeChapter,
            onWholeChapter: () =>
                setState(() => _wholeChapter = !_wholeChapter),
            onVoices: _showVoices,
          );
    final text = chapter == null
        ? const SizedBox.shrink()
        : chapter.verses.isEmpty
        ? MissingChapter(
            place,
            database: ref.watch(bibleProvider).requireValue,
            padding: const EdgeInsets.symmetric(horizontal: 14),
          )
        : _wholeChapter
        ? _Text(key: ValueKey(place), place: place, chapter: chapter)
        : VerseStage(key: ValueKey(place), chapter: chapter);
    final header = ChapterHeader(
      place: place,
      onPlay: null,
      // The chapter only changes while nothing is read aloud.
      onChoose: ref.read(listenProvider.notifier).pause,
    );
    return _NightSky(
      child: SafeArea(
        bottom: false,
        child: LayoutBuilder(
          builder: (context, box) {
            if (box.maxHeight < _lowScreen && box.maxWidth > box.maxHeight) {
              return Row(
                children: [
                  Expanded(
                    child: Column(
                      children: [
                        header,
                        Expanded(child: text),
                      ],
                    ),
                  ),
                  if (controls != null)
                    SizedBox(
                      width: box.maxWidth * 0.45,
                      child: Center(
                        child: SingleChildScrollView(child: controls),
                      ),
                    ),
                ],
              );
            }
            return Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: _maxWidth),
                child: Column(
                  children: [
                    header,
                    Expanded(child: text),
                    // Very large text takes no more than its share.
                    if (controls != null)
                      ConstrainedBox(
                        constraints: BoxConstraints(
                          maxHeight: box.maxHeight * 0.55,
                        ),
                        child: SingleChildScrollView(child: controls),
                      ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Stars behind the text, which go out towards the controls.
class _NightSky extends StatelessWidget {
  const _NightSky({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final AppColors(:background, :isDay) = AppColors.of(context);
    // By day the screen has the light of the theme.
    if (isDay) return child;
    return Stack(
      fit: StackFit.expand,
      children: [
        Align(
          alignment: Alignment.topCenter,
          child: FractionallySizedBox(
            heightFactor: 0.62,
            widthFactor: 1,
            child: DecoratedBox(
              position: DecorationPosition.foreground,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  // Ends before the photo does, whose edge would show.
                  stops: const [0, 0.96],
                  colors: [background.withValues(alpha: 0.5), background],
                ),
              ),
              child: Image.asset(
                'assets/photos/stars.jpg',
                fit: BoxFit.cover,
                excludeFromSemantics: true,
              ),
            ),
          ),
        ),
        child,
      ],
    );
  }
}

class _Text extends ConsumerWidget {
  const _Text({required this.place, required this.chapter, super.key});

  final Reference place;
  final Chapter chapter;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rightToLeft =
        ref.watch(currentTranslationProvider).value?.rightToLeft ?? false;
    return Directionality(
      textDirection: rightToLeft ? TextDirection.rtl : TextDirection.ltr,
      child: VoiceScroll(
        verses: chapter.verses,
        line: 0.3,
        padding: 6,
        row: (position, _) =>
            _Row(place: place, chapter: chapter, position: position),
      ),
    );
  }
}

class _Row extends ConsumerWidget {
  const _Row({
    required this.place,
    required this.chapter,
    required this.position,
  });

  final Reference place;
  final Chapter chapter;
  final int position;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final number = chapter.verses[position].number;
    return ChapterVerse(
      place: place,
      chapter: chapter,
      position: position,
      steady: true,
      selected: ref.watch(listenProvider.select((s) => s.verse == number)),
      onTap: () => ref
          .read(listenProvider.notifier)
          .play(from: Reference(place.book, place.chapter, number)),
    );
  }
}
