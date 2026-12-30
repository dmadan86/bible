import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../ads/ad_rules.dart';
import '../bible/reference.dart';
import '../content/content_providers.dart';
import '../device/notifications.dart';
import '../settings/settings.dart';
import '../user/reminders.dart';
import 'moment_text.dart';
import 'moments.dart';

/// A notification with the verse of a morning or an evening.
@immutable
class VerseNote {
  const VerseNote({
    required this.at,
    required this.title,
    required this.text,
    required this.verse,
  });

  final DateTime at;
  final String title;
  final String text;
  final Reference verse;
}

/// When the daily verses are sent, in minutes after midnight. Null is never.
@immutable
class DailyTimes {
  const DailyTimes({this.morning, this.evening});

  static const usualMorning = 7 * 60;
  static const usualEvening = 20 * 60 + 30;

  final int? morning;
  final int? evening;

  bool get any => morning != null || evening != null;
}

class DailyNotesController extends Notifier<DailyTimes> {
  /// iOS keeps 64 notifications of an app. The rest is for reminders.
  static const most = 40;

  Future<void> _planning = Future.value();

  @override
  DailyTimes build() {
    final store = ref.watch(preferenceStoreProvider);
    int? minutes(String key) {
      final value = int.tryParse(store.read(key) ?? '');
      return value == null || value < 0 || value >= 24 * 60 ? null : value;
    }

    return DailyTimes(
      morning: minutes('daily_morning'),
      evening: minutes('daily_evening'),
    );
  }

  /// Turns the verse of the morning or the [evening] on at [minutes], or off.
  Future<ReminderResult> set({
    required bool evening,
    required int? minutes,
  }) async {
    if (minutes != null) {
      try {
        if (!await ref.read(notificationsProvider).allowed()) {
          return ReminderResult.notAllowed;
        }
      } on Exception {
        return ReminderResult.failed;
      }
    }
    final before = state;
    void change(DailyTimes times) {
      state = times;
      ref.read(preferenceStoreProvider)
        ..write('daily_morning', '${times.morning ?? ''}')
        ..write('daily_evening', '${times.evening ?? ''}');
    }

    change(
      evening
          ? DailyTimes(morning: before.morning, evening: minutes)
          : DailyTimes(morning: minutes, evening: before.evening),
    );
    try {
      await plan();
      return ReminderResult.set;
    } on Exception {
      change(before);
      return ReminderResult.failed;
    }
  }

  /// Hands the coming verses to the system, in place of the earlier ones. The
  /// system can't look them up itself, so this is done again at every visit.
  Future<void> plan() {
    final next = _planning.then((_) => _plan());
    _planning = next.then((_) {}, onError: (_) {});
    return next;
  }

  Future<void> _plan() async {
    final basis = _basis();
    final notes = state.any ? await _coming() : const <VerseNote>[];
    await ref.read(notificationsProvider).planVerses(notes);
    ref.read(preferenceStoreProvider).write(_plannedKey, basis);
  }

  static const _plannedKey = 'daily_planned';

  /// Everything the plan depends on.
  String _basis() {
    final now = ref.read(clockProvider)();
    return [
      now.year,
      now.month,
      now.day,
      now.timeZoneOffset.inMinutes,
      state.morning,
      state.evening,
      ref.read(settingsProvider).translationId,
      ref.read(contentProvider).value?.version,
    ].join(' ');
  }

  /// Plans unless that was done today already. Handing dozens of verses to the
  /// system takes a phone long enough to notice.
  Future<void> refresh() async {
    if (!state.any) return;
    if (ref.read(preferenceStoreProvider).read(_plannedKey) == _basis()) return;
    await plan();
  }

  Future<List<VerseNote>> _coming() async {
    final times = state;
    final moments = await ref.read(momentsProvider.future);
    final now = ref.read(clockProvider)();
    final notes = <VerseNote>[];
    for (var day = 0; notes.length < most; day++) {
      final date = DateTime(now.year, now.month, now.day + day);
      for (final (minutes, evening) in [
        (times.morning, false),
        (times.evening, true),
      ]) {
        if (minutes == null || notes.length == most) continue;
        // Counted by the clock on the wall, also where summer time begins.
        final at = DateTime(
          date.year,
          date.month,
          date.day,
          minutes ~/ 60,
          minutes % 60,
        );
        if (!at.isAfter(now)) continue;
        final daily = evening ? moments.evening(date) : moments.morning(date);
        final moment = await ref.read(momentTextProvider(daily.pick.id).future);
        notes.add(
          VerseNote(
            at: at,
            title: [
              daily.occasion ?? daily.label,
              moment.passage.title,
            ].join(' · '),
            text: moment.text,
            verse: daily.pick.first,
          ),
        );
      }
    }
    return notes;
  }
}

final dailyNotesProvider = NotifierProvider<DailyNotesController, DailyTimes>(
  DailyNotesController.new,
);

/// Keeps the coming notifications up to date while the app is used.
final dailyNotesPlanner = Provider<void>((ref) {
  Timer? wait;
  void plan() {
    if (!ref.read(dailyNotesProvider).any) return;
    wait?.cancel();
    // Not while the app is opening or a page is being turned.
    wait = Timer(const Duration(seconds: 5), () {
      // Next time the app is opened there is another chance.
      ref.read(dailyNotesProvider.notifier).refresh().ignore();
    });
  }

  ref
    ..onDispose(() => wait?.cancel())
    ..listen(visitProvider, (_, _) => plan(), fireImmediately: true)
    ..listen(settingsProvider.select((s) => s.translationId), (_, _) => plan())
    ..listen(momentsProvider, (_, _) => plan());
});
