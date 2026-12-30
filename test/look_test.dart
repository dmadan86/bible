import 'package:bible_app/settings/settings.dart';
import 'package:bible_app/shell/app_shell.dart';
import 'package:bible_app/shell/navigation_item.dart';
import 'package:bible_app/theme/app_colors.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/pump_app.dart';

void main() {
  AppColors shown(WidgetTester tester) =>
      AppColors.of(tester.element(find.byType(AppShell)));

  testWidgets('starts at night, whatever the device has', (tester) async {
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
    await pumpApp(tester);
    expect(shown(tester).background, AppColors.amber.background);
  });

  testWidgets('day is chosen in the settings, and kept', (tester) async {
    final app = await pumpApp(tester);
    await tester.tap(find.widgetWithText(NavigationItem, 'Read'));
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Reading settings'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Day'));
    await tester.tap(find.text('Day'));
    await tester.pumpAndSettle();
    expect(shown(tester).background, AppColors.amberDay.background);
    expect(app.read(preferenceStoreProvider).read('look'), 'day');
    // The clock and battery stay readable.
    expect(SystemChrome.latestStyle?.statusBarIconBrightness, Brightness.dark);
  });

  testWidgets('follows the device when asked to', (tester) async {
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
    await pumpApp(tester, preferences: {'look': 'device', 'accent': 'green'});
    expect(shown(tester).background, AppColors.greenDay.background);
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    await tester.pumpAndSettle();
    expect(shown(tester).background, AppColors.green.background);
  });
}
