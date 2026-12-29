import 'dart:convert';
import 'dart:io';

import 'package:bible_app/app/app_info.dart';
import 'package:bible_app/settings/about_screens.dart';
import 'package:bible_app/settings/settings.dart';
import 'package:bible_app/shell/navigation_item.dart';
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

  testWidgets('settings change the app at once, and lead back to the tab', (
    tester,
  ) async {
    final app = await pumpApp(tester, size: const Size(390, 2000));
    for (final tab in ['Mine', 'Home']) {
      await _press(tester, find.widgetWithText(NavigationItem, tab));
      await _press(tester, _button);
      final accent = tab == 'Mine' ? AccentTheme.green : AccentTheme.amber;
      await _press(tester, find.text(accent.label));
      expect(app.read(settingsProvider).accent, accent);
      await _press(tester, find.text('WEB'));
      expect(app.read(settingsProvider).translationId, 'web');
      await _press(tester, find.bySemanticsLabel('Back'));
      expect(find.text(tab), findsNWidgets(2));
      expect(find.text('Accent'), findsNothing);
    }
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
    expect(find.text('Accent'), findsOneWidget);
  });
}
