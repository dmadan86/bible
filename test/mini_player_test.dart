import 'dart:async';

import 'package:bible_app/app/app.dart';
import 'package:bible_app/bible/book.dart';
import 'package:bible_app/bible/reference.dart';
import 'package:bible_app/device/mini_player.dart';
import 'package:bible_app/listen/listen_controller.dart';
import 'package:bible_app/listen/listen_screen.dart';
import 'package:bible_app/listen/mini_view.dart';
import 'package:bible_app/shell/navigation_item.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_device.dart';
import 'support/pump_app.dart';

class FakeMiniPlayer implements MiniPlayer {
  final _small = StreamController<bool>.broadcast();
  final _taps = StreamController<MiniButton>.broadcast();
  bool playing = false;

  @override
  Stream<bool> get small => _small.stream;

  @override
  Stream<MiniButton> get taps => _taps.stream;

  @override
  Future<void> setPlaying({required bool playing}) async =>
      this.playing = playing;
}

const window = Size(230, 153);

void main() {
  late FakeDevice device;
  late FakeMiniPlayer player;

  Future<ProviderContainer> openListen(WidgetTester tester) async {
    device = FakeDevice();
    player = FakeMiniPlayer();
    final app = await pumpApp(
      tester,
      device: device,
      overrides: [miniPlayerProvider.overrideWithValue(player)],
    );
    await tester.tap(find.widgetWithText(NavigationItem, 'Listen'));
    await tester.pumpAndSettle();
    return app;
  }

  Future<void> shrink(WidgetTester tester) async {
    // The system shrinks the window first.
    tester.view.physicalSize = window;
    await tester.pump();
    player._small.add(true);
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, MiniButton button) async {
    player._taps.add(button);
    await tester.pumpAndSettle();
  }

  testWidgets('goes on in the small window, with its buttons', (tester) async {
    final app = await openListen(tester);
    expect(player.playing, isFalse);
    app.read(listenProvider.notifier).play().ignore();
    await tester.pumpAndSettle();
    expect(player.playing, isTrue);

    await shrink(tester);
    expect(tester.takeException(), isNull);
    expect(find.byType(MiniView), findsOneWidget);
    expect(find.byType(ListenScreen).hitTestable(), findsNothing);
    expect(find.text('Psalm 23:1'), findsOneWidget);

    await tap(tester, MiniButton.next);
    expect(find.text('Psalm 23:2'), findsOneWidget);
    expect(device.spoken.last, startsWith('He maketh me'));
    await tap(tester, MiniButton.previous);
    await tap(tester, MiniButton.previous);
    expect(find.text('Psalm 23:1'), findsOneWidget);
    await tap(tester, MiniButton.toggle);
    expect(player.playing, isFalse);
    await tap(tester, MiniButton.toggle);
    expect(player.playing, isTrue);

    player._small.add(false);
    await tester.pump();
    tester.view.physicalSize = phone;
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byType(MiniView), findsNothing);
    expect(find.text('Verse 1 of 6'), findsOneWidget);
    expect(tester.getSize(find.byType(ListenScreen)).width, phone.width);
    expect(app.read(listenProvider).playing, isTrue);
  });

  testWidgets('keeps the words of the longest verse in the window', (
    tester,
  ) async {
    final app = await openListen(tester);
    app
        .read(listenProvider.notifier)
        .play(from: const Reference(Book.esther, 8, 9))
        .ignore();
    await tester.pumpAndSettle();
    await shrink(tester);
    final text = find.descendant(
      of: find.byType(MiniView),
      matching: find.textContaining('Then were the king'),
    );
    final top = tester.getRect(text).top;
    expect(top, greaterThanOrEqualTo(0));
    device.sayPart!(1);
    await tester.pumpAndSettle();
    expect(tester.getRect(text).top, lessThan(top));
    expect(tester.getRect(text).bottom, lessThan(window.height));
    expect(find.byType(BibleApp), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
