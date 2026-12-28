import 'dart:io';

import 'package:bible_app/bible/book.dart';
import 'package:bible_app/bible/reference.dart';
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
}
