import 'package:bible_app/user/migrations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';

Database open() {
  final db = sqlite3.openInMemory();
  addTearDown(db.close);
  return db;
}

List<Object?> shape(Database db) => db
    .select('SELECT name, sql FROM sqlite_schema ORDER BY name')
    .rows
    .toList();

void main() {
  test('every older version ends up the same as a new database', () {
    final fresh = open();
    migrate(fresh);
    expect(fresh.userVersion, userMigrations.length);
    for (var version = 0; version < userMigrations.length; version++) {
      final old = open();
      migrate(old, steps: userMigrations.sublist(0, version));
      expect(old.userVersion, version);
      migrate(old);
      expect(old.userVersion, userMigrations.length);
      expect(shape(old), shape(fresh), reason: 'from version $version');
    }
  });

  test('marks from before dates were kept get the time of their change', () {
    final db = open();
    migrate(db, steps: userMigrations.sublist(0, 2));
    db.execute(
      'INSERT INTO bookmarks '
      '(id, book, chapter, verse, updated_at, device_id) '
      "VALUES ('a', 'JHN', 3, 16, 1234, 'd')",
    );
    migrate(db);
    final row = db.select('SELECT * FROM bookmarks').single;
    expect(row['created_at'], 1234);
    expect(row['look'], isNull);
  });

  test('highlights from before colours keep the accent', () {
    final db = open();
    migrate(db, steps: userMigrations.sublist(0, 4));
    db.execute(
      'INSERT INTO highlights '
      '(id, book, chapter, verse, created_at, updated_at, device_id) '
      "VALUES ('a', 'JHN', 3, 16, 1234, 1234, 'd')",
    );
    migrate(db);
    expect(db.select('SELECT color FROM highlights').single['color'], isNull);
  });

  test('a step that fails leaves nothing behind and is tried again', () {
    final db = open();
    void broken(Database db) {
      db.execute('CREATE TABLE half (id TEXT)');
      throw StateError('stopped');
    }

    expect(
      () => migrate(db, steps: [...userMigrations, broken]),
      throwsStateError,
    );
    expect(db.userVersion, userMigrations.length);
    expect(shape(db).toString(), isNot(contains('half')));
    migrate(
      db,
      steps: [...userMigrations, (db) => db.execute('CREATE TABLE half (a)')],
    );
    expect(db.userVersion, userMigrations.length + 1);
  });

  test('a database from a later version is left alone', () {
    final db = open();
    migrate(db);
    db.userVersion = 99;
    migrate(db);
    expect(db.userVersion, 99);
  });
}
