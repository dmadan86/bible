import 'dart:async';

import 'package:flutter/widgets.dart';

import '../bible/reference.dart';

/// Tells which verses stayed on the screen long enough to be read. Text that
/// only flies past does not count.
class SeenVerses extends StatefulWidget {
  const SeenVerses({
    required this.covered,
    required this.onSeen,
    required this.child,
    super.key,
  });

  /// How long a verse has to stay.
  static const dwell = Duration(seconds: 3);
  static const _step = Duration(seconds: 1);

  /// The parts at the edges where bars lie over the text.
  final EdgeInsets covered;
  final void Function(Reference chapter, Set<int> verses, int count) onSeen;
  final Widget child;

  @override
  State<SeenVerses> createState() => _SeenVersesState();
}

class _SeenVersesState extends State<SeenVerses> {
  final _rows = <_SeenVerseState>{};

  /// How many looks in a row found a verse on the screen.
  final _looks = <Reference, int>{};
  Timer? _timer;
  bool _inFront = true;
  late final _lifecycle = AppLifecycleListener(
    onResume: _wake,
    onInactive: _rest,
  );

  @override
  void initState() {
    super.initState();
    _lifecycle;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Tabs that are not in front stay alive with their animations off.
    _inFront = TickerMode.valuesOf(context).enabled;
    _inFront ? _wake() : _rest();
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _timer?.cancel();
    super.dispose();
  }

  void _wake() {
    if (_inFront) _timer ??= Timer.periodic(SeenVerses._step, (_) => _look());
  }

  void _rest() {
    _timer?.cancel();
    _timer = null;
    _looks.clear();
  }

  void _look() {
    final screen = context.findRenderObject();
    if (screen is! RenderBox || !screen.hasSize) return;
    final view = widget.covered.deflateRect(Offset.zero & screen.size);
    final needed = SeenVerses.dwell.inSeconds ~/ SeenVerses._step.inSeconds;
    final seen = <Reference, (Set<int>, int)>{};
    final visible = <Reference>{};
    var waiting = false;
    for (final row in _rows) {
      final box = row.context.findRenderObject();
      if (box is! RenderBox || !box.attached || !box.hasSize) continue;
      final area = box.localToGlobal(Offset.zero, ancestor: screen) & box.size;
      final shown = area.intersect(view);
      // Most of a verse, or a screen full of one that is longer than that.
      final enough = area.height * 0.6 < view.height
          ? area.height * 0.6
          : view.height * 0.6;
      if (shown.width < area.width / 2 || shown.height < enough) continue;
      final SeenVerse(:verse, :count) = row.widget;
      visible.add(verse);
      final looks = _looks[verse] = (_looks[verse] ?? 0) + 1;
      if (looks < needed) waiting = true;
      if (looks == needed) {
        (seen[verse.wholeChapter] ??= ({}, count)).$1.add(verse.verse!);
      }
    }
    _looks.removeWhere((verse, _) => !visible.contains(verse));
    for (final MapEntry(key: chapter, value: (verses, count)) in seen.entries) {
      widget.onSeen(chapter, verses, count);
    }
    // Nothing more can happen until the text moves.
    if (!waiting) {
      _timer?.cancel();
      _timer = null;
    }
  }

  @override
  Widget build(BuildContext context) => _Scope(
    state: this,
    child: NotificationListener<ScrollNotification>(
      onNotification: (_) {
        _wake();
        return false;
      },
      child: widget.child,
    ),
  );
}

class _Scope extends InheritedWidget {
  const _Scope({required this.state, required super.child});

  final _SeenVersesState state;

  @override
  bool updateShouldNotify(_Scope oldWidget) => false;
}

/// Marks where a verse is, for the [SeenVerses] around it, if any.
class SeenVerse extends StatefulWidget {
  const SeenVerse({
    required this.verse,
    required this.count,
    required this.child,
    super.key,
  });

  final Reference verse;

  /// How many verses its chapter has.
  final int count;
  final Widget child;

  @override
  State<SeenVerse> createState() => _SeenVerseState();
}

class _SeenVerseState extends State<SeenVerse> {
  _SeenVersesState? _around;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _around = context.getInheritedWidgetOfExactType<_Scope>()?.state
      ?.._rows.add(this)
      .._wake();
  }

  @override
  void dispose() {
    _around?._rows.remove(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
