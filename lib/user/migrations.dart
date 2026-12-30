import 'package:sqlite3/sqlite3.dart';

/// One step from a version of the user database to the next.
typedef Migration = void Function(Database db);

/// Every step so far, oldest first. The version of a database is the number of
/// steps it has been through, kept by SQLite as `user_version`.
///
/// To change the database, add a step at the end. Never edit, reorder or remove
/// one that has been released, because devices have already been through it. Add
/// tables and columns with a default rather than change or drop them, so that
/// an older version of the app can still open the file.
const List<Migration> userMigrations = [
  _readingProgress,
  _verseMarks,
  _datesAndBookmarkLooks,
  _chaptersRead,
  _highlightColors,
];

/// Brings [db] up to date. Each step is applied whole or not at all, so a
/// device that stops halfway carries on from there the next time.
void migrate(Database db, {List<Migration> steps = userMigrations}) {
  // A database from a later version of the app is left as it is.
  for (var version = db.userVersion; version < steps.length; version++) {
    db.execute('BEGIN IMMEDIATE');
    try {
      steps[version](db);
      db
        ..userVersion = version + 1
        ..execute('COMMIT');
    } on Object {
      db.execute('ROLLBACK');
      rethrow;
    }
  }
}

void _readingProgress(Database db) => db.execute('''
    CREATE TABLE device (id TEXT NOT NULL);
    CREATE TABLE reading_progress (
      id TEXT PRIMARY KEY,
      book TEXT NOT NULL UNIQUE, -- USFM code
      chapter INTEGER NOT NULL,
      verse INTEGER,
      updated_at INTEGER NOT NULL, -- milliseconds since 1970, UTC
      deleted_at INTEGER,
      device_id TEXT NOT NULL
    );
  ''');

void _verseMarks(Database db) {
  const place = '''
    id TEXT PRIMARY KEY,
    book TEXT NOT NULL,
    chapter INTEGER NOT NULL,
    verse INTEGER NOT NULL,
    updated_at INTEGER NOT NULL,
    deleted_at INTEGER,
    device_id TEXT NOT NULL''';
  const once = 'UNIQUE (book, chapter, verse)';
  db.execute('''
    CREATE TABLE highlights ($place, $once);
    CREATE TABLE bookmarks ($place, $once);
    CREATE TABLE notes ($place, body TEXT NOT NULL, $once);
    CREATE TABLE reminders (
      $place,
      remind_at INTEGER NOT NULL -- milliseconds since 1970, UTC
    );
  ''');
}

void _datesAndBookmarkLooks(Database db) => db.execute('''
  ALTER TABLE highlights ADD COLUMN created_at INTEGER NOT NULL DEFAULT 0;
  ALTER TABLE bookmarks ADD COLUMN created_at INTEGER NOT NULL DEFAULT 0;
  ALTER TABLE notes ADD COLUMN created_at INTEGER NOT NULL DEFAULT 0;
  ALTER TABLE bookmarks ADD COLUMN look TEXT; -- colour name or emoji
  UPDATE highlights SET created_at = updated_at;
  UPDATE bookmarks SET created_at = updated_at;
  UPDATE notes SET created_at = updated_at;
''');

void _chaptersRead(Database db) => db.execute('''
  CREATE TABLE chapters_read (
    id TEXT PRIMARY KEY,
    book TEXT NOT NULL,
    chapter INTEGER NOT NULL,
    seen TEXT NOT NULL, -- verses out of how many, such as 1-12,16/31
    updated_at INTEGER NOT NULL,
    deleted_at INTEGER,
    device_id TEXT NOT NULL,
    UNIQUE (book, chapter)
  );
''');

void _highlightColors(Database db) => db.execute('''
  ALTER TABLE highlights ADD COLUMN color TEXT; -- name, or null for the accent
''');
