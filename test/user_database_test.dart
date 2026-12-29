import 'dart:io';

import 'package:bible_app/bible/book.dart';
import 'package:bible_app/bible/reference.dart';
import 'package:bible_app/user/bookmark.dart';
import 'package:bible_app/user/user_database.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart';

void main() {
  const john3 = Reference(Book.john, 3);
  const john4 = Reference(Book.john, 4);
  const psalm = Reference(Book.psalms, 23);

  test('keeps one place for each book, last read first', () {
    final user = UserDatabase.memory();
    addTearDown(user.close);
    expect(user.recentProgress(), isEmpty);
    user
      ..recordProgress(john3)
      ..recordProgress(psalm)
      ..recordProgress(john4);
    expect(user.recentProgress(), [john4, psalm]);
    expect(user.recentProgress(limit: 1), [john4]);
  });

  test('survives a restart, with what a later sync will need', () {
    final folder = Directory.systemTemp.createTempSync('user_database_test');
    addTearDown(() => folder.deleteSync(recursive: true));
    final path = p.join(folder.path, 'user.sqlite');
    UserDatabase.open(path)
      ..recordProgress(psalm)
      ..close();
    final user = UserDatabase.open(path);
    expect(user.recentProgress(), [psalm]);
    user
      ..recordProgress(john3)
      ..close();

    final db = sqlite3.open(path, mode: OpenMode.readOnly);
    addTearDown(db.close);
    final rows = db.select('SELECT * FROM reading_progress');
    final uuid = matches(
      r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
    );
    expect(rows, hasLength(2));
    for (final row in rows) {
      expect(row['id'], uuid);
      expect(row['device_id'], uuid);
      expect(row['updated_at'], isPositive);
      expect(row['deleted_at'], isNull);
    }
    expect(rows.map((row) => row['id']).toSet(), hasLength(2));
    // Written before and after the restart, by the same device.
    expect(rows.map((row) => row['device_id']).toSet(), hasLength(1));
  });

  test('a database made before verse marks existed is brought up to date', () {
    final folder = Directory.systemTemp.createTempSync('user_database_test');
    addTearDown(() => folder.deleteSync(recursive: true));
    final path = p.join(folder.path, 'user.sqlite');
    UserDatabase.open(path)
      ..recordProgress(psalm)
      ..close();
    sqlite3.open(path)
      ..execute('DROP TABLE highlights; DROP TABLE bookmarks;')
      ..execute('DROP TABLE notes; DROP TABLE reminders;')
      ..execute('DROP TABLE chapters_read;')
      ..userVersion = 1
      ..close();
    final user = UserDatabase.open(path);
    addTearDown(user.close);
    expect(user.recentProgress(), [psalm]);
    user.setHighlight(const Reference(Book.psalms, 23, 4), MarkColor.accent);
    expect(user.marks(), hasLength(1));
  });

  test('a deleted note leaves a mark for sync but none of its text', () {
    final folder = Directory.systemTemp.createTempSync('user_database_test');
    addTearDown(() => folder.deleteSync(recursive: true));
    final path = p.join(folder.path, 'user.sqlite');
    const verse = Reference(Book.john, 3, 16);
    UserDatabase.open(path)
      ..setNote(verse, 'private')
      ..setNote(verse, ' ')
      ..close();
    final db = sqlite3.open(path, mode: OpenMode.readOnly);
    addTearDown(db.close);
    final row = db.select('SELECT * FROM notes').single;
    expect(row['body'], '');
    expect(row['deleted_at'], isPositive);
  });

  test('lists the reminders still to come, soonest first', () {
    final user = UserDatabase.memory();
    addTearDown(user.close);
    const verse = Reference(Book.john, 3, 16);
    final now = DateTime(2027);
    final later = user.addReminder(verse, DateTime(2027, 3));
    final sooner = user.addReminder(verse, DateTime(2027, 2));
    user.addReminder(verse, DateTime(2026));
    expect(user.remindersAfter(now).map((r) => r.id), [sooner.id, later.id]);
    expect(sooner.notificationId, inInclusiveRange(0, 0x7fffffff));
    user.removeReminder(sooner);
    expect(user.remindersAfter(now).single.at, DateTime(2027, 3));
  });
}
