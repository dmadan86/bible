import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../bible/chapter.dart';
import '../settings/settings.dart';
import '../theme/app_colors.dart';
import '../theme/app_type.dart';
import '../voices/voice_pack.dart';
import '../voices/voices.dart';
import '../widgets/app_sheet.dart';
import '../widgets/play_sign.dart';
import '../widgets/sheet_parts.dart';
import '../widgets/stroke_icon.dart';
import 'listen_controller.dart';

/// Everything under the text of the Listen screen.
class ListenControls extends ConsumerWidget {
  const ListenControls({
    required this.chapter,
    required this.wholeChapter,
    required this.onWholeChapter,
    required this.onVoices,
    super.key,
  });

  final Chapter chapter;

  /// Whether the text is the whole chapter, and not one verse at a time.
  final bool wholeChapter;
  final VoidCallback onWholeChapter;
  final VoidCallback onVoices;

  /// Letters that a voice says in a second at normal speed, about.
  static const _lettersASecond = 14;

  @visibleForTesting
  static String timeLeft(double letters, double speed) {
    final minutes = letters / _lettersASecond / speed / 60;
    return minutes < 0.75
        ? 'Under a minute left'
        : 'About ${minutes.round()} '
              'min left';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = AppColors.of(context);
    final ListenState(:place, :verse, :playing, :waiting) = ref.watch(
      listenProvider,
    );
    final speed = ref.watch(settingsProvider.select((s) => s.listenSpeed));
    final sleeps = ref.watch(sleepTimerProvider) != null;
    final controller = ref.read(listenProvider.notifier);
    final speedText = '${speed.toString().replaceFirst(RegExp(r'\.0$'), '')}×';
    final verses = chapter.verses;
    final now = verse == null
        ? 0
        : math.max(0, verses.indexWhere((v) => v.last >= verse));
    final letters = [for (final v in verses) v.text.length];
    void toggle() => playing ? controller.pause() : controller.play();
    final voice = _voiceName(ref);

    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 4, 24, 8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _VerseBar(
            letters: letters,
            now: now,
            name: (i) => 'Verse ${verses[i].number} of ${verses.last.last}',
            speed: speed,
            onChoose: (i) => controller.goTo(verses[i].number),
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _Control(
                label: 'Speed $speedText',
                onTap: controller.changeSpeed,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    speedText,
                    style: AppType.sans(
                      size: 17,
                      weight: FontWeight.w600,
                      color: colors.text,
                    ),
                  ),
                ),
              ),
              _Control(
                label: 'Verse before',
                onTap: now == 0 ? null : () => controller.step(-1),
                child: StrokeIcon(
                  StrokeIcon.previous,
                  color: now == 0 ? colors.track : colors.text,
                  size: 28,
                ),
              ),
              Semantics(
                button: true,
                label: playing ? 'Pause' : 'Play ${place.title}',
                value: waiting ? 'Getting the voice ready' : null,
                excludeSemantics: true,
                onTap: toggle,
                child: Material(
                  color: colors.accent,
                  shape: const CircleBorder(),
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: toggle,
                    child: SizedBox.square(
                      dimension: 72,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          Center(
                            child: PlaySign(
                              color: colors.onAccent,
                              playing: playing,
                              size: 28,
                            ),
                          ),
                          if (waiting) _WaitingRing(color: colors.onAccent),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              _Control(
                label: 'Next verse',
                onTap: now == verses.length - 1
                    ? null
                    : () => controller.step(1),
                child: StrokeIcon(
                  StrokeIcon.next,
                  color: now == verses.length - 1 ? colors.track : colors.text,
                  size: 28,
                ),
              ),
              _Control(
                label: sleeps ? 'Sleep timer, on' : 'Sleep timer',
                onTap: () =>
                    showAppSheet(context, builder: (_) => const _SleepSheet()),
                child: StrokeIcon(
                  StrokeIcon.moon,
                  color: sleeps ? colors.accent : colors.text,
                  size: 24,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            spacing: 12,
            children: [
              Expanded(
                child: _TextButton(
                  icon: StrokeIcon.voice,
                  text: voice,
                  label: 'Voices',
                  value: voice,
                  onTap: onVoices,
                ),
              ),
              Expanded(
                child: _TextButton(
                  icon: wholeChapter ? StrokeIcon.verse : StrokeIcon.book,
                  text: wholeChapter ? 'One verse' : 'Full chapter',
                  atEnd: true,
                  onTap: onWholeChapter,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// The voice that will be heard, which is that of the device until another
  /// has been downloaded.
  static String _voiceName(WidgetRef ref) {
    final choice = VoiceChoice.parse(
      ref.watch(settingsProvider.select((s) => s.voice)),
    );
    final ready = ref.watch(
      voicesProvider.select(
        (s) => s.value?.ready.contains(choice?.pack) ?? false,
      ),
    );
    return choice == null || !ready ? 'Device voice' : choice.voice.name;
  }
}

/// Turns while the voice is not heard yet. Shows only when that takes a while.
class _WaitingRing extends StatelessWidget {
  const _WaitingRing({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: 1),
    duration: const Duration(milliseconds: 600),
    curve: const Interval(0.5, 1),
    builder: (context, shown, child) => Opacity(opacity: shown, child: child),
    child: Padding(
      padding: const EdgeInsets.all(5),
      child: CircularProgressIndicator(strokeWidth: 3, color: color),
    ),
  );
}

/// One piece for each verse, as wide as the verse is long. A tap goes there,
/// and so does the end of a drag.
class _VerseBar extends StatefulWidget {
  const _VerseBar({
    required this.letters,
    required this.now,
    required this.name,
    required this.speed,
    required this.onChoose,
  });

  final List<int> letters;
  final int now;
  final String Function(int) name;
  final double speed;
  final ValueChanged<int> onChoose;

  @override
  State<_VerseBar> createState() => _VerseBarState();
}

class _VerseBarState extends State<_VerseBar> {
  /// The verse under a finger that is dragging.
  int? _dragged;

  void _endDrag() {
    final dragged = _dragged;
    if (dragged == null) return;
    setState(() => _dragged = null);
    widget.onChoose(dragged);
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final _VerseBar(:letters, :now, :name, :speed, :onChoose) = widget;
    final last = letters.length - 1;
    final shown = _dragged ?? now;
    final left = letters.skip(shown).fold(0.0, (sum, n) => sum + n);
    final small = AppType.sans(size: 14, height: 1.3, color: colors.textMuted);
    int verseAt(Offset at, double width) =>
        _VerseBarPainter.verseAt((at.dx / width).clamp(0, 1), letters);
    final bar = Semantics(
      container: true,
      slider: true,
      label: 'Place in the chapter',
      value: name(now),
      increasedValue: name(math.min(now + 1, last)),
      decreasedValue: name(math.max(now - 1, 0)),
      onIncrease: () => onChoose(math.min(now + 1, last)),
      onDecrease: () => onChoose(math.max(now - 1, 0)),
      child: LayoutBuilder(
        builder: (context, box) => GestureDetector(
          excludeFromSemantics: true,
          behavior: HitTestBehavior.opaque,
          onTapUp: (details) =>
              onChoose(verseAt(details.localPosition, box.maxWidth)),
          onHorizontalDragUpdate: (details) => setState(() {
            _dragged = verseAt(details.localPosition, box.maxWidth);
          }),
          onHorizontalDragEnd: (_) => _endDrag(),
          onHorizontalDragCancel: () => setState(() => _dragged = null),
          child: SizedBox(
            width: double.infinity,
            height: 48,
            // Moves with every word, and nothing around it does.
            child: RepaintBoundary(
              child: Consumer(
                builder: (context, ref, _) => CustomPaint(
                  painter: _VerseBarPainter(
                    letters: letters,
                    now: shown,
                    part: _dragged == null ? ref.watch(spokenPartProvider) : 1,
                    color: colors.accent,
                    track: colors.track,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    return Column(
      children: [
        bar,
        Row(
          spacing: 12,
          children: [
            Expanded(child: Text(name(shown), style: small)),
            Expanded(
              child: Text(
                ListenControls.timeLeft(left, speed),
                textAlign: TextAlign.end,
                style: small,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _VerseBarPainter extends CustomPainter {
  const _VerseBarPainter({
    required this.letters,
    required this.now,
    required this.part,
    required this.color,
    required this.track,
  });

  final List<int> letters;
  final int now;
  final double part;
  final Color color;
  final Color track;

  static int verseAt(double part, List<int> letters) {
    var left = part * letters.fold(0, (sum, n) => sum + n);
    for (final (i, length) in letters.indexed) {
      if (left < length) return i;
      left -= length;
    }
    return letters.length - 1;
  }

  @override
  void paint(Canvas canvas, Size size) {
    const height = 8.0;
    final all = letters.fold(0, (sum, n) => sum + n);
    if (all == 0) return;
    // Long chapters have no room for gaps.
    final gap = size.width / letters.length < 9 ? 0.0 : 4.0;
    final top = (size.height - height) / 2;
    final bar = Offset(0, top) & Size(size.width, height);
    canvas
      ..save()
      ..clipRRect(RRect.fromRectAndRadius(bar, const Radius.circular(4)));
    var from = 0.0;
    for (final (i, length) in letters.indexed) {
      final whole = size.width * length / all;
      final width = math.max(1.0, whole - (i == letters.length - 1 ? 0 : gap));
      final box = Rect.fromLTWH(from, top, width, height);
      final shape = RRect.fromRectAndRadius(
        box,
        Radius.circular(gap == 0 ? 0 : 4),
      );
      canvas.drawRRect(shape, Paint()..color = i < now ? color : track);
      if (i == now) {
        canvas
          ..save()
          ..clipRRect(shape)
          ..drawRect(
            Rect.fromLTWH(from, top, width * part, height),
            Paint()..color = color,
          )
          ..restore();
      }
      from += whole;
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_VerseBarPainter old) =>
      old.now != now ||
      old.part != part ||
      old.color != color ||
      old.track != track ||
      old.letters.length != letters.length;
}

class _Control extends StatelessWidget {
  const _Control({
    required this.label,
    required this.onTap,
    required this.child,
  });

  final String label;
  final VoidCallback? onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    button: true,
    enabled: onTap != null,
    label: label,
    excludeSemantics: true,
    onTap: onTap,
    child: InkResponse(
      onTap: onTap,
      radius: 26,
      child: SizedBox.square(dimension: 48, child: Center(child: child)),
    ),
  );
}

class _TextButton extends StatelessWidget {
  const _TextButton({
    required this.icon,
    required this.text,
    required this.onTap,
    this.label,
    this.value,
    this.atEnd = false,
  });

  final String icon;
  final String text;
  final String? label;
  final String? value;
  final VoidCallback onTap;
  final bool atEnd;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Align(
      alignment: atEnd
          ? AlignmentDirectional.centerEnd
          : AlignmentDirectional.centerStart,
      child: Semantics(
        container: true,
        button: true,
        label: label ?? text,
        value: value,
        excludeSemantics: true,
        onTap: onTap,
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 8,
              children: [
                StrokeIcon(icon, color: colors.text, size: 20),
                Flexible(
                  child: Text(
                    text,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppType.sans(
                      size: 15,
                      weight: FontWeight.w500,
                      color: colors.text,
                    ),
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

class _SleepSheet extends ConsumerWidget {
  const _SleepSheet();

  static String _name(Duration? time) => switch (time?.inMinutes) {
    null => 'At the end of this chapter',
    60 => 'After 1 hour',
    final minutes => 'After $minutes minutes',
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = AppColors.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: [
          const SheetTitle('Stop reading'),
          Text(
            'With a time, it goes on to the next chapters and stops after a '
            'whole verse. Keep the app open while you listen.',
            style: AppType.sans(size: 14, height: 1.4, color: colors.textMuted),
          ),
          const SizedBox(height: 4),
          for (final time in SleepTimer.choices)
            SheetButton(
              label: _name(time),
              onTap: () {
                ref.read(sleepTimerProvider.notifier).set(time);
                Navigator.of(context).pop();
              },
            ),
        ],
      ),
    );
  }
}
