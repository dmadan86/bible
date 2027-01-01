import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../bible/chapter.dart';
import '../theme/motion.dart';
import 'listen_controller.dart';

/// The verses of a chapter, which move up along with the voice.
///
/// The words being spoken stay at one [line] of the screen. Where a verse ends
/// the next one begins, so the text is already in place when the voice goes on
/// to it, and never has to hurry. For this the rows must keep their height.
class VoiceScroll extends ConsumerStatefulWidget {
  const VoiceScroll({
    required this.verses,
    required this.row,
    required this.line,
    this.padding = 0,
    super.key,
  });

  final List<Verse> verses;

  /// Builds the verse at a position. The second number is the position of the
  /// one that is read now.
  final Widget Function(int position, int now) row;

  /// How far down the screen the spoken words are, from 0 to 1.
  final double line;

  /// At both sides of the text.
  final double padding;

  @override
  ConsumerState<VoiceScroll> createState() => _VoiceScrollState();
}

class _VoiceScrollState extends ConsumerState<VoiceScroll>
    with SingleTickerProviderStateMixin {
  /// How eagerly the text goes after the voice. Words come in small steps,
  /// which this turns into one even movement.
  static const _pull = 3.2;

  /// Whoever moves the text looks at something else for a while.
  static const _patience = Duration(seconds: 3);

  final _scroll = ScrollController(keepScrollOffset: false);
  final _rows = <int, GlobalKey>{};
  late final Ticker _ticker = createTicker(_move);
  Duration _before = Duration.zero;

  /// In pixels a second. It carries over from one verse to the next.
  double _speed = 0;

  late int _now = _positionOf(ref.read(listenProvider).verse);

  /// Row on the line when the text opens. Those before it are built upwards.
  late int _first = _now;

  bool _held = false;
  Timer? _release;

  int _positionOf(int? number) => number == null
      ? 0
      : math.max(0, widget.verses.indexWhere((v) => v.last >= number));

  @override
  void dispose() {
    _release?.cancel();
    _ticker.dispose();
    _scroll.dispose();
    super.dispose();
  }

  /// Where the text has to be for the spoken words to be on the line.
  double? get _target {
    final row = _rows[_now]?.currentContext?.findRenderObject() as RenderBox?;
    if (row == null || !row.hasSize || !_scroll.hasClients) return null;
    final position = _scroll.position;
    final view = context.findRenderObject()! as RenderBox;
    final top = row.localToGlobal(Offset.zero, ancestor: view).dy;
    final spoken = row.size.height * ref.read(spokenPartProvider);
    return (position.pixels + top + spoken - view.size.height * widget.line)
        .clamp(position.minScrollExtent, position.maxScrollExtent);
  }

  void _goTo(int? number) {
    final next = _positionOf(number);
    if (next == _now) return;
    final follows = next == _now + 1;
    final there = _rows[next]?.currentContext != null;
    setState(() {
      _now = next;
      // Too far off to go to, unless the reader has just moved away from it.
      if (!there && !follows) {
        _first = next;
        _rows.clear();
      }
    });
    if (!follows) _letGo();
    _follow(newVerse: true);
  }

  void _follow({bool newVerse = false}) {
    if (_held || _ticker.isActive) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final target = mounted ? _target : null;
        if (target == null) return;
        final off = (target - _scroll.position.pixels).abs();
        final room = _scroll.position.viewportDimension * 0.3;
        if (newVerse || off > room) _scroll.jumpTo(target);
      });
      return;
    }
    _before = Duration.zero;
    _speed = 0;
    _ticker.start();
  }

  /// Like a weight on a spring that never swings past its goal.
  void _move(Duration elapsed) {
    final target = _target;
    if (target == null) {
      // Built with this frame, perhaps.
      if (elapsed > const Duration(milliseconds: 100)) _ticker.stop();
      return;
    }
    // After a frame that took long the text goes on from where it is.
    final time = math.min(
      (elapsed - _before).inMicroseconds / Duration.microsecondsPerSecond,
      1 / 30,
    );
    _before = elapsed;
    final away = _scroll.position.pixels - target;
    final change = (_speed + _pull * away) * time;
    final fade = math.exp(-_pull * time);
    _speed = (_speed - _pull * change) * fade;
    final left = (away + change) * fade;
    if (left.abs() < 0.2 && _speed.abs() < 1) {
      _scroll.jumpTo(target);
      _ticker.stop();
    } else {
      _scroll.jumpTo(target + left);
    }
  }

  bool _touched(ScrollNotification notification) {
    if (notification is UserScrollNotification &&
        notification.direction != ScrollDirection.idle) {
      _held = true;
      _release?.cancel();
      _ticker.stop();
    } else if (notification is ScrollEndNotification && _held) {
      _release?.cancel();
      _release = Timer(_patience, () {
        _letGo();
        if (ref.read(listenProvider).playing) _follow();
      });
    }
    return false;
  }

  void _letGo() {
    _release?.cancel();
    _held = false;
  }

  Widget _row(int position) => KeyedSubtree(
    key: _rows[position] ??= GlobalKey(),
    child: widget.row(position, _now),
  );

  @override
  Widget build(BuildContext context) {
    ref
      ..listen(spokenPartProvider, (_, _) => _follow())
      ..listen(
        listenProvider.select((s) => s.verse),
        (_, number) => _goTo(number),
      );
    const centre = ValueKey('first verse');
    return NotificationListener<ScrollNotification>(
      onNotification: _touched,
      child: LayoutBuilder(
        builder: (context, box) => FadeIn(
          key: ValueKey(_first),
          child: CustomScrollView(
            controller: _scroll,
            center: centre,
            anchor: widget.line,
            slivers: [
              SliverPadding(
                padding: EdgeInsets.symmetric(horizontal: widget.padding),
                sliver: SliverList.builder(
                  itemCount: _first,
                  itemBuilder: (context, i) => _row(_first - 1 - i),
                ),
              ),
              SliverPadding(
                key: centre,
                // The last words can come up to the line too.
                padding: EdgeInsets.fromLTRB(
                  widget.padding,
                  0,
                  widget.padding,
                  box.maxHeight * (1 - widget.line),
                ),
                sliver: SliverList.builder(
                  itemCount: widget.verses.length - _first,
                  itemBuilder: (context, i) => _row(_first + i),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
