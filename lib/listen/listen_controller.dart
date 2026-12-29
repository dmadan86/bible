import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../ads/ad_rules.dart';
import '../bible/bible_providers.dart';
import '../bible/chapter.dart';
import '../bible/reference.dart';
import '../device/voice.dart';
import '../progress/progress.dart';
import '../reader/reader_controller.dart';
import '../settings/settings.dart';
import '../voices/voices.dart';

enum ListenProblem {
  noVoice('This device has no English voice. You can add one in its settings.'),
  failed('The voice stopped working. Try again.');

  const ListenProblem(this.message);

  final String message;
}

@immutable
class ListenState {
  const ListenState(
    this.place, {
    this.verse,
    this.playing = false,
    this.problem,
  });

  /// The chapter that is read aloud.
  final Reference place;

  /// Verse that is being read, or where reading goes on. Null at the start.
  final int? verse;
  final bool playing;

  /// Why reading stopped, if it was not the listener's doing.
  final ListenProblem? problem;
}

/// How much of the verse has been spoken, from 0 to 1.
class SpokenPart extends Notifier<double> {
  @override
  double build() => 0;

  void set(double part) => state = part;
}

final spokenPartProvider = NotifierProvider<SpokenPart, double>(SpokenPart.new);

/// When reading aloud ends. Until then it goes on with the next chapter. Null
/// ends it with the chapter.
class SleepTimer extends Notifier<DateTime?> {
  static const choices = [
    null,
    Duration(minutes: 15),
    Duration(minutes: 30),
    Duration(hours: 1),
  ];

  @override
  DateTime? build() => null;

  void set(Duration? time) =>
      state = time == null ? null : ref.read(clockProvider)().add(time);

  bool get isOver =>
      state != null && !ref.read(clockProvider)().isBefore(state!);
}

final sleepTimerProvider = NotifierProvider<SleepTimer, DateTime?>(
  SleepTimer.new,
);

/// Reads a chapter aloud, verse by verse.
class ListenController extends Notifier<ListenState> {
  static const speeds = [0.75, 1.0, 1.25, 1.5];

  /// Goes up whenever reading starts or stops, which ends the run before it.
  int _run = 0;

  /// The one that is speaking, even when another has been chosen since.
  Voice? _voice;

  @override
  ListenState build() {
    // Phones stop an app they cannot see, mostly in the middle of a word.
    final lifecycle = AppLifecycleListener(onPause: pause);
    ref.onDispose(lifecycle.dispose);
    // Looking something up in the reader does not disturb the reading.
    ref.listen(readerProvider.select((s) => s.place), (_, place) {
      if (!state.playing) state = ListenState(place);
    });
    ref.listen(settingsProvider.select((s) => s.translationId), (_, _) {
      pause();
    });
    ref.listen(voiceProvider, (_, _) => pause());
    return ListenState(ref.read(readerProvider).place);
  }

  /// Reads on from where it stopped, or from [from].
  Future<void> play({Reference? from}) async {
    final run = ++_run;
    final place = from?.wholeChapter ?? state.place;
    var verse = from == null ? state.verse : from.verse;
    final voice = ref.read(voiceProvider);
    _voice = voice;
    state = ListenState(place, verse: verse, playing: true);
    try {
      await voice.stop();
      final bible = await ref.read(bibleProvider.future);
      if (run != _run) return;
      final ready = await voice.start(ref.read(settingsProvider).listenSpeed);
      if (run != _run) {
        // Paused meanwhile, and the screen has just been told to stay on.
        if (!state.playing) await voice.stop();
        return;
      }
      if (!ready) {
        state = ListenState(
          place,
          verse: verse,
          problem: ListenProblem.noVoice,
        );
        return;
      }
      final part = ref.read(spokenPartProvider.notifier);
      final sleep = ref.read(sleepTimerProvider.notifier);
      var chapter = place;
      while (true) {
        final verses = bible.chapter(chapter.book, chapter.chapter).verses;
        final left = verses.where((v) => v.last >= (verse ?? 1)).toList();
        for (final (i, next) in left.indexed) {
          verse = next.number;
          part.set(0);
          state = ListenState(chapter, verse: verse, playing: true);
          final spoken = voice.speak(
            spokenText(next),
            onPart: (now) {
              if (run == _run) part.set(now);
            },
          );
          if (i + 1 < left.length) voice.prepare(spokenText(left[i + 1]));
          await spoken;
          if (run != _run) return;
          ref.read(chaptersReadProvider.notifier).add(chapter, {
            next.number,
          }, count: verses.length);
          if (sleep.isOver) {
            sleep.set(null);
            final after = i + 1 < left.length ? left[i + 1].number : null;
            state = ListenState(chapter, verse: after);
            await voice.stop();
            return;
          }
        }
        if (ref.read(sleepTimerProvider) == null ||
            chapter.chapter == chapter.book.chapterCount) {
          break;
        }
        final following = Reference(chapter.book, chapter.chapter + 1);
        // Some translations leave chapters out.
        if (bible.chapter(following.book, following.chapter).verses.isEmpty) {
          break;
        }
        chapter = following;
        verse = null;
      }
      sleep.set(null);
      state = ListenState(chapter);
      await voice.stop();
    } on Exception {
      if (run != _run) return;
      state = ListenState(
        state.place,
        verse: verse,
        problem: ListenProblem.failed,
      );
      await voice.stop();
    }
  }

  Future<void> pause() async {
    if (!state.playing) return;
    _run++;
    state = ListenState(state.place, verse: state.verse);
    await _voice?.stop();
  }

  /// Goes to the start of [verse], and reads on if it was reading.
  void goTo(int verse) {
    if (state.playing) {
      play(from: Reference(state.place.book, state.place.chapter, verse));
    } else {
      ref.read(spokenPartProvider.notifier).set(0);
      state = ListenState(state.place, verse: verse);
    }
  }

  /// Goes on to the next of [speeds], and starts the verse again with it.
  void changeSpeed() {
    final now = speeds.indexOf(ref.read(settingsProvider).listenSpeed);
    ref
        .read(settingsProvider.notifier)
        .setListenSpeed(speeds[(now + 1) % speeds.length]);
    if (state.playing) play();
  }

  /// The words of a verse as the voice should get them. Paragraph signs are
  /// not words, and capitals may be spelled out letter by letter.
  static String spokenText(Verse verse) => verse.text
      .replaceAll('¶', '')
      .replaceAllMapped(
        RegExp(r'\b[A-Z]{2,}\b'),
        (word) => word[0]![0] + word[0]!.substring(1).toLowerCase(),
      )
      .trim();
}

final listenProvider = NotifierProvider<ListenController, ListenState>(
  ListenController.new,
);
