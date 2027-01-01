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
import 'voice_scroll.dart';

/// The verse that is read aloud, large, between its neighbours. Its words light
/// up as they are spoken.
class VerseStage extends ConsumerWidget {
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

  /// Large letters, for a phone at some distance.
  static const _size = 27.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // The size that was set for reading counts here too.
    final larger = ref.watch(settingsProvider.select((s) => s.textSize)) / 16;
    final rightToLeft =
        ref.watch(currentTranslationProvider).value?.rightToLeft ?? false;
    return Directionality(
      textDirection: rightToLeft ? TextDirection.rtl : TextDirection.ltr,
      child: ShaderMask(
        // Verses come and go softly at the edges.
        shaderCallback: (box) => const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          stops: [0, 0.1, 0.88, 1],
          colors: [
            Color(0x00000000),
            Color(0xFF000000),
            Color(0xFF000000),
            Color(0x00000000),
          ],
        ).createShader(box),
        blendMode: BlendMode.dstIn,
        child: VoiceScroll(
          verses: chapter.verses,
          line: 0.38,
          padding: 14,
          row: (position, now) => _StageVerse(
            verse: chapter.verses[position],
            isNow: position == now,
            wasRead: position < now,
            size: _size * larger,
          ),
        ),
      ),
    );
  }
}

/// A verse keeps its letters and its lines, whether it is read or not. Only its
/// light changes, and it comes a little closer.
class _StageVerse extends ConsumerWidget {
  const _StageVerse({
    required this.verse,
    required this.isNow,
    required this.wasRead,
    required this.size,
  });

  final Verse verse;
  final bool isNow;
  final bool wasRead;
  final double size;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = AppColors.of(context);
    final text = VerseStage.shown(verse);
    final style = AppType.serif(
      size: size,
      weight: FontWeight.w500,
      height: 1.32,
      letterSpacing: -0.3,
    );
    return TweenAnimationBuilder<double>(
      tween: Tween(end: isNow ? 1 : 0),
      duration: Motion.of(context, Motion.verse),
      curve: Motion.verseCurve,
      builder: (context, near, _) {
        Color light(Color color) => Color.lerp(colors.textMuted, color, near)!;
        return Semantics(
          container: true,
          button: isNow ? null : true,
          hint: isNow ? null : 'Listen from here',
          child: InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: isNow
                ? null
                : () => ref.read(listenProvider.notifier).goTo(verse.number),
            child: Container(
              width: double.infinity,
              constraints: const BoxConstraints(minHeight: 48),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 13),
              child: Transform.scale(
                scale: 0.95 + 0.05 * near,
                alignment: AlignmentDirectional.centerStart.resolve(
                  Directionality.of(context),
                ),
                child: isNow
                    ? SpokenText(
                        text: text,
                        style: style.copyWith(color: light(colors.text)),
                        lit: light(colors.accent),
                      )
                    // What was read stays lit as it leaves.
                    : Text(
                        text,
                        style: style.copyWith(
                          color: light(wasRead ? colors.accent : colors.text),
                        ),
                      ),
              ),
            ),
          ),
        );
      },
    );
  }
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
