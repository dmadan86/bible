import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:meta/meta.dart';
import 'package:sentry_flutter/sentry_flutter.dart';

import '../settings/settings.dart';

/// Where crash reports go. Given when a release is built, with
/// `--dart-define=SENTRY_DSN=...`. Without it nothing is ever sent.
const _address = String.fromEnvironment('SENTRY_DSN');

/// Sends crashes to the makers of the app.
abstract interface class CrashReporter {
  /// Whether this build knows where to send them.
  bool get available;

  Future<void> start();

  Future<void> stop();
}

class SentryCrashReporter implements CrashReporter {
  @override
  bool get available => _address.isNotEmpty;

  @override
  Future<void> start() => SentryFlutter.init((options) {
    options.dsn = _address;
    onlyCrashes(options);
  });

  @override
  Future<void> stop() => Sentry.close();
}

/// Turns off everything besides crashes: no visits, taps, timings, pictures,
/// requests or logs.
@visibleForTesting
void onlyCrashes(SentryFlutterOptions options) => options
  ..beforeSend = ((event, _) => withoutWords(event))
  ..beforeBreadcrumb = ((_, _) => null)
  ..maxBreadcrumbs = 0
  // A crash outside of Dart goes out without passing [withoutWords].
  ..enableNativeCrashHandling = false
  ..sendDefaultPii = false
  ..sendClientReports = false
  ..captureFailedRequests = false
  ..recordHttpBreadcrumbs = false
  ..enablePrintBreadcrumbs = false
  ..enableAutoSessionTracking = false
  ..enableAutoNativeBreadcrumbs = false
  ..enableAutoPerformanceTracing = false
  ..enableUserInteractionBreadcrumbs = false
  ..enableUserInteractionTracing = false
  ..enableFramesTracking = false
  ..reportViewHierarchyIdentifiers = false
  ..attachScreenshot = false
  ..attachViewHierarchy = false;

/// Leaves the kind of error and the lines of code it came from. The words of an
/// error can quote what it was about, and that can be somebody's note.
@visibleForTesting
SentryEvent withoutWords(SentryEvent event) {
  for (final exception in event.exceptions ?? const <SentryException>[]) {
    exception.value = null;
    exception.mechanism
      ?..data = null
      ..description = null;
  }
  return event
    ..message = null
    ..user = null
    ..request = null
    ..breadcrumbs = null
    // ignore: deprecated_member_use, something may still fill it
    ..extra = null
    ..serverName = null
    ..contexts.remove('flutter_error_details');
}

final crashReporterProvider = Provider<CrashReporter>(
  (ref) => SentryCrashReporter(),
);

/// Whether the reader has agreed to send crash reports. Off until they do.
class CrashReports extends Notifier<bool> {
  static const _key = 'crash_reports';

  @override
  bool build() => ref.watch(preferenceStoreProvider).read(_key) == 'on';

  /// Starts sending if the reader agreed to it earlier.
  Future<void> resume() async {
    final reporter = ref.read(crashReporterProvider);
    if (state && reporter.available) await reporter.start();
  }

  Future<void> agree({required bool to}) async {
    if (to == state) return;
    state = to;
    ref.read(preferenceStoreProvider).write(_key, to ? 'on' : 'off');
    final reporter = ref.read(crashReporterProvider);
    await (to ? reporter.start() : reporter.stop());
  }
}

final crashReportsProvider = NotifierProvider<CrashReports, bool>(
  CrashReports.new,
);
