import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sqlite3/sqlite3.dart';

import '../bible/book.dart';
import '../bible/reference.dart';
import 'reminder.dart';
import 'verse_marks.dart';

/// What the reader has made or done. Kept apart from the Bibles, which can be
/// replaced at any time.
///
/// Every row carries an id, a time of change, a deletion mark and the device it
/// was last changed on, so that a later version can sync it. Places are book,
/// chapter and verse, never tied to a translation.
class UserDatabase {
  UserDatabase.open(String path) : this._(sqlite3.open(path));

  UserDatabase.memory() : this._(sqlite3.openInMemory());

  UserDatabase._(this._db) {
    _db.execute('PRAGMA journal_mode = WAL; PRAGMA synchronous = NORMAL;');
    if (_db.userVersion == 0) {
      _db
        ..execute('''
          BEGIN;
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
        ''')
        ..execute('INSERT INTO device VALUES (?)', [_newId()])
        ..execute('PRAGMA user_version = 1; COMMIT;');
    }
    if (_db.userVersion == 1) {
      const place = '''
        id TEXT PRIMARY KEY,
        book TEXT NOT NULL,
        chapter INTEGER NOT NULL,
        verse INTEGER NOT NULL,
        updated_at INTEGER NOT NULL,
        deleted_at INTEGER,
        device_id TEXT NOT NULL''';
      const once = 'UNIQUE (book, chapter, verse)';
      _db.execute('''
        BEGIN;
        CREATE TABLE highlights ($place, $once);
        CREATE TABLE bookmarks ($place, $once);
        CREATE TABLE notes ($place, body TEXT NOT NULL, $once);
        CREATE TABLE reminders (
          $place,
          remind_at INTEGER NOT NULL -- milliseconds since 1970, UTC
        );
        PRAGMA user_version = 2;
        COMMIT;
      ''');
    }
    _deviceId = _db.select('SELECT id FROM device').single['id'] as String;
  }

  final Database _db;
  late final String _deviceId;
  int _lastChange = 0;

  /// Remembers [place] as where the reader is in its book.
  void recordProgress(Reference place) {
    _db.execute(
      'INSERT INTO reading_progress '
      '(id, book, chapter, verse, updated_at, device_id) '
      'VALUES (?, ?, ?, ?, ?, ?) '
      'ON CONFLICT (book) DO UPDATE SET chapter = excluded.chapter, '
      'verse = excluded.verse, updated_at = excluded.updated_at, '
      'deleted_at = NULL, device_id = excluded.device_id',
      [
        _newId(),
        place.book.code,
        place.chapter,
        place.verse,
        _now(),
        _deviceId,
      ],
    );
  }

  /// The place reached in each book, last read first.
  List<Reference> recentProgress({int limit = 10}) => [
    for (final row in _db.select(
      'SELECT book, chapter, verse FROM reading_progress '
      'WHERE deleted_at IS NULL ORDER BY updated_at DESC LIMIT ?',
      [limit],
    ))
      _place(row),
  ];

  void setHighlighted(Reference verse, bool on) =>
      _setMark('highlights', verse, on);

  void setBookmarked(Reference verse, bool on) =>
      _setMark('bookmarks', verse, on);

  /// Keeps [body] as the note on a verse. An empty note is a deleted one, and
  /// nothing of its text stays behind.
  void setNote(Reference verse, String body) {
    final empty = body.trim().isEmpty;
    final now = _now();
    _db.execute(
      'INSERT INTO notes '
      '(id, book, chapter, verse, body, updated_at, deleted_at, device_id) '
      'VALUES (?, ?, ?, ?, ?, ?, ?, ?) '
      'ON CONFLICT (book, chapter, verse) DO UPDATE SET body = excluded.body, '
      'updated_at = excluded.updated_at, deleted_at = excluded.deleted_at, '
      'device_id = excluded.device_id',
      [
        _newId(),
        ..._columns(verse),
        empty ? '' : body,
        now,
        empty ? now : null,
        _deviceId,
      ],
    );
  }

