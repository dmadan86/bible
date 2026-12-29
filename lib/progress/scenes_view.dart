import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../bible/book.dart';
import '../bible/reference.dart';
import '../theme/app_colors.dart';
import '../theme/app_type.dart';
import '../theme/motion.dart';
import '../theme/system_bars.dart';
import '../widgets/round_button.dart';
import '../widgets/stroke_icon.dart';
import 'book_scenes.dart';
import 'chapter_read.dart';
import 'chapter_square.dart';
import 'progress.dart';
import 'scene_picture.dart';

/// A book as a row of pictures that light up as its chapters are read.
class ScenesView extends ConsumerStatefulWidget {
  const ScenesView({
    required this.book,
    required this.scenes,
    required this.onBack,
    required this.onRead,
    required this.onListen,
    super.key,
  });

  final Book book;
  final BookScenes scenes;
  final VoidCallback onBack;
  final ValueChanged<Reference> onRead;
  final ValueChanged<Reference> onListen;

  @override
  ConsumerState<ScenesView> createState() => _ScenesViewState();
}

class _ScenesViewState extends ConsumerState<ScenesView> {
  /// The scene that shows its chapters. Until one is tapped, the scene of the
  /// next chapter does.
  Scene? _open;
  bool _chosen = false;

  @override
  Widget build(BuildContext context) {
    final onPicture = ScenePicture.colorsOf(context);
    final read = ref.watch(chaptersReadProvider);
    final book = widget.book;
    final progress = Progress.of([book], read);
    final next = nextChapter(book, read);
    final place = Reference(book, next);
    final scenes = widget.scenes.scenes;
    final open = _chosen
        ? _open
        : scenes.firstWhere((scene) => next <= scene.last);
    final begun = progress.part > 0;
    return ListView(
      padding: EdgeInsets.only(
        bottom: 20 + MediaQuery.paddingOf(context).bottom,
      ),
      children: [
        _Picture(
          name: widget.scenes.picture,
          lit: 1,
          height: 350,
          top: Padding(
            padding: EdgeInsets.fromLTRB(
              12,
              10 + MediaQuery.paddingOf(context).top,
              12,
              0,
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                RoundButton(
                  label: 'Back',
                  shapes: StrokeIcon.back,
                  onTap: widget.onBack,
                ),
                RoundButton(
                  label: 'Listen to ${place.title}',
                  shapes: StrokeIcon.listen,
                  onTap: () => widget.onListen(place),
                ),
              ],
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                container: true,
                header: true,
                child: Text(
                  book.title,
                  style: AppType.serif(
                    size: 50,
                    weight: FontWeight.w500,
                    height: 1.1,
                    letterSpacing: -0.6,
                    color: onPicture.text,
                  ),
                ),
              ),
              Text(
                begun
                    ? '${progress.inChapters} chapters read'
                    : 'Scenes that grow brighter as you read',
                style: AppType.sans(
                  size: 14,
                  height: 1.4,
                  color: onPicture.textDim,
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
          child: _MainButton(
            label: progress.whole == progress.chapters
                ? 'Read again'
                : '${begun ? 'Continue' : 'Start'} chapter $next',
            onTap: () => widget.onRead(place),
          ),
        ),
        for (final scene in scenes)
          _SceneTile(
            book: book,
            scene: scene,
            read: read,
            next: next,
            open: scene == open,
            onToggle: () => setState(() {
              _open = scene == open ? null : scene;
              _chosen = true;
            }),
            onChapter: (chapter) => widget.onRead(Reference(book, chapter)),
          ),
      ],
    );
  }
}

/// The first chapter after the last one that was begun, or that one while it
/// is not finished. Then what was skipped, and then the start.
int nextChapter(Book book, Map<Reference, ChapterRead> read) {
  ChapterRead? of(int chapter) => read[Reference(book, chapter)];
  final count = book.chapterCount;
  var last = count;
  while (last > 1 && of(last) == null) {
    last--;
  }
  for (var i = 0; i < count; i++) {
    final chapter = (last - 1 + i) % count + 1;
    if (!(of(chapter)?.isWhole ?? false)) return chapter;
  }
  return 1;
}

class _SceneTile extends StatelessWidget {
  const _SceneTile({
    required this.book,
    required this.scene,
    required this.read,
    required this.next,
    required this.open,
    required this.onToggle,
    required this.onChapter,
  });

  final Book book;
  final Scene scene;
  final Map<Reference, ChapterRead> read;
  final int next;
  final bool open;
  final VoidCallback onToggle;
  final ValueChanged<int> onChapter;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final onPicture = ScenePicture.colorsOf(context);
    final chapters = [
      for (var i = scene.first; i <= scene.last; i++) read[Reference(book, i)],
    ];
    final whole = chapters.where((c) => c?.isWhole ?? false).length;
    final lit =
        chapters.fold(0.0, (sum, c) => sum + (c?.part ?? 0)) /
        scene.chapterCount;
    final place = 'Chapters ${scene.first} to ${scene.last}';
    final state = whole == scene.chapterCount
        ? 'Read'
        : whole > 0
        ? '$whole of ${scene.chapterCount} read'
        : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          container: true,
          button: true,
          expanded: open,
          label: [scene.title, place, ?state].join(', '),
          excludeSemantics: true,
          onTap: onToggle,
          child: InkWell(
            onTap: onToggle,
            child: _Picture(
              name: scene.picture,
              lit: lit,
              height: open ? 215 : 170,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    scene.title,
                    style: AppType.serif(
                      size: 23,
                      weight: FontWeight.w500,
                      height: 1.25,
                      color: onPicture.text,
                    ),
                  ),
                  Text(
                    [place, ?state].join(' · '),
                    style: AppType.sans(
                      size: 14,
                      height: 1.4,
                      color: onPicture.textDim,
                    ),
                  ),
                  const SizedBox(height: 8),
                  _ReadLine(part: lit, color: colors.cloth),
                ],
              ),
            ),
          ),
        ),
        AnimatedSize(
          duration: Motion.of(context, Motion.page),
          curve: Motion.curve,
          alignment: Alignment.topCenter,
          child: !open
              ? const SizedBox(width: double.infinity)
              : Padding(
                  padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final (i, chapter) in chapters.indexed)
                        ChapterSquare(
                          chapter: scene.first + i,
                          read: chapter,
                          color: colors.ink(scene.color),
                          round: true,
                          next: scene.first + i == next,
                          onTap: () => onChapter(scene.first + i),
                        ),
                    ],
                  ),
                ),
        ),
      ],
    );
  }
}

