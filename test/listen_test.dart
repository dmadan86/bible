import 'package:bible_app/bible/book.dart';
import 'package:bible_app/bible/chapter.dart';
import 'package:bible_app/bible/reference.dart';
import 'package:bible_app/device/now_playing.dart';
import 'package:bible_app/device/voice.dart';
import 'package:bible_app/listen/listen_controller.dart';
import 'package:bible_app/listen/listen_controls.dart';
import 'package:bible_app/listen/listen_screen.dart';
import 'package:bible_app/listen/verse_stage.dart';
import 'package:bible_app/listen/voice_scroll.dart';
import 'package:bible_app/reader/reader_controller.dart';
import 'package:bible_app/reader/verse_block.dart';
import 'package:bible_app/settings/settings.dart';
import 'package:bible_app/shell/navigation_item.dart';
import 'package:bible_app/voices/voices.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/fake_device.dart';
import 'support/pump_app.dart';

Finder tab(String name) => find.widgetWithText(NavigationItem, name);

/// The verse that is lit on the Listen screen.
int? lit(WidgetTester tester) => tester
    .widgetList<VerseBlock>(
      find.descendant(
        of: find.byType(ListenScreen),
        matching: find.byType(VerseBlock),
      ),
    )
    .where((block) => block.selected)
    .firstOrNull
    ?.verse
    .number;

Finder verse(int number) => find.descendant(
  of: find.byType(ListenScreen),
  matching: find.byWidgetPredicate(
    (w) => w is VerseBlock && w.verse.number == number,
  ),
);

