import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../bible/bible_providers.dart';
import '../bible/chapter.dart';
import '../settings/settings.dart';
import '../theme/app_colors.dart';
import '../theme/app_type.dart';
import '../theme/motion.dart';
import 'listen_controller.dart';

/// The verse that is read aloud, large, between its neighbours. Its words light
/// up as they are spoken.
class VerseStage extends ConsumerStatefulWidget {
  const VerseStage({required this.chapter, super.key});

  final Chapter chapter;

  /// Where the word ends that [part] of [text] has come to.
  static int litUntil(String text, double part) {
    if (part <= 0) return 0;
    final at = (text.length * part).ceil().clamp(1, text.length);
    if (at == text.length) return at;
    final space = text.indexOf(' ', at - 1);
    if (space < 0) {
      if (text.length - at < _longestWord) return text.length;
    } else if (space - at < _longestWord) {
      return space;
    }
    // Languages such as Thai have no spaces. Letters stay whole.
    final range = CharacterRange.at(text, at);
    return range.stringBeforeLength + range.current.length;
  }

  static const _longestWord = 24;

  /// Paragraph signs mean nothing where a verse stands alone.
  static String shown(Verse verse) => verse.text.replaceAll('¶', '').trim();

  @override
  ConsumerState<VerseStage> createState() => _VerseStageState();
}

