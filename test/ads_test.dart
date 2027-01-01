import 'package:bible_app/ads/ad_rules.dart';
import 'package:bible_app/ads/ad_source.dart';
import 'package:bible_app/home/home_screen.dart';
import 'package:bible_app/settings/preference_store.dart';
import 'package:bible_app/shell/navigation_item.dart';
import 'package:bible_app/voices/voice_pack.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_device.dart';
import 'support/pump_app.dart';

final supertonic = VoicePack.byId('supertonic')!;

void main() {
  group('the card', () {
    late DateTime now;
    late AdRules rules;

    setUp(() {
      final store = MemoryPreferenceStore({});
      now = DateTime(2026, 12, 28, 9);
      rules = AdRules(store.read, store.write, now: () => now)..opened();
    });

    test('stays away in the first days', () {
      expect(rules.cardIsDue, isFalse);
      now = DateTime(2026, 12, 31, 8);
      rules.opened();
      expect(rules.cardIsDue, isFalse);
      now = DateTime(2026, 12, 31, 9);
      expect(rules.cardIsDue, isTrue);
    });

    test('comes at most twice a day, hours apart', () {
      now = DateTime(2027, 1, 10, 7);
      rules.cardSeen();
      expect(rules.cardIsDue, isFalse);
      now = DateTime(2027, 1, 10, 11);
      expect(rules.cardIsDue, isTrue);
      rules.cardSeen();
      now = DateTime(2027, 1, 10, 23, 59);
      expect(rules.cardIsDue, isFalse);
      now = DateTime(2027, 1, 11, 7);
      expect(rules.cardIsDue, isTrue);
    });

    test('keeps its distance across midnight', () {
      now = DateTime(2027, 1, 10, 23);
      rules.cardSeen();
      now = DateTime(2027, 1, 11, 1);
      expect(rules.cardIsDue, isFalse);
    });
  });

  test('only Supertonic asks for an ad, and only once', () {
    final store = MemoryPreferenceStore({});
    final rules = AdRules(store.read, store.write, now: DateTime.now);
    expect(VoicePack.all.where(rules.asksForAd), [supertonic]);
    rules.unlock(supertonic);
    expect(VoicePack.all.where(rules.asksForAd), isEmpty);
  });

  group('on Home', () {
    const oldReader = {'first_opened': '2026-12-01T09:00:00.000'};
    Finder tab(String name) => find.widgetWithText(NavigationItem, name);

    Future<void> scrollToEnd(WidgetTester tester) async {
      for (var i = 0; i < 8; i++) {
        await tester.fling(
          find.byType(HomeScreen),
          const Offset(0, -500),
          4000,
        );
        await tester.pumpAndSettle();
      }
    }

    testWidgets('one labelled ad, gone on the next visit', (tester) async {
      final device = FakeDevice()..ads.available = true;
      await pumpApp(tester, device: device, preferences: oldReader);
      // Nothing is fetched for a reader who stays at the top.
      expect(device.ads.cards, isEmpty);
      await scrollToEnd(tester);
      expect(find.text('Advertisement'), findsOneWidget);
      device.ads.cards.single.see();
      await tester.tap(tab('Read'));
      await tester.pumpAndSettle();
      expect(device.ads.cards.single.disposed, isTrue);
      expect(find.text('A shop'), findsNothing);
      await tester.tap(tab('Home'));
      await tester.pumpAndSettle();
      expect(find.text('Advertisement'), findsNothing);

      device.time = device.time.add(const Duration(hours: 5));
      await tester.tap(tab('Read'));
      await tester.pumpAndSettle();
      await tester.tap(tab('Home'));
      await tester.pumpAndSettle();
      expect(find.text('Advertisement'), findsOneWidget);
    });

    testWidgets('leaves no gap when there is none', (tester) async {
      final device = FakeDevice()
        ..ads.available = true
        ..ads.hasCard = false;
      await pumpApp(tester, device: device, preferences: oldReader);
      await scrollToEnd(tester);
      expect(find.text('Advertisement'), findsNothing);
    });

    testWidgets('never for a new reader or on a computer', (tester) async {
      final device = FakeDevice()..ads.available = true;
      await pumpApp(tester, device: device);
      await scrollToEnd(tester);
      expect(device.ads.cards, isEmpty);
      await pumpApp(tester, preferences: oldReader);
      await scrollToEnd(tester);
      expect(find.text('Advertisement'), findsNothing);
    });

    testWidgets('fits a narrow phone with large text', (tester) async {
      final device = FakeDevice()..ads.available = true;
      await pumpApp(
        tester,
        device: device,
        preferences: oldReader,
        size: const Size(320, 640),
        textScale: 2,
      );
      await scrollToEnd(tester);
      expect(find.text('Advertisement'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('the ad for a voice', () {
    Finder watch() =>
        find.bySemanticsLabel('Watch an ad to download Supertonic, 145 MB');
    Finder download() => find.bySemanticsLabel('Download Supertonic, 145 MB');

    Future<FakeDevice> open(
      WidgetTester tester, {
      RewardResult reward = RewardResult.earned,
      bool available = true,
    }) async {
      final device = FakeDevice()
        ..ads.available = available
        ..ads.reward = reward;
      await pumpApp(tester, device: device, size: const Size(390, 3000));
      await tester.tap(find.widgetWithText(NavigationItem, 'Listen'));
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('Voices'));
      await tester.pumpAndSettle();
      return device;
    }

    testWidgets('unlocks it for good', (tester) async {
      final device = await open(tester);
      expect(find.bySemanticsLabel('Download Kristin, 21 MB'), findsOneWidget);
      await tester.tap(watch());
      await tester.pump();
      await tester.pump();
      expect(device.ads.rewardedShown, 1);
      expect(device.packs.arriving, contains(supertonic));
      await tester.tap(find.bySemanticsLabel('Cancel Supertonic'));
      await tester.pumpAndSettle();
      expect(download(), findsOneWidget);
    });

    testWidgets('gives nothing when closed early', (tester) async {
      final device = await open(tester, reward: RewardResult.closed);
      await tester.tap(watch());
      await tester.pumpAndSettle();
      expect(device.packs.arriving, isEmpty);
      expect(find.textContaining('to the end'), findsOneWidget);
      expect(watch(), findsOneWidget);
    });

    testWidgets('is not needed when there is none', (tester) async {
      final device = await open(tester, reward: RewardResult.unavailable);
      await tester.tap(watch());
      await tester.pump();
      await tester.pump();
      expect(device.packs.arriving, contains(supertonic));
    });

    testWidgets('does not exist on a computer', (tester) async {
      await open(tester, available: false);
      expect(watch(), findsNothing);
      expect(download(), findsOneWidget);
    });
  });

  testWidgets('the settings offer the privacy choices where the law does', (
    tester,
  ) async {
    final device = FakeDevice()
      ..ads.available = true
      ..ads.choices = true;
    await pumpApp(tester, device: device);
    await tester.tap(find.widgetWithText(NavigationItem, 'Read'));
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Reading settings'));
    await tester.pumpAndSettle();
    final button = find.text('Change your privacy choices');
    await tester.ensureVisible(button);
    await tester.tap(button);
    expect(device.ads.choicesShown, 1);
  });
}
