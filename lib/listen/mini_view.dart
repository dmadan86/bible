import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../bible/bible_providers.dart';
import '../device/mini_player.dart';
import '../theme/app_colors.dart';
import '../theme/app_type.dart';
import 'listen_controller.dart';
import 'verse_stage.dart';

/// Whether the app is in the small window of the [MiniPlayer], which it keeps
/// informed.
class MiniMode extends Notifier<bool> {
  @override
  bool build() {
    final player = ref.watch(miniPlayerProvider);
    final small = player.small.listen((small) => state = small);
    final taps = player.taps.listen((button) {
      final controller = ref.read(listenProvider.notifier);
      switch (button) {
        case MiniButton.previous:
          controller.step(-1);
        case MiniButton.next:
          controller.step(1);
        case MiniButton.close:
          controller.pause();
        case MiniButton.toggle:
          ref.read(listenProvider).playing
              ? controller.pause()
              : controller.play();
      }
    });
    ref
      ..onDispose(small.cancel)
      ..onDispose(taps.cancel)
      ..listen(
        listenProvider.select((s) => s.playing),
        (_, playing) => player.setPlaying(playing: playing).ignore(),
      );
    return false;
  }
}

final miniModeProvider = NotifierProvider<MiniMode, bool>(MiniMode.new);

/// Shows [MiniView] instead of the app while that is in the small window. The
/// app keeps the size it had, and with it the place it was at.
class MiniSwitch extends ConsumerStatefulWidget {
  const MiniSwitch({required this.child, super.key});

  final Widget child;

  @override
  ConsumerState<MiniSwitch> createState() => _MiniSwitchState();
}

class _MiniSwitchState extends ConsumerState<MiniSwitch> {
  /// The window shrinks a little before, and grows a little after, the system
  /// says so. No phone is this small.
  static const _tooSmall = 250.0;

  MediaQueryData? _full;

  @override
  Widget build(BuildContext context) {
    final small = ref.watch(miniModeProvider);
    final media = MediaQuery.of(context);
    if (_full == null || !small && media.size.shortestSide >= _tooSmall) {
      _full = media;
    }
    final full = _full!;
    return Stack(
      fit: StackFit.expand,
      children: [
        Offstage(
          offstage: small,
          child: TickerMode(
            enabled: !small,
            child: OverflowBox(
              alignment: Alignment.topLeft,
              minWidth: full.size.width,
              maxWidth: full.size.width,
              minHeight: full.size.height,
              maxHeight: full.size.height,
              child: MediaQuery(data: full, child: widget.child),
            ),
          ),
        ),
        if (small) const MiniView(),
      ],
    );
  }
}

/// The verse that is read aloud, as large as a small window allows.
class MiniView extends ConsumerWidget {
  const MiniView({super.key});

  static const _smallest = 11.0;
  static const _largest = 24.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = AppColors.of(context);
    final (place, number) = ref.watch(
      listenProvider.select((s) => (s.place, s.verse)),
    );
    final verse = ref
        .watch(bibleProvider)
        .value
        ?.chapter(place.book, place.chapter)
        .verses
        .where((v) => v.last >= (number ?? 1))
        .firstOrNull;
    final rightToLeft =
        ref.watch(currentTranslationProvider).value?.rightToLeft ?? false;
    final direction = rightToLeft ? TextDirection.rtl : TextDirection.ltr;
    TextStyle style(double size) => AppType.serif(
      size: size,
      weight: FontWeight.w500,
      height: 1.25,
      color: colors.text,
    );

    // The size of the window is what sets the size of the text.
    return MediaQuery.withNoTextScaling(
      child: Material(
        color: colors.background,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: verse == null
                    ? const SizedBox.shrink()
                    : LayoutBuilder(
                        builder: (context, box) {
                          final text = VerseStage.shown(verse);
                          final size = _sizeFor(text, box, direction, style);
                          return _Follow(
                            child: Directionality(
                              textDirection: direction,
                              child: SpokenText(
                                text: text,
                                style: style(size),
                                lit: colors.accent,
                              ),
                            ),
                          );
                        },
                      ),
              ),
              const SizedBox(height: 4),
              Text(
                number == null ? place.title : '${place.title}:$number',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppType.sans(size: 11, color: colors.textMuted),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static double _sizeFor(
    String text,
    BoxConstraints box,
    TextDirection direction,
    TextStyle Function(double) style,
  ) {
    for (var size = _largest; size > _smallest; size--) {
      final painter = TextPainter(
        text: TextSpan(text: text, style: style(size)),
        textDirection: direction,
      )..layout(maxWidth: box.maxWidth);
      final fits = painter.height <= box.maxHeight;
      painter.dispose();
      if (fits) return size;
    }
    return _smallest;
  }
}

/// Moves a text that is too long for the window along with the voice.
class _Follow extends ConsumerWidget {
  const _Follow({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final part = ref.watch(spokenPartProvider);
    return ClipRect(
      child: LayoutBuilder(
        // Voices tell how far they are some 12 times a second, which would
        // look like steps.
        builder: (context, box) => TweenAnimationBuilder(
          tween: Tween(end: part),
          duration: const Duration(milliseconds: 100),
          builder: (context, part, child) => OverflowBox(
            alignment: Alignment(0, part * 2 - 1),
            minWidth: box.maxWidth,
            maxHeight: double.infinity,
            child: child,
          ),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: box.maxHeight),
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              heightFactor: 1,
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}
