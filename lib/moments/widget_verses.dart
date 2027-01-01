import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../ads/ad_rules.dart';
import '../content/content_providers.dart';
import '../device/daily_widget.dart';
import '../settings/settings.dart';
import 'moment_text.dart';
import 'moments.dart';

/// Leaves the coming verses with the widget on the home screen, so that it
/// changes without the app being opened.
class WidgetVerses {
  WidgetVerses(this._ref);

  /// After these the widget starts over, until the app is opened again.
  static const days = 30;
  static const _keptKey = 'widget_kept';

  final Ref _ref;

  /// Once a day is enough, unless the Bible or the verses changed.
  Future<void> refresh() async {
    final now = _ref.read(clockProvider)();
    final store = _ref.read(preferenceStoreProvider);
    final basis = [
      now.year,
      now.month,
      now.day,
      _ref.read(settingsProvider).translationId,
      _ref.read(contentProvider).value?.version,
    ].join(' ');
    if (store.read(_keptKey) == basis) return;
    await _ref.read(dailyWidgetProvider).keep(await _coming(now));
    store.write(_keptKey, basis);
  }

  Future<List<WidgetVerse>> _coming(DateTime now) async {
    final moments = await _ref.read(momentsProvider.future);
    final verses = <WidgetVerse>[];
    // The night before today lasts into the small hours.
    for (var day = -1; day < days; day++) {
      DateTime at(int hour, [int later = 0]) =>
          DateTime(now.year, now.month, now.day + day + later, hour);
      final morning = at(Moments.morningStarts);
      final evening = at(Moments.eveningStarts);
      for (final (daily, from, until) in [
        (moments.morning(morning), morning, evening),
        (moments.evening(evening), evening, at(Moments.morningStarts, 1)),
      ]) {
        final moment = await _ref.read(
          momentTextProvider(daily.pick.id).future,
        );
        verses.add(
          WidgetVerse(
            from: from,
            until: until,
            evening: daily.evening,
            special: daily.occasion != null,
            label: daily.occasion ?? daily.label,
            text: moment.text,
            place: moment.place,
            share: moment.passage.signed(moment.translation),
            verse: daily.pick.first,
          ),
        );
      }
    }
    return verses;
  }
}

final widgetVersesProvider = Provider<WidgetVerses>(WidgetVerses.new);

/// Keeps the widget up to date while the app is used.
final widgetPlanner = Provider<void>((ref) {
  if (!ref.watch(dailyWidgetProvider).works) return;
  Timer? wait;
  void plan() {
    wait?.cancel();
    // Not while the app is opening or a page is being turned.
    wait = Timer(const Duration(seconds: 3), () {
      // Next time the app is opened there is another chance.
      ref.read(widgetVersesProvider).refresh().ignore();
    });
  }

  ref
    ..onDispose(() => wait?.cancel())
    ..listen(visitProvider, (_, _) => plan(), fireImmediately: true)
    ..listen(settingsProvider.select((s) => s.translationId), (_, _) => plan())
    ..listen(momentsProvider, (_, _) => plan());
});
