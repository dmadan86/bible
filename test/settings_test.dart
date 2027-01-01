import 'dart:convert';
import 'dart:io';

import 'package:bible_app/app/app_info.dart';
import 'package:bible_app/settings/about_screens.dart';
import 'package:bible_app/settings/settings.dart';
import 'package:bible_app/theme/accent_theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/pump_app.dart';

Future<void> _press(WidgetTester tester, Finder button) async {
  await tester.ensureVisible(button);
  await tester.pumpAndSettle();
  await tester.tap(button);
  await tester.pumpAndSettle();
}

final _button = find.bySemanticsLabel('Profile and settings');

void main() {
  test('the version and the sources are told as they are', () {
    expect(
      File('pubspec.yaml').readAsStringSync(),
      contains('version: $appVersion+'),
    );
    final links = jsonDecode(
      File('assets/links/manifest.json').readAsStringSync(),
    ) as Map<String, Object?>;
    expect(links['name'], SourcesScreen.linksName);
    expect(SourcesScreen.linksTerms, startsWith(links['licence']! as String));
  });

  testWidgets('each row tells what is set, and changes it', (tester) async {
    final app = await pumpApp(tester, size: const Size(390, 2000));
    await _press(tester, _button);
    expect(find.text('KJV'), findsOneWidget);
    await _press(tester, find.text('Bible'));
    await _press(tester, find.text('World English Bible'));
    expect(app.read(settingsProvider).translationId, 'web');
    expect(find.text('WEB'), findsOneWidget);

    expect(find.text('Night, 16'), findsOneWidget);
    await _press(tester, find.text('Text and colours'));
    await _press(tester, find.text(AccentTheme.green.label));
    await _press(tester, find.bySemanticsLabel('Larger text'));
    expect(app.read(settingsProvider).accent, AccentTheme.green);
    await tester.tapAt(const Offset(200, 20));
    await tester.pumpAndSettle();
    expect(find.text('Night, 17'), findsOneWidget);
    for (final value in ['Device voice', 'Off', 'None', 'Never']) {
      expect(find.text(value), findsOneWidget, reason: value);
    }
  });

  testWidgets('a tablet scrolls from anywhere', (tester) async {
    await pumpApp(tester, size: const Size(1280, 800));
    await _press(tester, _button);
    final before = tester.getTopLeft(find.text('Voice')).dy;
    await tester.dragFrom(const Offset(1100, 600), const Offset(0, -400));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.text('Voice')).dy, lessThan(before - 100));
  });

  testWidgets('sources and the privacy policy can be read', (tester) async {
    await pumpApp(tester, size: const Size(390, 6000));
    await _press(tester, _button);
    await _press(tester, find.text('Privacy policy'));
    expect(find.text('Your account'), findsOneWidget);
    expect(find.textContaining('##'), findsNothing);
    await _press(tester, find.bySemanticsLabel('Back'));
    await _press(tester, find.text('Sources and licences'));
    for (final name in [
      'King James Version',
      SourcesScreen.linksName,
      'Open-source licences',
    ]) {
      expect(find.text(name), findsOneWidget);
    }
    await _press(tester, find.bySemanticsLabel('Back'));
    expect(find.text('Text and colours'), findsOneWidget);
  });
}
