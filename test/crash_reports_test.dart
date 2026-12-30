import 'package:bible_app/device/crash_reports.dart';
import 'package:bible_app/settings/preference_store.dart';
import 'package:bible_app/settings/reading_settings_sheet.dart';
import 'package:bible_app/settings/settings.dart';
import 'package:bible_app/theme/app_colors.dart';
import 'package:bible_app/theme/app_theme.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sentry_flutter/sentry_flutter.dart';

class FakeReporter implements CrashReporter {
  FakeReporter({this.available = true});

  @override
  final bool available;
  final calls = <String>[];

  @override
  Future<void> start() async => calls.add('start');

  @override
  Future<void> stop() async => calls.add('stop');
}

void main() {
  test('nothing is sent around the filter', () {
    final options = SentryFlutterOptions();
    onlyCrashes(options);
    expect(options.enableNativeCrashHandling, isFalse);
    expect(options.beforeSend, isNotNull);
  });

  test('a report holds none of the words of an error', () {
    const secret = 'my private note';
    final event = withoutWords(
      SentryEvent(
        message: SentryMessage(secret),
        user: SentryUser(id: secret),
        serverName: secret,
        breadcrumbs: [Breadcrumb(message: secret)],
        exceptions: [
          SentryException(
            type: 'SqliteException',
            value: 'near "x", parameters: $secret',
            mechanism: Mechanism(
              type: 'generic',
              data: {'hint': secret},
              description: secret,
            ),
            stackTrace: SentryStackTrace(
              frames: [SentryStackFrame(function: 'setNote', lineNo: 12)],
            ),
          ),
        ],
      )..contexts['flutter_error_details'] = {'context': secret},
    );
    final sent = event.toJson().toString();
    expect(sent, isNot(contains(secret)));
    expect(sent, contains('SqliteException'));
    expect(sent, contains('setNote'));
  });

  test('nothing besides crashes is collected', () {
    final options = SentryFlutterOptions();
    onlyCrashes(options);
    expect(options.beforeBreadcrumb!(Breadcrumb(), Hint()), isNull);
    expect(options.isTracingEnabled(), isFalse);
    expect(options.replay.sessionSampleRate ?? 0, 0);
    expect(options.replay.onErrorSampleRate ?? 0, 0);
    for (final on in [
      options.sendDefaultPii,
      options.enableAutoSessionTracking,
      options.enableUserInteractionBreadcrumbs,
      options.enablePrintBreadcrumbs,
      options.attachScreenshot,
      options.attachViewHierarchy,
    ]) {
      expect(on, isFalse);
    }
  });

  (ProviderContainer, MemoryPreferenceStore) contain(
    FakeReporter reporter, [
    Map<String, String>? preferences,
  ]) {
    final store = MemoryPreferenceStore(preferences);
    final container = ProviderContainer(
      overrides: [
        preferenceStoreProvider.overrideWithValue(store),
        crashReporterProvider.overrideWithValue(reporter),
      ],
    );
    addTearDown(container.dispose);
    return (container, store);
  }

  test('starts by itself only after the reader has agreed', () async {
    for (final (preferences, available, calls) in [
      (<String, String>{}, true, <String>[]),
      ({'crash_reports': 'off'}, true, <String>[]),
      ({'crash_reports': 'on'}, false, <String>[]),
      ({'crash_reports': 'on'}, true, ['start']),
    ]) {
      final reporter = FakeReporter(available: available);
      final (container, _) = contain(reporter, preferences);
      await container.read(crashReportsProvider.notifier).resume();
      expect(reporter.calls, calls);
    }
  });

  Future<void> openSettings(
    WidgetTester tester,
    ProviderContainer container,
  ) async {
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: buildAppTheme(AppColors.amber),
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => showReadingSettings(context),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  testWidgets('can be turned on and off again', (tester) async {
    final reporter = FakeReporter();
    final (container, store) = contain(reporter);
    await openSettings(tester, container);
    await tester.ensureVisible(find.text('Send'));
    await tester.tap(find.text('Send'));
    await tester.pumpAndSettle();
    expect(store.values['crash_reports'], 'on');
    await tester.tap(find.text("Don't send"));
    await tester.pumpAndSettle();
    expect(store.values['crash_reports'], 'off');
    expect(reporter.calls, ['start', 'stop']);
  });

  testWidgets('is not offered by a build that cannot send', (tester) async {
    final (container, _) = contain(FakeReporter(available: false));
    await openSettings(tester, container);
    expect(find.text('Accent'), findsOneWidget);
    expect(find.text('Crash reports'), findsNothing);
  });
}
