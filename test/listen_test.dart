import 'package:bible_app/bible/book.dart';
import 'package:bible_app/bible/chapter.dart';
import 'package:bible_app/bible/reference.dart';
import 'package:bible_app/device/voice.dart';
import 'package:bible_app/listen/listen_controller.dart';
import 'package:bible_app/listen/listen_screen.dart';
import 'package:bible_app/reader/reader_controller.dart';
import 'package:bible_app/reader/verse_block.dart';
import 'package:bible_app/settings/settings.dart';
import 'package:bible_app/shell/navigation_item.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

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
    return app;
  }

  Future<void> tapPlay(WidgetTester tester) async {
    await tester.tap(find.bySemanticsLabel(RegExp('^(Play Psalm.*|Pause)\$')));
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
    expect(lit(tester), 105);
    expect(verse(105).hitTestable(), findsOneWidget);
    // The text keeps up with the voice.
    for (var i = 0; i < 12; i++) {
      await nextVerse(tester);
    }
    expect(verse(117).hitTestable(), findsOneWidget);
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

  testWidgets('falls silent when the app is left or changes translation', (
    tester,
  ) async {
    final app = await openListen(tester);
    await tapPlay(tester);
    app.read(settingsProvider.notifier).setTranslation('web');
    await tester.pumpAndSettle();
    expect(app.read(listenProvider).playing, isFalse);
    await tapPlay(tester);
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pump();
    expect(app.read(listenProvider).playing, isFalse);
    expect(device.screenKeptOn, isFalse);
    for (final state in [
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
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
    testWidgets('fits $name at triple text size', (tester) async {
      await openListen(tester, size: size, textScale: 3);
      await tapPlay(tester);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('its buttons are large enough and have names', (tester) async {
    final handle = tester.ensureSemantics();
    await openListen(tester);
    for (final name in ['Play Psalm 23', 'Speed 1×']) {
      final size = tester.getSize(find.bySemanticsLabel(name));
      expect(size.shortestSide, greaterThanOrEqualTo(48), reason: name);
    }
    // The bar runs to its end: the speed sits at the edge of it.
    expect(tester.getRect(find.bySemanticsLabel('Speed 1×')).right, 390 - 28);
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    handle.dispose();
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
