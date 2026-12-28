import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../bible/reference.dart';
import '../device/notifications.dart';
import 'reminder.dart';
import 'user_database.dart';

enum ReminderResult { set, notAllowed, failed }

/// Reminders still to come, soonest first.
class RemindersController extends Notifier<List<Reminder>> {
  @override
  List<Reminder> build() => _upcoming();

  List<Reminder> _upcoming() =>
      ref.read(userDatabaseProvider).remindersAfter(DateTime.now());

  /// Asks for permission the first time, and keeps the reminder only when the
  /// system has accepted it.
  Future<ReminderResult> add(
    Reference verse,
    DateTime at, {
    required String text,
  }) async {
    final notifications = ref.read(notificationsProvider);
    final database = ref.read(userDatabaseProvider);
    try {
      if (!await notifications.allowed()) return ReminderResult.notAllowed;
      final reminder = database.addReminder(verse, at);
      try {
        await notifications.schedule(reminder, text: text);
      } on Object {
        database.removeReminder(reminder);
        rethrow;
      }
    } on Exception {
      return ReminderResult.failed;
    } on ArgumentError {
      // The chosen minute passed while the system was asking for permission.
      return ReminderResult.failed;
    }
    refresh();
    return ReminderResult.set;
  }

  Future<void> remove(Reminder reminder) async {
    ref.read(userDatabaseProvider).removeReminder(reminder);
    refresh();
    await ref.read(notificationsProvider).cancel(reminder);
  }

  /// Drops the reminders whose time has passed.
  void refresh() => state = _upcoming();
}

final remindersProvider = NotifierProvider<RemindersController, List<Reminder>>(
  RemindersController.new,
);
