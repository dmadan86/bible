import 'dart:convert';
import 'dart:typed_data';

import 'package:meta/meta.dart';

import '../bible/reference.dart';
import '../progress/chapter_read.dart';
import 'bookmark.dart';

/// One highlight, bookmark, note or reading place as it is kept in a backup.
@immutable
class SavedMark {
  const SavedMark(
    this.place, {
    required this.added,
    required this.changed,
    this.value,
  });

  final Reference place;

  /// Milliseconds since 1970, UTC.
  final int added;
  final int changed;

  /// The colour of a highlight, the look of a bookmark or the text of a note.
  final String? value;
}

/// The file was made by a later version of the app.
class NewerBackupException implements Exception {
  const NewerBackupException();
}

/// Everything the reader has made, as one JSON file that people can also read.
@immutable
class Backup {
  const Backup({
    this.highlights = const [],
    this.bookmarks = const [],
    this.notes = const [],
    this.progress = const [],
    this.chaptersRead = const {},
    this.reminders = const [],
  });

  static const _format = 'bible_app backup';
  static const _version = 1;

  /// Psalm 119 is the longest chapter.
  static const _lastVerse = 176;

  final List<SavedMark> highlights;
  final List<SavedMark> bookmarks;
  final List<SavedMark> notes;
  final List<SavedMark> progress;
  final Map<Reference, ChapterRead> chaptersRead;
  final List<(Reference, DateTime)> reminders;

  Uint8List encode(DateTime now) {
    List<Object> rows(List<SavedMark> marks, [String? valueName]) => [
      for (final mark in marks)
        {
          'place': '${mark.place}',
          if (valueName != null && mark.value != null) valueName: mark.value,
          'added': mark.added,
          'changed': mark.changed,
        },
    ];

    return utf8.encode(
      const JsonEncoder.withIndent('  ').convert({
        'format': _format,
        'version': _version,
        'made': now.toUtc().toIso8601String(),
        'highlights': rows(highlights, 'color'),
        'bookmarks': rows(bookmarks, 'look'),
        'notes': rows(notes, 'text'),
        'reading_places': rows(progress),
        'chapters_read': [
          for (final MapEntry(key: place, value: read) in chaptersRead.entries)
            {'place': '$place', 'verses': '$read'},
        ],
        'reminders': [
          for (final (place, at) in reminders)
            {'place': '$place', 'at': at.millisecondsSinceEpoch},
        ],
      }),
    );
  }

  /// Reads a file that could hold anything. Entries that make no sense are left
  /// out. Throws a [FormatException] when it is no backup at all.
  factory Backup.decode(Uint8List bytes) {
    final Object? json = jsonDecode(utf8.decode(bytes));
    if (json is! Map || json['format'] != _format) {
      throw const FormatException('Not a backup of this app');
    }
    final version = json['version'];
    if (version is! int) throw const FormatException('No version');
    if (version > _version) throw const NewerBackupException();

    Iterable<(Reference, Map<Object?, Object?>)> rows(String name) sync* {
      final list = json[name];
      if (list is! List) return;
      for (final row in list) {
        if (row case {'place': final String text}) {
          final place = Reference.tryParse(text);
          if (place != null && (place.verse ?? 1) <= _lastVerse) {
            yield (place, row);
          }
        }
      }
    }

    List<SavedMark> marks(
      String name, {
      String? valueName,
      bool wholeChapters = false,
    }) => [
      for (final (place, row) in rows(name))
        if (wholeChapters || place.verse != null)
          if (row case {'added': final int added, 'changed': final int changed}
              when _isTime(added) && _isTime(changed))
            SavedMark(
              place,
              added: added,
              changed: changed,
              value: switch (row[valueName]) {
                final String value => value,
                _ => null,
              },
            ),
    ];

    return Backup(
      highlights: [
        for (final mark in marks('highlights', valueName: 'color'))
          SavedMark(
            mark.place,
            added: mark.added,
            changed: mark.changed,
            value: MarkColor.parse(mark.value).stored,
          ),
      ],
      bookmarks: [
        for (final mark in marks('bookmarks', valueName: 'look'))
          SavedMark(
            mark.place,
            added: mark.added,
            changed: mark.changed,
            value: BookmarkLook.parse(mark.value).stored,
          ),
      ],
      notes: [
        for (final mark in marks('notes', valueName: 'text'))
          if (mark.value?.trim().isNotEmpty ?? false) mark,
      ],
      progress: marks('reading_places', wholeChapters: true),
      chaptersRead: {
        for (final (place, row) in rows('chapters_read'))
          if (row case {'verses': final String verses})
            place.wholeChapter: ?ChapterRead.parse(verses),
      },
      reminders: [
        for (final (place, row) in rows('reminders'))
          if (place.verse != null)
            if (row case {'at': final int at} when _isTime(at))
              (place, DateTime.fromMillisecondsSinceEpoch(at)),
      ],
    );
  }

  /// Within the range of [DateTime], and not before 1970.
  static bool _isTime(int milliseconds) =>
      milliseconds >= 0 && milliseconds <= 8640000000000000;
}
