import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sqlite3/sqlite3.dart';

import '../bible/book.dart';
import '../bible/reference.dart';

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
      Reference(
        Book.fromCode(row['book'] as String)!,
        row['chapter'] as int,
        row['verse'] as int?,
      ),
  ];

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