/// How much of a scene is read.
class _ReadLine extends StatelessWidget {
  const _ReadLine({required this.part, required this.color});

  /// From 0 to 1.
  final double part;
  final Color color;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(1.5),
    child: ColoredBox(
      color: const Color(0x40FFFFFF),
      child: SizedBox(
        height: 3,
        width: double.infinity,
        child: AnimatedFractionallySizedBox(
          duration: Motion.of(context, const Duration(milliseconds: 700)),
          curve: Motion.curve,
          alignment: AlignmentDirectional.centerStart,
          widthFactor: part,
          child: ColoredBox(color: color),
        ),
      ),
    ),
  );
}

/// A picture as wide as the page, with words at its foot. It grows when large
/// text needs the room, and on wider pages.
class _Picture extends StatelessWidget {
  const _Picture({
    required this.name,
    required this.lit,
    required this.height,
    required this.child,
    this.top,
  });

  final String name;
  final double lit;

  /// On a page 390 wide.
  final double height;
  final Widget child;
  final Widget? top;

  @override
  Widget build(BuildContext context) {
    final colors = ScenePicture.colorsOf(context);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: systemBars(colors),
      child: Theme(
        data: Theme.of(context).copyWith(extensions: [colors]),
        child: LayoutBuilder(builder: _build),
      ),
    );
  }

  Widget _build(BuildContext context, BoxConstraints box) => AnimatedSize(
    duration: Motion.of(context, Motion.page),
    curve: Motion.curve,
    child: Stack(
      children: [
        Positioned.fill(child: ScenePicture(name, lit: lit)),
        ConstrainedBox(
          constraints: BoxConstraints(
            minWidth: box.maxWidth,
            minHeight: height * math.max(1, box.maxWidth / 390 * 0.8),
          ),
          child: IntrinsicHeight(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                top ?? const SizedBox(height: 60),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 14),
                  child: child,
                ),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}

class _MainButton extends StatelessWidget {
  const _MainButton({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Semantics(
      button: true,
      child: Material(
        color: colors.accent,
        borderRadius: BorderRadius.circular(26),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: 52),
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            alignment: Alignment.center,
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: AppType.sans(
                size: 16,
                weight: FontWeight.w600,
                color: colors.onAccent,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