class _VerseStageState extends ConsumerState<VerseStage>
    with SingleTickerProviderStateMixin {
  final _scroll = ScrollController();
  final _keys = <int, GlobalKey>{};

  /// Between the verse before, at 0, and the one that is read now, at 1.
  late final _move = AnimationController(vsync: this, value: 1)
    ..addListener(_glide);

  /// Positions in the chapter. While it moves, the verse before may itself be
  /// half way to another one.
  late double _from = _to.toDouble();
  late int _to = _positionOf(ref.read(listenProvider).verse);
  double _scrolledFrom = 0;

  /// Goes up with every leap to a place that is too far off to glide to.
  int _leaps = 0;

  List<Verse> get _verses => widget.chapter.verses;

  double get _at =>
      _from + (_to - _from) * Motion.verseCurve.transform(_move.value);

  int _positionOf(int? number) => number == null
      ? 0
      : math.max(0, _verses.indexWhere((v) => v.last >= number));

  @override
  void dispose() {
    _move.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _goTo(int? number) {
    final next = _positionOf(number);
    if (next == _to) return;
    setState(() {
      _from = _at;
      _to = next;
      _scrolledFrom = _scroll.hasClients ? _scroll.position.pixels : 0;
      if ((next - _from).abs() > 2) {
        _leaps++;
        _from = next.toDouble();
        _move.value = 1;
      }
    });
    if (_from == next) {
      _follow();
    } else {
      _move
        ..duration = Motion.of(context, Motion.verse)
        ..forward(from: 0);
    }
  }

  /// How far down the text has to be for the words being spoken to be in view.
  double? get _target {
    final verse = _keys[_to]?.currentContext?.findRenderObject() as RenderBox?;
    if (!mounted || verse == null || !_scroll.hasClients) return null;
    final position = _scroll.position;
    // Whoever moves the text looks at something else.
    if (position.userScrollDirection != ScrollDirection.idle) return null;
    final view = context.findRenderObject()! as RenderBox;
    final top = verse.localToGlobal(Offset.zero, ancestor: view).dy;
    final spoken = verse.size.height * ref.read(spokenPartProvider);
    return (position.pixels + top + spoken - view.size.height * 0.4).clamp(
      0.0,
      position.maxScrollExtent,
    );
  }

  /// Scrolls along while the verses change places.
  void _glide() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final target = _target;
      if (target == null) return;
      final part = Motion.verseCurve.transform(_move.value);
      _scroll.jumpTo(_scrolledFrom + (target - _scrolledFrom) * part);
    });
  }

  /// Keeps up with the voice, when a verse is longer than the screen.
  void _follow() {
    if (_move.isAnimating) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final target = _target;
      if (target == null || _move.isAnimating) return;
      final position = _scroll.position;
      if (position.isScrollingNotifier.value) return;
      if ((target - position.pixels).abs() < 28) return;
      final duration = Motion.of(context, Motion.verse);
      if (duration == Duration.zero) {
        position.jumpTo(target);
      } else {
        position.animateTo(
          target,
          duration: duration,
          curve: Motion.verseCurve,
        );
      }
    });
  }

  /// One text is gone before the other is there, or both would be a blur.
  static const _smallGone = Interval(0, 0.5, curve: Curves.easeOut);
  static const _largeThere = Interval(0.35, 1, curve: Curves.easeInOut);

  static double _sizeFor(String text) => switch (text.length) {
    <= 110 => 34,
    <= 180 => 29,
    <= 280 => 25,
    _ => 21,
  };

  /// The verse at [i], as it looks while the stage is at [at].
  Widget _verse(int i, double at, double larger) {
    final colors = AppColors.of(context);
    final text = VerseStage.shown(_verses[i]);
    // 1 for the verse that is read, 0 for its neighbours.
    final large = (1 - (i - at).abs()).clamp(0.0, 1.0);
    // 0 for the verses beyond those, which are not there at all.
    final there = (2 - (i - at).abs()).clamp(0.0, 1.0);
    final isNow = i == _to;
    final smallStyle = AppType.serif(
      size: 18 * larger,
      height: 1.45,
      color: colors.textMuted,
    );
    final largeStyle = AppType.serif(
      size: _sizeFor(_verses[i].text) * larger,
      weight: FontWeight.w500,
      height: 1.27,
      letterSpacing: -0.3,
      color: colors.text,
    );
    return ClipRect(
      key: _keys[i] ??= GlobalKey(),
      child: Align(
        alignment: i < at ? Alignment.bottomLeft : Alignment.topLeft,
        heightFactor: there,
        child: Opacity(
          opacity: there,
          alwaysIncludeSemantics: true,
          child: Semantics(
            button: isNow ? null : true,
            hint: isNow ? null : 'Listen from here',
            child: InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: isNow
                  ? null
                  : () => ref
                        .read(listenProvider.notifier)
                        .goTo(_verses[i].number),
              child: Container(
                width: double.infinity,
                constraints: BoxConstraints(minHeight: 48 * (1 - large)),
                padding: EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 9 + 8 * (1 - large),
                ),
                child: _Growing(
                  part: large,
                  scale: largeStyle.fontSize! / smallStyle.fontSize!,
                  rightToLeft: Directionality.of(context) == TextDirection.rtl,
                  small: large == 1
                      ? null
                      : ExcludeSemantics(
                          excluding: isNow,
                          child: Opacity(
                            opacity: 1 - _smallGone.transform(large),
                            alwaysIncludeSemantics: true,
                            child: Text(text, style: smallStyle),
                          ),
                        ),
                  large: large == 0
                      ? null
                      : ExcludeSemantics(
                          excluding: !isNow,
                          child: Opacity(
                            opacity: _largeThere.transform(large),
                            alwaysIncludeSemantics: true,
                            child: isNow
                                ? SpokenText(
                                    text: text,
                                    style: largeStyle,
                                    lit: colors.accent,
                                  )
                                // What was read stays lit as it leaves.
                                : Text(
                                    text,
                                    style: largeStyle.copyWith(
                                      color: i < _to ? colors.accent : null,
                                    ),
                                  ),
                          ),
                        ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // The size that was set for reading counts here too.
    final larger = ref.watch(settingsProvider.select((s) => s.textSize)) / 16;
    final rightToLeft =
        ref.watch(currentTranslationProvider).value?.rightToLeft ?? false;
    ref
      ..listen(spokenPartProvider, (_, _) => _follow())
      ..listen(
        listenProvider.select((s) => s.verse),
        (_, number) => _goTo(number),
      );

    return Directionality(
      textDirection: rightToLeft ? TextDirection.rtl : TextDirection.ltr,
      child: LayoutBuilder(
        builder: (context, box) => SingleChildScrollView(
          controller: _scroll,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: math.max(0, box.maxHeight - 24),
            ),
            child: FadeIn(
              key: ValueKey(_leaps),
              child: AnimatedBuilder(
                animation: _move,
                builder: (context, _) {
                  final at = _at;
                  final first = math.max(0, (at - 1.999).ceil());
                  final last = math.min(
                    _verses.length - 1,
                    (at + 1.999).floor(),
                  );
                  return Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (var i = first; i <= last; i++) _verse(i, at, larger),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

enum _Size { small, large }

/// Goes from the [small] text to the [large] one. Lines break elsewhere in the
/// two, so one grows out of the other while they change over: the words at the
/// start stay on top of each other.
class _Growing extends SlottedMultiChildRenderObjectWidget<_Size, RenderBox> {
  const _Growing({
    required this.part,
    required this.scale,
    required this.rightToLeft,
    required this.small,
    required this.large,
  });

  /// From 0, all small, to 1.
  final double part;

  /// How many times larger the large text is.
  final double scale;
  final bool rightToLeft;
  final Widget? small;
  final Widget? large;

  @override
  Iterable<_Size> get slots => _Size.values;

  @override
  Widget? childForSlot(_Size slot) => slot == _Size.small ? small : large;

  @override
  _RenderGrowing createRenderObject(BuildContext context) =>
      _RenderGrowing(part, scale, rightToLeft: rightToLeft);

  @override
  void updateRenderObject(BuildContext context, _RenderGrowing renderObject) =>
      renderObject.update(part, scale, rightToLeft: rightToLeft);
}

class _RenderGrowing extends RenderBox
    with SlottedContainerRenderObjectMixin<_Size, RenderBox> {
  _RenderGrowing(this._part, this._scale, {required this._rightToLeft});

  double _part;
  double _scale;
  bool _rightToLeft;

  void update(double part, double scale, {required bool rightToLeft}) {
    if (part == _part && scale == _scale && rightToLeft == _rightToLeft) {
      return;
    }
    _part = part;
    _scale = scale;
    _rightToLeft = rightToLeft;
    markNeedsLayout();
  }

  Size _measure(
    BoxConstraints constraints,
    Size Function(RenderBox, BoxConstraints) of,
  ) {
    final width = BoxConstraints.tightFor(width: constraints.maxWidth);
    final [small, large] = [
      for (final slot in _Size.values)
        if (childForSlot(slot) case final child?)
          of(child, width).height
        else
          null,
    ];
    final from = small ?? large ?? 0;
    final to = large ?? small ?? 0;
    return constraints.constrain(
      Size(constraints.maxWidth, from + (to - from) * _part),
    );
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) =>
      _measure(constraints, (child, box) => child.getDryLayout(box));

  @override
  void performLayout() => size = _measure(constraints, (child, box) {
    child.layout(box, parentUsesSize: true);
    return child.size;
  });

  Matrix4 _transformOf(RenderBox child) {
    final now = 1 + (_scale - 1) * _part;
    final by = child == childForSlot(_Size.small) ? now : now / _scale;
    return Matrix4.diagonal3Values(by, by, 1)
      ..setTranslationRaw(_rightToLeft ? size.width * (1 - by) : 0, 0, 0);
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    for (final child in children) {
      context.pushTransform(
        needsCompositing,
        offset,
        _transformOf(child),
        (context, offset) => context.paintChild(child, offset),
      );
    }
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      children.any(
        (child) => result.addWithPaintTransform(
          transform: _transformOf(child),
          position: position,
          hitTest: (result, position) =>
              child.hitTest(result, position: position),
        ),
      );

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) =>
      transform.multiply(_transformOf(child));
}

/// The words of a verse. Those that were spoken are [lit].
class SpokenText extends ConsumerStatefulWidget {
  const SpokenText({
    required this.text,
    required this.style,
    required this.lit,
    super.key,
  });

  final String text;
  final TextStyle style;
  final Color lit;

  @override
  ConsumerState<SpokenText> createState() => _SpokenTextState();
}

class _SpokenTextState extends ConsumerState<SpokenText> {
  /// Up to here the words are lit, and from there to [_until] they light up.
  int _before = 0;
  int _until = 0;

  @override
  Widget build(BuildContext context) {
    final SpokenText(:text, :style, :lit) = widget;
    final until = ref.watch(
      spokenPartProvider.select((part) => VerseStage.litUntil(text, part)),
    );
    if (until != _until) {
      _before = until < _until ? until : _until;
      _until = until;
    }
    final before = math.min(_before, until);
    return TweenAnimationBuilder<double>(
      key: ValueKey(until),
      tween: Tween(begin: 0, end: 1),
      duration: Motion.of(context, Motion.word),
      curve: Motion.curve,
      builder: (context, part, _) => Text.rich(
        TextSpan(
          children: [
            TextSpan(
              text: text.substring(0, before),
              style: TextStyle(color: lit),
            ),
            TextSpan(
              text: text.substring(before, until),
              style: TextStyle(color: Color.lerp(style.color, lit, part)),
            ),
            TextSpan(text: text.substring(until)),
          ],
        ),
        semanticsLabel: text,
        style: style,
      ),
    );
  }
}