void main() {
  late FakeDevice device;

  Future<ProviderContainer> openListen(
    WidgetTester tester, {
    FakeDevice? using,
    Size size = phone,
    double textScale = 1,
    bool wholeChapter = true,
  }) async {
    device = using ?? FakeDevice();
    final app = await pumpApp(
      tester,
      device: device,
      size: size,
      textScale: textScale,
    );
    await tester.tap(tab('Listen'));
    await tester.pumpAndSettle();
    if (wholeChapter) {
      await tester.ensureVisible(find.text('Full chapter'));
      await tester.tap(find.text('Full chapter'));
      await tester.pumpAndSettle();
    }
    return app;
  }

  Future<void> tapPlay(WidgetTester tester) async {
    final play = find.bySemanticsLabel(RegExp('^(Play Psalm.*|Pause)\$'));
    await tester.ensureVisible(play);
    await tester.tap(play);
    await tester.pumpAndSettle();
  }

  Future<void> nextVerse(WidgetTester tester) async {
    device.finishSpeaking();
    await tester.pumpAndSettle();
  }

  testWidgets('reads the chapter to its end and lights each verse', (
    tester,
  ) async {
    final app = await openListen(tester);
    expect(lit(tester), isNull);
    await tapPlay(tester);
    expect(device.screenKeptOn, isTrue);
    for (var number = 1; number <= 6; number++) {
      expect(lit(tester), number);
      expect(device.spoken, hasLength(number));
      await nextVerse(tester);
    }
    expect(device.spoken.first, 'The Lord is my shepherd; I shall not want.');
    expect(app.read(listenProvider).playing, isFalse);
    expect(lit(tester), isNull);
    expect(device.screenKeptOn, isFalse);
  });

  testWidgets('goes on after a pause with the verse it was in', (tester) async {
    await openListen(tester);
    await tapPlay(tester);
    await nextVerse(tester);
    await tapPlay(tester);
    expect(device.screenKeptOn, isFalse);
    expect(lit(tester), 2);
    await tapPlay(tester);
    expect(device.spoken, hasLength(3));
    expect(device.spoken[2], device.spoken[1]);
  });

  testWidgets('a tap on a verse reads from there', (tester) async {
    await openListen(tester);
    await tapPlay(tester);
    await tester.tap(verse(4));
    await tester.pumpAndSettle();
    expect(lit(tester), 4);
    expect(device.spoken.last, startsWith('Yea, though I walk'));
    await nextVerse(tester);
    expect(lit(tester), 5);
  });

  testWidgets('another speed starts the verse again and is kept', (
    tester,
  ) async {
    final app = await openListen(tester);
    await tapPlay(tester);
    await tester.tap(find.text('1×'));
    await tester.pumpAndSettle();
    expect(find.text('1.25×'), findsOneWidget);
    expect(device.speeds, [1, 1.25]);
    expect(device.spoken[1], device.spoken[0]);
    expect(app.read(preferenceStoreProvider).read('listen_speed'), '1.25');
  });

  testWidgets('the reader starts it at the selected verse', (tester) async {
    device = FakeDevice();
    final app = await pumpApp(tester, device: device);
    app
        .read(readerProvider.notifier)
        .goTo(const Reference(Book.psalms, 119, 105));
    await tester.tap(tab('Read'));
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Listen to this chapter'));
    await tester.pumpAndSettle();
    expect(device.spoken.single, startsWith('Thy word is a lamp'));
    expect(find.text('Verse 105 of 176'), findsOneWidget);
    await tester.tap(find.text('Full chapter'));
    await tester.pumpAndSettle();
    expect(lit(tester), 105);
    expect(verse(105).hitTestable(), findsOneWidget);
    // The text keeps up with the voice.
    for (var i = 0; i < 12; i++) {
      await nextVerse(tester);
    }
    expect(verse(117).hitTestable(), findsOneWidget);
  });

  testWidgets('goes on when the chosen voice is found only now', (
    tester,
  ) async {
    device = FakeDevice();
    final other = FakeDevice();
    final app = await pumpApp(
      tester,
      device: device,
      voice: (ref) =>
          ref.watch(voicesProvider.select((s) => s.hasValue)) ? device : other,
    );
    await tester.tap(tab('Read'));
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Listen to this chapter'));
    await tester.pumpAndSettle();
    expect(app.read(listenProvider).playing, isTrue);
    expect(device.spoken, hasLength(1));
    expect(other.spoken, isEmpty);
  });

  testWidgets('gets the voice ready while the screen is open', (tester) async {
    final app = await openListen(tester);
    expect(device.prepared.single, startsWith('The Lord is my shepherd'));
    app.read(listenProvider.notifier).goTo(2);
    await tester.pumpAndSettle();
    expect(device.prepared.last, startsWith('He maketh me'));
    // Not for every chapter that is passed in the reader.
    await tester.tap(tab('Read'));
    await tester.pumpAndSettle();
    final count = device.prepared.length;
    app.read(readerProvider.notifier).goTo(const Reference(Book.john, 3));
    await tester.pumpAndSettle();
    expect(device.prepared.length, count);
  });

  testWidgets('shows that the voice needs time', (tester) async {
    final app = await openListen(tester);
    device.slow = true;
    await tester.tap(find.bySemanticsLabel(RegExp('^Play Psalm')));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(app.read(listenProvider).waiting, isTrue);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    device.sayPart!(0);
    await tester.pumpAndSettle();
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  testWidgets('reading elsewhere leaves it alone until it is paused', (
    tester,
  ) async {
    final app = await openListen(tester);
    await tapPlay(tester);
    const john = Reference(Book.john, 3);
    app.read(readerProvider.notifier).goTo(john);
    await tester.pumpAndSettle();
    expect(app.read(listenProvider).playing, isTrue);
    expect(app.read(listenProvider).place.book, Book.psalms);
    await tapPlay(tester);
    app.read(readerProvider.notifier).goTo(const Reference(Book.john, 4));
    expect(app.read(listenProvider).place, const Reference(Book.john, 4));
  });

  testWidgets('falls silent when the translation changes', (tester) async {
    final app = await openListen(tester);
    await tapPlay(tester);
    app.read(settingsProvider.notifier).setTranslation('web');
    await tester.pumpAndSettle();
    expect(app.read(listenProvider).playing, isFalse);
  });

  testWidgets('goes on in the background, with the player of the system', (
    tester,
  ) async {
    final app = await openListen(tester);
    final player = device.player;
    Future<void> order(PlayerOrder order) async {
      player.taps.add(order);
      await tester.pumpAndSettle();
    }

    expect(player.shown, isNull);
    await tapPlay(tester);
    expect(player.shown!.title, 'Psalm 23');
    expect(player.shown!.subtitle, 'Verse 1');
    expect(player.shown!.position, Duration.zero);
    expect(player.shown!.playing, isTrue);
    expect(player.shown!.waiting, isFalse);

    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pump();
    expect(app.read(listenProvider).playing, isTrue);
    for (final state in [
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }

    await order(const StepOrder(1));
    expect(player.shown!.subtitle, 'Verse 2');
    final second = player.shown!.position;
    expect(second, greaterThan(Duration.zero));
    await order(SeekOrder(player.shown!.length));
    expect(player.shown!.subtitle, 'Verse 6');
    await order(SeekOrder(second));
    expect(player.shown!.subtitle, 'Verse 2');

    await order(const PauseOrder());
    expect(app.read(listenProvider).playing, isFalse);
    expect(player.shown!.playing, isFalse);
    expect(player.shown!.position, second);
    await order(const PlayOrder());
    expect(player.shown!.playing, isTrue);
    expect(player.shown!.subtitle, 'Verse 2');

    await order(SeekOrder(player.shown!.length));
    device.finishSpeaking();
    await tester.pumpAndSettle();
    expect(player.shown, isNull);
  });

  testWidgets('asks Android only for what it knows', (tester) async {
    final calls = <String>[];
    const channel = MethodChannel('flutter_tts');
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call.method);
      return call.method == 'isLanguageAvailable' ? true : 1;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    // Not awaited: it ends by keeping the screen on, which no system here does.
    DeviceVoice().start(1).ignore();
    await tester.pumpAndSettle();
    expect(calls, contains('setSpeechRate'));
    expect(calls, isNot(contains('autoStopSharedSession')));
  });

  testWidgets('says so when there is no voice, or it breaks', (tester) async {
    await openListen(tester, using: FakeDevice(allow: false));
    await tapPlay(tester);
    expect(find.text(ListenProblem.noVoice.message), findsOneWidget);
    await openListen(tester, using: FakeDevice(failing: true));
    await tapPlay(tester);
    expect(find.text(ListenProblem.failed.message), findsOneWidget);
    expect(device.screenKeptOn, isFalse);
  });

  for (final (name, size) in [
    ('a small phone', const Size(320, 568)),
    ('a landscape phone', const Size(844, 390)),
    ('a desktop', desktop),
  ]) {
    for (final wholeChapter in [true, false]) {
      testWidgets('fits $name at triple text size, '
          '${wholeChapter ? 'whole' : 'by verse'}', (tester) async {
        await openListen(
          tester,
          size: size,
          textScale: 3,
          wholeChapter: wholeChapter,
        );
        await tapPlay(tester);
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets('its buttons are large enough and have names', (tester) async {
    final handle = tester.ensureSemantics();
    await openListen(tester);
    for (final name in [
      'Play Psalm 23',
      'Speed 1×',
      'Verse before',
      'Next verse',
      'Sleep timer',
      'Voices',
      'One verse',
    ]) {
      final size = tester.getSize(find.bySemanticsLabel(name));
      expect(size.shortestSide, greaterThanOrEqualTo(48), reason: name);
    }
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    handle.dispose();
  });

  group('one verse at a time', () {
    const second =
        'He maketh me to lie down in green pastures: he leadeth me beside the '
        'still waters.';

    /// The words that are lit.
    String spoken(WidgetTester tester) {
      final verse = tester.widget<Text>(
        find.descendant(
          of: find.byType(VerseStage),
          matching: find.byWidgetPredicate(
            (w) => w is Text && w.textSpan != null,
          ),
        ),
      );
      final spans = (verse.textSpan! as TextSpan).children!.cast<TextSpan>();
      final lit = spans.first.style!.color;
      // The words said last have lit up as well.
      return [
        for (final span in spans)
          if (span.style?.color == lit) span.text,
      ].join();
    }

    testWidgets('lights the words as they are said', (tester) async {
      await openListen(tester, wholeChapter: false);
      expect(find.text('Verse 1 of 6'), findsOneWidget);
      await tapPlay(tester);
      await nextVerse(tester);
      expect(find.text('Verse 2 of 6'), findsOneWidget);
      expect(find.bySemanticsLabel(second), findsOneWidget);
      expect(spoken(tester), '');
      device.sayPart!(0.5);
      await tester.pumpAndSettle();
      expect(spoken(tester), 'He maketh me to lie down in green pastures:');
      device.sayPart!(1);
      await tester.pumpAndSettle();
      expect(spoken(tester), second);
      final late = device.sayPart!;
      await nextVerse(tester);
      expect(spoken(tester), '');
      await tapPlay(tester);
      late(0.5);
      await tester.pumpAndSettle();
      expect(spoken(tester), '');
    });

    for (final wholeChapter in [true, false]) {
      testWidgets('moves evenly with the voice, '
          '${wholeChapter ? 'whole chapter' : 'by verse'}', (tester) async {
        final app = await openListen(tester, wholeChapter: wholeChapter);
        app
            .read(listenProvider.notifier)
            .play(from: const Reference(Book.exodus, 1, 7))
            .ignore();
        await tester.pumpAndSettle();
        final position = tester
            .state<ScrollableState>(
              find.descendant(
                of: find.byType(VoiceScroll),
                matching: find.byType(Scrollable),
              ),
            )
            .position;
        const frame = Duration(microseconds: 16667);
        final steps = <double>[];
        for (var verse = 0; verse < 3; verse++) {
          // Ten seconds for each, and a word every third of a second.
          for (var i = 0; i < 600; i++) {
            if (i % 20 == 0) device.sayPart!(i / 600);
            final before = position.pixels;
            await tester.pump(frame);
            steps.add(position.pixels - before);
          }
          device.sayPart!(1);
          device.finishSpeaking();
          await tester.pump();
        }
        // It never turns back or hurries, not even from verse to verse.
        for (var i = 1; i < steps.length; i++) {
          expect(steps[i], inInclusiveRange(-0.01, 1.6), reason: 'frame $i');
          expect(
            (steps[i] - steps[i - 1]).abs(),
            lessThan(0.15),
            reason: 'frame $i',
          );
        }
        expect(steps.reduce((a, b) => a + b), greaterThan(200));
        app.read(listenProvider.notifier).pause().ignore();
        await tester.pumpAndSettle();
      });
    }

    testWidgets('leaves whoever looks around alone for a while', (
      tester,
    ) async {
      await openListen(tester, wholeChapter: false);
      await tapPlay(tester);
      final position = tester
          .state<ScrollableState>(
            find.descendant(
              of: find.byType(VerseStage),
              matching: find.byType(Scrollable),
            ),
          )
          .position;
      await tester.drag(find.byType(VerseStage), const Offset(0, -150));
      await tester.pumpAndSettle();
      final there = position.pixels;
      expect(there, greaterThan(100));
      device.sayPart!(0.5);
      await tester.pumpAndSettle();
      expect(position.pixels, there);
      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle();
      expect(position.pixels, lessThan(there - 50));
    });

    testWidgets('goes back and on, playing or not', (tester) async {
      final app = await openListen(tester, wholeChapter: false);
      await tester.tap(find.bySemanticsLabel('Next verse'));
      await tester.pumpAndSettle();
      expect(find.text('Verse 2 of 6'), findsOneWidget);
      expect(device.spoken, isEmpty);
      await tapPlay(tester);
      expect(device.spoken.single, second);
      await tester.tap(find.bySemanticsLabel('Verse before'));
      await tester.pumpAndSettle();
      expect(device.spoken.last, startsWith('The Lord is my shepherd'));
      // The neighbours, and the pieces of the bar, lead there too.
      await tester.tap(find.textContaining('He maketh me'));
      await tester.pumpAndSettle();
      expect(app.read(listenProvider).verse, 2);
      final bar = tester.getRect(find.bySemanticsLabel('Place in the chapter'));
      await tester.tapAt(bar.centerRight - const Offset(5, 0));
      await tester.pumpAndSettle();
      expect(app.read(listenProvider).verse, 6);
      expect(app.read(listenProvider).playing, isTrue);
      // A drag shows where it would go, and goes there when it ends.
      final count = device.spoken.length;
      final drag = await tester.startGesture(
        bar.centerRight - const Offset(5, 0),
      );
      await drag.moveBy(const Offset(-60, 0));
      await drag.moveTo(bar.centerLeft - const Offset(30, 0));
      await tester.pump();
      expect(find.text('Verse 1 of 6'), findsOneWidget);
      expect(device.spoken.length, count);
      await drag.up();
      await tester.pumpAndSettle();
      expect(app.read(listenProvider).verse, 1);
      expect(device.spoken.length, count + 1);
    });

    testWidgets('keeps the words of a long verse in view', (tester) async {
      final app = await openListen(tester, wholeChapter: false, textScale: 2);
      app
          .read(listenProvider.notifier)
          .play(from: const Reference(Book.esther, 8, 9))
          .ignore();
      await tester.pumpAndSettle();
      final stage = find.descendant(
        of: find.byType(VerseStage),
        matching: find.byType(Scrollable),
      );
      double at() => tester.state<ScrollableState>(stage).position.pixels;
      final before = at();
      device.sayPart!(0.8);
      await tester.pumpAndSettle();
      expect(at(), greaterThan(before + 200));
      expect(tester.takeException(), isNull);
    });

    testWidgets('a sleep timer reads on, and stops after a verse', (
      tester,
    ) async {
      final app = await openListen(tester, wholeChapter: false);
      await tester.tap(find.bySemanticsLabel('Sleep timer'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('After 15 minutes'));
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel('Sleep timer, on'), findsOneWidget);
      await tapPlay(tester);
      for (var i = 0; i < 6; i++) {
        await nextVerse(tester);
      }
      expect(app.read(listenProvider).place, const Reference(Book.psalms, 24));
      expect(app.read(listenProvider).playing, isTrue);
      device.time = device.time.add(const Duration(minutes: 16));
      expect(device.screenKeptOn, isTrue);
      await nextVerse(tester);
      expect(app.read(listenProvider).playing, isFalse);
      expect(app.read(listenProvider).verse, 2);
      expect(device.screenKeptOn, isFalse);
      expect(find.bySemanticsLabel('Sleep timer'), findsOneWidget);
    });

    test('words are lit whole, and letters where there are no spaces', () {
      expect(VerseStage.litUntil('In the beginning', 0), 0);
      expect(VerseStage.litUntil('In the beginning', 0.2), 6);
      expect(VerseStage.litUntil('In the beginning', 0.7), 16);
      expect(VerseStage.litUntil('起初神創造天地' * 10, 0.5), 35);
    });

    test('time left is rough', () {
      expect(ListenControls.timeLeft(100, 1), 'Under a minute left');
      expect(ListenControls.timeLeft(840, 1), 'About 1 min left');
      expect(ListenControls.timeLeft(8400, 1), 'About 10 min left');
      expect(ListenControls.timeLeft(8400, 1.25), 'About 8 min left');
    });
  });

  test('the voice gets words, not signs or capitals', () {
    String spoken(String text) => ListenController.spokenText(
      Verse(number: 1, text: text, lines: const []),
    );
    expect(
      spoken('¶ And the LORD God said, I AM THAT I AM.'),
      'And the Lord God said, I Am That I Am.',
    );
    expect(spoken('O LORD, a man'), 'O Lord, a man');
  });

  test('1 is the normal speed everywhere', () {
    for (final platform in TargetPlatform.values) {
      expect(DeviceVoice.rateFor(1, platform), 0.5);
      for (final speed in ListenController.speeds) {
        expect(DeviceVoice.rateFor(speed, platform), inInclusiveRange(0, 1));
      }
    }
  });
}
