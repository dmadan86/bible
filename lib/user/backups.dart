import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../bible/bible_providers.dart';
import '../device/backup_files.dart';
import '../progress/progress.dart';
import '../settings/settings.dart';
import 'backup.dart';
import 'reading_progress.dart';
import 'reminders.dart';
import 'user_database.dart';
import 'verse_marks.dart';

enum RestoreProblem { notABackup, tooNew, failed }

/// What came back from a backup.
typedef Restored = ({int marks, int reminders, bool remindersRefused});

/// Saves everything the reader has made to a file, and brings it back. The
/// state is the time of the last backup.
class BackupsController extends Notifier<DateTime?> {
  static const _key = 'last_backup';

  @override
  DateTime? build() =>
      DateTime.tryParse(ref.watch(preferenceStoreProvider).read(_key) ?? '');

  /// False when the person changed their mind.
  Future<bool> save() async {
    final now = DateTime.now();
    final day = now.toIso8601String().substring(0, 10);
    final saved = await ref
        .read(backupFilesProvider)
        .save(
          ref.read(userDatabaseProvider).backup().encode(now),
          name: 'bible-backup-$day.json',
        );
    if (saved) {
      ref.read(preferenceStoreProvider).write(_key, now.toIso8601String());
      state = now;
    }
    return saved;
  }

  /// Null when the person changed their mind. Throws a [RestoreProblem].
  Future<Restored?> restore() async {
    final Backup backup;
    final int marks;
    try {
      final bytes = await ref.read(backupFilesProvider).open();
      if (bytes == null) return null;
      backup = Backup.decode(bytes);
      marks = ref.read(userDatabaseProvider).restore(backup);
    } on FormatException {
      throw RestoreProblem.notABackup;
    } on NewerBackupException {
      throw RestoreProblem.tooNew;
    } on Exception {
      throw RestoreProblem.failed;
    }
    ref
      ..invalidate(marksProvider)
      ..invalidate(chaptersReadProvider)
      ..invalidate(readingProgressProvider);
    final (count, refused) = await _restoreReminders(backup);
    return (marks: marks, reminders: count, remindersRefused: refused);
  }

  /// An iPhone keeps 64 at most, and nobody waits for more than this. A file
  /// made to do harm could hold a million.
  static const _mostReminders = 64;

  Future<(int, bool)> _restoreReminders(Backup backup) async {
    final reminders = ref.read(remindersProvider.notifier);
    final here = {
      for (final reminder in ref.read(remindersProvider))
        (reminder.verse, reminder.at),
    };
    final missing = [
      for (final reminder in backup.reminders)
        if (reminder.$2.isAfter(DateTime.now()) && here.add(reminder)) reminder,
    ]..sort((a, b) => a.$2.compareTo(b.$2));
    if (missing.isEmpty) return (0, false);
    final bible = await ref.read(bibleProvider.future);
    var count = 0;
    for (final (verse, at) in missing.take(_mostReminders)) {
      final result = await reminders.add(
        verse,
        at,
        text: bible.verseText(verse) ?? verse.title,
      );
      // Asking again for each of them would only annoy.
      if (result == ReminderResult.notAllowed) return (count, true);
      if (result == ReminderResult.set) count++;
    }
    return (count, count < missing.length);
  }
}

final backupsProvider = NotifierProvider<BackupsController, DateTime?>(
  BackupsController.new,
);
