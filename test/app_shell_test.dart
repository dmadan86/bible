import 'package:bible_app/app/app.dart';
import 'package:bible_app/settings/settings.dart';
import 'package:bible_app/shell/breakpoints.dart';
import 'package:bible_app/shell/navigation_item.dart';
import 'package:bible_app/theme/accent_theme.dart';
import 'package:bible_app/theme/app_colors.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/pump_app.dart';

List<String> navigationLabels(WidgetTester tester) => [
  for (final item in tester.widgetList<NavigationItem>(
    find.byType(NavigationItem),
  ))
    item.destination.label,
];

String selectedLabel(WidgetTester tester) => tester
    .widgetList<NavigationItem>(find.byType(NavigationItem))
    .singleWhere((item) => item.selected)
    .destination
    .label;

Finder navigationItem(String label) =>
    find.widgetWithText(NavigationItem, label);

void main() {
  test('breakpoints match the brief', () {
    expect(ScreenSize.fromWidth(599), ScreenSize.compact);
    expect(ScreenSize.fromWidth(600), ScreenSize.medium);
    expect(ScreenSize.fromWidth(1099), ScreenSize.medium);
    expect(ScreenSize.fromWidth(1100), ScreenSize.expanded);
  });

  testWidgets('phone has four tabs along the bottom', (tester) async {
    await pumpApp(tester, size: phone);
    expect(navigationLabels(tester), ['Home', 'Read', 'Listen', 'Mine']);
    expect(tester.getTopLeft(navigationItem('Home')).dy, greaterThan(700));
  });

  testWidgets('tablet has the same four in a 76 px rail', (tester) async {
    await pumpApp(tester, size: tablet);
    expect(navigationLabels(tester), hasLength(4));
    expect(tester.getRect(navigationItem('Mine')).right, lessThan(76));
  });

  testWidgets('desktop rail adds Write', (tester) async {
    await pumpApp(tester, size: desktop);
    expect(navigationLabels(tester), [
      'Home',
      'Read',
      'Write',
      'Listen',
      'Mine',
    ]);
  });

  testWidgets('every destination opens its own screen', (tester) async {
    await pumpApp(tester, size: desktop);
    for (final label in navigationLabels(tester)) {
      await tester.tap(navigationItem(label));
      await tester.pumpAndSettle();
      expect(selectedLabel(tester), label);
      // Once in the rail and once as the visible screen title.
      // Read and Listen show the name of the chapter instead.
      if (!{'Read', 'Listen'}.contains(label)) {
        expect(find.text(label), findsNWidgets(2));
      }
    }
  });

  testWidgets('open tab survives a change of layout', (tester) async {
    await pumpApp(tester, size: phone);
    await tester.tap(navigationItem('Mine'));
    await tester.pumpAndSettle();
    tester.view.physicalSize = desktop;
    await tester.pumpAndSettle();
    expect(selectedLabel(tester), 'Mine');
  });

  testWidgets('switching accent recolours the shell', (tester) async {
    await pumpApp(tester, size: phone);
    Color labelColor() => tester
        .widget<Text>(
          find.descendant(
            of: navigationItem('Home'),
            matching: find.byType(Text),
          ),
        )
        .style!
        .color!;
    expect(labelColor(), AppColors.amber.accent);
    ProviderScope.containerOf(tester.element(find.byType(BibleApp)))
        .read(settingsProvider.notifier)
        .setAccent(AccentTheme.green);
    await tester.pumpAndSettle();
    expect(labelColor(), AppColors.green.accent);
  });

  for (final (name, size) in [
    ('phone', phone),
    ('small phone', const Size(320, 568)),
    ('landscape phone', const Size(844, 390)),
    ('desktop', desktop),
  ]) {
    testWidgets('$name copes with triple text size', (tester) async {
      await pumpApp(tester, size: size, textScale: 3);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('navigation meets tap target and label guidelines', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    for (final size in [phone, desktop]) {
      await pumpApp(tester, size: size);
      await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    }
    expect(
      tester.getSemantics(navigationItem('Home')),
      isSemantics(
        label: 'Home',
        isButton: true,
        isSelected: true,
        hasTapAction: true,
      ),
    );
    handle.dispose();
  });
}