  /// [table] is always one of the names above, never input.
  void _setMark(String table, Reference verse, bool on) {
    final now = _now();
    _db.execute(
      'INSERT INTO $table '
      '(id, book, chapter, verse, updated_at, deleted_at, device_id) '
      'VALUES (?, ?, ?, ?, ?, ?, ?) '
      'ON CONFLICT (book, chapter, verse) DO UPDATE SET '
      'updated_at = excluded.updated_at, deleted_at = excluded.deleted_at, '
      'device_id = excluded.device_id',
      [_newId(), ..._columns(verse), now, on ? null : now, _deviceId],
    );
  }

  /// Every verse that carries a mark.
  Map<Reference, VerseMarks> marks() {
    final marks = <Reference, VerseMarks>{};
    void collect(String table, VerseMarks Function(VerseMarks, Row) add) {
      for (final row in _db.select(
        'SELECT * FROM $table WHERE deleted_at IS NULL',
      )) {
        final verse = _place(row);
        marks[verse] = add(marks[verse] ?? VerseMarks.none, row);
      }
    }

    collect('highlights', (marks, _) => marks.copyWith(highlighted: true));
    collect('bookmarks', (marks, _) => marks.copyWith(bookmarked: true));
    collect(
      'notes',
      (marks, row) => marks.copyWith(note: row['body'] as String),
    );
    return marks;
  }

  Reminder addReminder(Reference verse, DateTime at) {
    final reminder = Reminder(id: _newId(), verse: verse, at: at);
    _db.execute(
      'INSERT INTO reminders '
      '(id, book, chapter, verse, remind_at, updated_at, device_id) '
      'VALUES (?, ?, ?, ?, ?, ?, ?)',
      [
        reminder.id,
        ..._columns(verse),
        at.millisecondsSinceEpoch,
        _now(),
        _deviceId,
      ],
    );
    return reminder;
  }

  void removeReminder(Reminder reminder) {
    final now = _now();
    _db.execute(
      'UPDATE reminders SET updated_at = ?, deleted_at = ?, device_id = ? '
      'WHERE id = ?',
      [now, now, _deviceId, reminder.id],
    );
  }

  /// Reminders after [now], soonest first.
  List<Reminder> remindersAfter(DateTime now) => [
    for (final row in _db.select(
      'SELECT * FROM reminders '
      'WHERE deleted_at IS NULL AND remind_at > ? ORDER BY remind_at',
      [now.millisecondsSinceEpoch],
    ))
      Reminder(
        id: row['id'] as String,
        verse: _place(row),
        at: DateTime.fromMillisecondsSinceEpoch(row['remind_at'] as int),
      ),
  ];

  static List<Object?> _columns(Reference verse) => [
    verse.book.code,
    verse.chapter,
    verse.verse,
  ];

  static Reference _place(Row row) => Reference(
    Book.fromCode(row['book'] as String)!,
    row['chapter'] as int,
    row['verse'] as int?,
  );

  void close() => _db.close();

  /// The time, moved on where needed so that no two changes share one.
  int _now() =>
      _lastChange = max(DateTime.now().millisecondsSinceEpoch, _lastChange + 1);

  /// A random UUID, version 4.
  static String _newId() {
    final random = Random.secure();
    final bytes = List.generate(16, (_) => random.nextInt(256));
    bytes[6] = bytes[6] & 0x0f | 0x40;
    bytes[8] = bytes[8] & 0x3f | 0x80;
    final hex = [for (final b in bytes) b.toRadixString(16).padLeft(2, '0')];
    return [
      hex.sublist(0, 4),
      hex.sublist(4, 6),
      hex.sublist(6, 8),
      hex.sublist(8, 10),
      hex.sublist(10),
    ].map((part) => part.join()).join('-');
  }
}

/// Replaced in `main` with the database on disk.
final userDatabaseProvider = Provider<UserDatabase>((ref) {
  final database = UserDatabase.memory();
  ref.onDispose(database.close);
  return database;
});
