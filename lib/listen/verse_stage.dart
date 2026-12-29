import 'dart:math' as math;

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

class _VerseStageState extends ConsumerState<VerseStage> {
  final _scroll = ScrollController();
  final _now = GlobalKey();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// Keeps the words being spoken in view, when a verse is longer than the
  /// screen.
  void _follow() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final verse = _now.currentContext?.findRenderObject() as RenderBox?;
      if (!mounted || verse == null || !_scroll.hasClients) return;
      final position = _scroll.position;
      // Whoever moves the text looks at something else.
      if (position.isScrollingNotifier.value) return;
      final view = context.findRenderObject()! as RenderBox;
      final top = verse.localToGlobal(Offset.zero, ancestor: view).dy;
      final spoken = verse.size.height * ref.read(spokenPartProvider);
      final target = (position.pixels + top + spoken - view.size.height * 0.4)
          .clamp(0.0, position.maxScrollExtent);
      if ((target - position.pixels).abs() < 28) return;
      final duration = Motion.of(context, Motion.page);
      if (duration == Duration.zero) {
        position.jumpTo(target);
      } else {
        position.animateTo(target, duration: duration, curve: Motion.curve);
      }
    });
  }

  static double _sizeFor(String text) => switch (text.length) {
    <= 110 => 34,
    <= 180 => 29,
    <= 280 => 25,
    _ => 21,
  };

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final verses = widget.chapter.verses;
    final number = ref.watch(listenProvider.select((s) => s.verse));
    final found = number == null
        ? 0
        : verses.indexWhere((v) => v.last >= number);
    final now = math.max(0, found);
    // The size that was set for reading counts here too.
    final larger = ref.watch(settingsProvider.select((s) => s.textSize)) / 16;
    final rightToLeft =
        ref.watch(currentTranslationProvider).value?.rightToLeft ?? false;
    ref
      ..listen(spokenPartProvider, (_, _) => _follow())
      ..listen(listenProvider.select((s) => s.verse), (_, _) => _follow());

    Widget neighbour(int i) => Semantics(
      button: true,
      hint: 'Listen from here',
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () => ref.read(listenProvider.notifier).goTo(verses[i].number),
        child: Container(
          width: double.infinity,
          constraints: const BoxConstraints(minHeight: 48),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          child: Text(
            VerseStage.shown(verses[i]),
            style: AppType.serif(
              size: 18 * larger,
              height: 1.45,
              color: colors.textMuted,
            ),
          ),
        ),
      ),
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
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 18,
              children: [
                if (now > 0) neighbour(now - 1),
                Padding(
                  key: _now,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  child: FadeIn(
                    key: ValueKey(verses[now].number),
                    child: SpokenText(
                      text: VerseStage.shown(verses[now]),
                      style: AppType.serif(
                        size: _sizeFor(verses[now].text) * larger,
                        weight: FontWeight.w500,
                        height: 1.27,
                        letterSpacing: -0.3,
                        color: colors.text,
                      ),
                      lit: colors.accent,
                    ),
                  ),
                ),
                if (now + 1 < verses.length) neighbour(now + 1),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The words of a verse. Those that were spoken are [lit].
class SpokenText extends ConsumerWidget {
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
  Widget build(BuildContext context, WidgetRef ref) {
    final until = ref.watch(
      spokenPartProvider.select((part) => VerseStage.litUntil(text, part)),
    );
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: text.substring(0, until),
            style: TextStyle(color: lit),
          ),
          TextSpan(text: text.substring(until)),
        ],
      ),
      semanticsLabel: text,
      style: style,
    );
  }
}
