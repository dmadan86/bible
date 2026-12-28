import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../bible/bible_providers.dart';
import '../bible/chapter.dart';
import '../bible/reference.dart';
import '../reader/chapter_header.dart';
import '../reader/chapter_rows.dart';
import '../reader/missing_chapter.dart';
import '../settings/settings.dart';
import '../theme/app_colors.dart';
import '../theme/app_type.dart';
import '../theme/motion.dart';
import '../voices/voices_sheet.dart';
import '../widgets/app_message.dart';
import '../widgets/play_sign.dart';
import 'listen_controller.dart';

/// A chapter that is read aloud. The verse being read is lit.
class ListenScreen extends ConsumerWidget {
  const ListenScreen({super.key});

  static const _maxWidth = 680.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen(listenProvider.select((s) => s.problem), (_, problem) {
      if (problem != null) appMessenger(context)(problem.message);
    });
    final place = ref.watch(listenProvider.select((s) => s.place));
    final chapter = ref
        .watch(bibleProvider)
        .value
        ?.chapter(place.book, place.chapter);
    return SafeArea(
      bottom: false,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: _maxWidth),
          child: Column(
            children: [
              ChapterHeader(
                place: place,
                onPlay: null,
                // The chapter only changes while nothing is read aloud.
                onChoose: ref.read(listenProvider.notifier).pause,
                onVoices: () {
                  // Two voices at once cannot be understood.
                  ref.read(listenProvider.notifier).pause();
                  showVoices(context);
                },
              ),
              Expanded(
                child: chapter == null
                    ? const SizedBox.shrink()
                    : chapter.verses.isEmpty
                    ? MissingChapter(
                        place,
                        database: ref.watch(bibleProvider).requireValue,
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                      )
                    : _Text(
                        key: ValueKey(place),
                        place: place,
                        chapter: chapter,
                      ),
              ),
              if (chapter != null) _AudioBar(chapter: chapter),
            ],
          ),
        ),
      ),
    );
  }
}

class _Text extends ConsumerStatefulWidget {
  const _Text({required this.place, required this.chapter, super.key});

  final Reference place;
  final Chapter chapter;

  @override
  ConsumerState<_Text> createState() => _TextState();
}

class _TextState extends ConsumerState<_Text> {
  /// The verse being read keeps this far down the screen.
  static const _line = 0.25;

  /// Row at the top when the text opens. The rows before it are built upwards.
  late int _first = _positionOf(ref.read(listenProvider).verse);
  final _rows = <int, GlobalKey>{};

  int _positionOf(int? verse) {
    if (verse == null) return 0;
    final position = widget.chapter.verses.indexWhere((v) => v.last >= verse);
    return position < 0 ? 0 : position;
  }

  void _follow(int? before, int? now) {
    final position = _positionOf(now);
    final row = _rows[position]?.currentContext;
    if (row == null) {
      // Someone who scrolled away to look around is left alone. A jump to
      // another part of the chapter opens the text there.
      if (now != null && position == _positionOf(before) + 1) return;
      setState(() {
        _first = position;
        _rows.clear();
      });
      return;
    }
    // The lit verse is taller, which counts from the next frame.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!row.mounted) return;
      Scrollable.ensureVisible(
        row,
        alignment: _line,
        duration: Motion.of(row, Motion.page),
        curve: Motion.curve,
      );
    });
  }

  Widget _row(int position) => KeyedSubtree(
    key: _rows[position] ??= GlobalKey(),
    child: _Row(
      place: widget.place,
      chapter: widget.chapter,
      position: position,
    ),
  );

  @override
  Widget build(BuildContext context) {
    ref.listen<int?>(listenProvider.select((s) => s.verse), _follow);
    const centre = ValueKey('first verse');
    final rightToLeft =
        ref.watch(currentTranslationProvider).value?.rightToLeft ?? false;
    return Directionality(
      textDirection: rightToLeft ? TextDirection.rtl : TextDirection.ltr,
      child: CustomScrollView(
        key: ValueKey(_first),
        center: centre,
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            sliver: SliverList.builder(
              itemCount: _first,
              itemBuilder: (context, i) => _row(_first - 1 - i),
            ),
          ),
          SliverPadding(
            key: centre,
            padding: const EdgeInsets.fromLTRB(6, 0, 6, 30),
            sliver: SliverList.builder(
              itemCount: widget.chapter.verses.length - _first,
              itemBuilder: (context, i) => _row(_first + i),
            ),
          ),
        ],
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
      selected: ref.watch(listenProvider.select((s) => s.verse == number)),
      onTap: () => ref
          .read(listenProvider.notifier)
          .play(from: Reference(place.book, place.chapter, number)),
    );
  }
}

/// Copied from the audio player in `B-Tablet.dc.html`.
class _AudioBar extends ConsumerWidget {
  const _AudioBar({required this.chapter});

  final Chapter chapter;

  /// How much of the chapter lies before [verse], by its length in letters.
  double _done(int? verse) {
    if (verse == null) return 0;
    var before = 0;
    var all = 0;
    for (final v in chapter.verses) {
      if (v.number < verse) before += v.text.length;
      all += v.text.length;
    }
    return all == 0 ? 0 : before / all;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = AppColors.of(context);
    final ListenState(:place, :verse, :playing) = ref.watch(listenProvider);
    final speed = ref.watch(settingsProvider.select((s) => s.listenSpeed));
    final controller = ref.read(listenProvider.notifier);
    final speedText = '${speed.toString().replaceFirst(RegExp(r'\.0$'), '')}×';
    void toggle() => playing ? controller.pause() : controller.play();
    return Container(
      margin: const EdgeInsets.fromLTRB(14, 6, 14, 10),
      padding: const EdgeInsets.fromLTRB(6, 6, 14, 6),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(28),
      ),
      child: Row(
        spacing: 14,
        children: [
          Semantics(
            button: true,
            label: playing ? 'Pause' : 'Play ${place.title}',
            excludeSemantics: true,
            onTap: toggle,
            child: Material(
              color: colors.accent,
              shape: const CircleBorder(),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: toggle,
                child: SizedBox.square(
                  dimension: 48,
                  child: Center(
                    child: PlaySign(color: colors.onAccent, playing: playing),
                  ),
                ),
              ),
            ),
          ),
          // Very large text shrinks, so that the line beside it keeps its room.
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 110),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                verse == null ? 'Follow along' : 'Verse $verse',
                style: AppType.sans(
                  size: 13.5,
                  weight: FontWeight.w500,
                  color: colors.text,
                ),
              ),
            ),
          ),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(2),
              child: Container(
                height: 3,
                color: colors.track,
                child: AnimatedFractionallySizedBox(
                  duration: Motion.of(context, Motion.page),
                  curve: Motion.curve,
                  alignment: Alignment.centerLeft,
                  widthFactor: _done(verse),
                  child: ColoredBox(color: colors.accent),
                ),
              ),
            ),
          ),
          Semantics(
            button: true,
            label: 'Speed $speedText',
            excludeSemantics: true,
            onTap: controller.changeSpeed,
            child: InkWell(
              borderRadius: BorderRadius.circular(22),
              onTap: controller.changeSpeed,
              child: SizedBox(
                width: 52,
                height: 48,
                child: Center(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      speedText,
                      style: AppType.sans(
                        size: 14,
                        weight: FontWeight.w600,
                        color: colors.text,
                      ),
                    ),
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
