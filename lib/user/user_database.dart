import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sqlite3/sqlite3.dart';

import '../bible/book.dart';
import '../bible/reference.dart';
import '../progress/chapter_read.dart';
import 'backup.dart';
import 'bookmark.dart';
import 'migrations.dart';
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
    migrate(_db);
    if (_db.select('SELECT 1 FROM device').isEmpty) {
      _db.execute('INSERT INTO device VALUES (?)', [_newId()]);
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

  Map<Reference, ChapterRead> chaptersRead() => {
    for (final row in _db.select(
      'SELECT book, chapter, seen FROM chapters_read WHERE deleted_at IS NULL',
    ))
      if (ChapterRead.parse(row['seen'] as String) case final read?)
        Reference(Book.fromCode(row['book'] as String)!, row['chapter'] as int):
            read,
  };

  void setChapterRead(Reference chapter, ChapterRead read) => _db.execute(
    'INSERT INTO chapters_read '
    '(id, book, chapter, seen, updated_at, device_id) '
    'VALUES (?, ?, ?, ?, ?, ?) '
    'ON CONFLICT (book, chapter) DO UPDATE SET seen = excluded.seen, '
    'updated_at = excluded.updated_at, deleted_at = NULL, '
    'device_id = excluded.device_id',
    [_newId(), chapter.book.code, chapter.chapter, '$read', _now(), _deviceId],
  );

  void setHighlighted(Reference verse, bool on) =>
      _setMark('highlights', verse, on: on);

  void setBookmark(Reference verse, BookmarkLook look) =>
      _setMark('bookmarks', verse, on: true, value: look.stored);

  void removeBookmark(Reference verse) =>
      _setMark('bookmarks', verse, on: false);

  /// Keeps [body] as the note on a verse. An empty note is a deleted one, and
  /// nothing of its text stays behind.
  void setNote(Reference verse, String body) {
    final empty = body.trim().isEmpty;
    _setMark('notes', verse, on: !empty, value: empty ? '' : body);
  }

  /// The tables of marks, and what each keeps besides the place.
  static const _valueColumns = {
    'highlights': null,
    'bookmarks': 'look',
    'notes': 'body',
  };

  /// [table] is always one of the names above, never input. A mark that is
  /// changed keeps the time it was made, and one made again gets a new one.
  void _setMark(
    String table,
    Reference verse, {
    required bool on,
    String? value,
    int? createdAt,
    int? updatedAt,
  }) {
    final now = _now();
    final column = _valueColumns[table];
    _db.execute(
      'INSERT INTO $table (id, book, chapter, verse, created_at, updated_at, '
      'deleted_at, device_id${column == null ? '' : ', $column'}) '
      'VALUES (?, ?, ?, ?, ?, ?, ?, ?${column == null ? '' : ', ?'}) '
      'ON CONFLICT (book, chapter, verse) DO UPDATE SET '
      'created_at = ${createdAt != null ? 'excluded.created_at' : 'CASE '
                'WHEN deleted_at IS NULL THEN created_at '
                'ELSE excluded.created_at END'}, '
      'updated_at = excluded.updated_at, deleted_at = excluded.deleted_at, '
      'device_id = excluded.device_id'
      '${column == null ? '' : ', $column = excluded.$column'}',
      [
        _newId(),
        ..._columns(verse),
        createdAt ?? now,
        updatedAt ?? now,
        on ? null : now,
        _deviceId,
        if (column != null) value,
      ],
    );
  }

  /// Every verse that carries a mark.
  Map<Reference, VerseMarks> marks() {
    final rows = {
      for (final table in _valueColumns.keys)
        table: {
          for (final row in _db.select(
            'SELECT * FROM $table WHERE deleted_at IS NULL',
          ))
            _place(row): row,
        },
    };
    return {
      for (final verse in {for (final found in rows.values) ...found.keys})
        verse: _marks((table) => rows[table]![verse]),
    };
  }

  VerseMarks marksOn(Reference verse) => _marks(
    (table) => _db
        .select(
          'SELECT * FROM $table WHERE deleted_at IS NULL '
          'AND book = ? AND chapter = ? AND verse = ?',
          _columns(verse),
        )
        .firstOrNull,
  );

  static VerseMarks _marks(Row? Function(String table) rowIn) {
    DateTime? made(Row? row) => row == null
        ? null
        : DateTime.fromMillisecondsSinceEpoch(row['created_at'] as int);
    final highlight = rowIn('highlights');
    final bookmark = rowIn('bookmarks');
    final note = rowIn('notes');
    return VerseMarks(
      highlighted: highlight != null,
      highlightedAt: made(highlight),
      bookmark: bookmark == null
          ? null
          : BookmarkLook.parse(bookmark['look'] as String?),
      bookmarkedAt: made(bookmark),
      note: note?['body'] as String? ?? '',
      notedAt: made(note),
    );
  }

  /// Everything the reader has made, without what was deleted.
  Backup backup() {
    List<SavedMark> saved(String table) => [
      for (final row in _db.select(
        'SELECT * FROM $table WHERE deleted_at IS NULL ORDER BY updated_at',
      ))
        SavedMark(
          _place(row),
          added: row['created_at'] as int,
          changed: row['updated_at'] as int,
          value: switch (_valueColumns[table]) {
            final column? => row[column] as String?,
            null => null,
          },
        ),
    ];
    return Backup(
      highlights: saved('highlights'),
      bookmarks: saved('bookmarks'),
      notes: saved('notes'),
      progress: [
        for (final row in _db.select(
          'SELECT * FROM reading_progress WHERE deleted_at IS NULL '
          'ORDER BY updated_at',
        ))
          SavedMark(
            _place(row),
            added: row['updated_at'] as int,
            changed: row['updated_at'] as int,
          ),
      ],
      chaptersRead: chaptersRead(),
      reminders: [
        for (final reminder in remindersAfter(DateTime.now()))
          (reminder.verse, reminder.at),
      ],
    );
  }

  /// Adds what is in [backup] to what is here, and returns how many marks that
  /// changed. Nothing here is removed. Where both have a mark on a verse, the
  /// one changed last stays. Reminders are left to the caller, since the system
  /// has to accept them.
  int restore(Backup backup) {
    var changes = 0;
    _db.execute('BEGIN');
    try {
      for (final (table, marks) in [
        ('highlights', backup.highlights),
        ('bookmarks', backup.bookmarks),
        ('notes', backup.notes),
      ]) {
        for (final mark in marks) {
          if (_restoreMark(table, mark)) changes++;
        }
      }
      for (final place in backup.progress) {
        _db.execute(
          'INSERT INTO reading_progress '
          '(id, book, chapter, verse, updated_at, device_id) '
          'VALUES (?, ?, ?, ?, ?, ?) '
          'ON CONFLICT (book) DO UPDATE SET chapter = excluded.chapter, '
          'verse = excluded.verse, updated_at = excluded.updated_at, '
          'deleted_at = NULL, device_id = excluded.device_id '
          'WHERE excluded.updated_at > updated_at',
          [
            _newId(),
            ..._columns(place.place),
            min(place.changed, _now()),
            _deviceId,
          ],
        );
      }
      final here = chaptersRead();
      for (final MapEntry(key: chapter, value: read)
          in backup.chaptersRead.entries) {
        // Read on either device is read.
        final both = here[chapter]?.joinedWith(read) ?? read;
        if (both != here[chapter]) setChapterRead(chapter, both);
      }
      _db.execute('COMMIT');
    } on Object {
      _db.execute('ROLLBACK');
      rethrow;
    }
    return changes;
  }

  bool _restoreMark(String table, SavedMark mark) {
    final column = _valueColumns[table];
    final here = _db
        .select(
          'SELECT * FROM $table WHERE book = ? AND chapter = ? AND verse = ?',
          _columns(mark.place),
        )
        .firstOrNull;
    // A clock that ran ahead must not win from every later change.
    final now = _now();
    final changed = min(mark.changed, now);
    final missing = here == null || here['deleted_at'] != null;
    if (!missing) {
      if (column == null || here[column] == mark.value) return false;
      if (changed <= (here['updated_at'] as int)) return false;
    }
    _setMark(
      table,
      mark.place,
      on: true,
      value: mark.value,
      createdAt: min(mark.added, now),
      // Coming back after a deletion is a change of its own.
      updatedAt: here?['deleted_at'] != null ? now : changed,
    );
    return true;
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
