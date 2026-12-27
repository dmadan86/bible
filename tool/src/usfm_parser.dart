import 'package:bible_app/bible/chapter.dart';

/// A verse as parsed, with line starts as `(offset in text, level)`.
class ParsedVerse {
  ParsedVerse(this.chapter, this.verse, this.text, this.lines);

  final int chapter;
  final int verse;
  final String text;
  final List<(int, int)> lines;

  /// True when there is nothing to record beyond a single run of prose.
  bool get isPlainProse => lines.length == 1 && lines.single.$2 == 0;
}

class ParsedHeading {
  ParsedHeading(this.chapter, this.verse, this.offset, this.kind, this.text);

  final int chapter;

  /// The heading stands before character [offset] of [verse].
  final int verse;
  final int offset;
  final HeadingKind kind;
  final String text;
}

class ParsedBook {
  ParsedBook(this.code, this.chapterCount, this.verses, this.headings);

  final String code;
  final int chapterCount;
  final List<ParsedVerse> verses;
  final List<ParsedHeading> headings;
}

/// Parses one USFM file as published by eBible.org.
///
/// Notes and cross-references are dropped; the words and punctuation of the
/// text are kept exactly. An unknown line marker is an error, so that a change
/// in the source can never lose text silently.
ParsedBook parseUsfm(String source) => _Parser().parse(source);

const _poetry = {
  'q': 1,
  'q1': 1,
  'q2': 2,
  'q3': 3,
  'q4': 4,
  'qm': 1,
  'qm1': 1,
  'qm2': 2,
  'qc': 1,
  'qr': 1,
};

const _prose = {
  'p', 'm', 'mi', 'pi', 'pi1', 'pi2', 'pc', 'pm', 'pmo', 'pmc', 'pmr', //
  'li', 'li1', 'li2', 'li3',
};

const _headings = {
  'd': HeadingKind.title,
  's': HeadingKind.section,
  's1': HeadingKind.section,
  's2': HeadingKind.section,
  'qa': HeadingKind.section,
  'sp': HeadingKind.speaker,
};

const _ignored = {
  'ide', 'h', 'toc1', 'toc2', 'toc3', 'mt', 'mt1', 'mt2', 'mt3', 'cl', //
  'ip', 'is', 'is1', 'ili', 'r', 'mr', 'ms', 'ms1', 'b',
};

class _Parser {
  static final _note = RegExp(r'\\(f|x) .*?\\\1\*', dotAll: true);
  static final _word = RegExp(r'\\\+?w ([^|\\]*)(?:\|[^\\]*)?\\\+?w\*');
  static final _closing = RegExp(r'\\\+?[a-z]+\d*\*');
  static final _opening = RegExp(r'\\\+?[a-z]+\d* ');
  static final _space = RegExp(r'\s+');
  static final _line = RegExp(r'^\\([a-z]+\d*)(?:\s+(.*))?$');
  static final _verse = RegExp(r'^(\d+)(?:\s+(.*))?$');

  String? _code;
  int _chapter = 0;
  int _number = 0;
  int _level = 0;
  bool _breakPending = false;
  final _text = StringBuffer();
  final _lines = <(int, int)>[];
  final _verses = <ParsedVerse>[];
  final _headingList = <ParsedHeading>[];

  /// Headings whose place is not known until the text after them is read.
  final _waiting = <(HeadingKind, String)>[];

  ParsedBook parse(String source) {
    // Notes can hold line breaks, so they go before the text is split.
    for (final raw in source.replaceAll(_note, '').split('\n')) {
      final line = raw.replaceFirst('\uFEFF', '').trim();
      if (line.isEmpty) continue;
      final match = _line.firstMatch(line);
      if (match == null) {
        if (_chapter > 0) _append(line);
        continue;
      }
      _handle(match[1]!, match[2] ?? '');
    }
    _finishChapter();
    final code = _code;
    if (code == null) throw const FormatException(r'No \id line');
    return ParsedBook(code, _chapter, _verses, _headingList);
  }

  void _handle(String marker, String rest) {
    if (marker == 'id') {
      _code = rest.split(' ').first;
    } else if (marker == 'c') {
      _finishChapter();
      _chapter = int.parse(rest.trim());
    } else if (marker == 'v') {
      _finishVerse();
      final match = _verse.firstMatch(rest);
      if (match == null) throw FormatException('Bad verse: $rest');
      _number = int.parse(match[1]!);
      _append(match[2] ?? '');
    } else if (_poetry[marker] case final level?) {
      _startLine(level, rest);
    } else if (_prose.contains(marker)) {
      _startLine(0, rest);
    } else if (marker == 'nb') {
      _append(rest);
    } else if (_headings[marker] case final kind?) {
      if (_chapter == 0) return;
      final text = _clean(rest);
      if (text.isEmpty) return;
      _waiting.add((kind, text));
      _breakPending = true;
    } else if (!_ignored.contains(marker)) {
      throw FormatException('Unknown USFM marker \\$marker in $_code');
    }
  }

  void _startLine(int level, String rest) {
    _level = level;
    _breakPending = true;
    _append(rest);
  }

  void _append(String raw) {
    final text = _clean(raw);
    if (text.isEmpty) return;
    if (_number == 0) {
      if (_chapter == 0) return;
      throw FormatException('Text outside a verse in $_code $_chapter: $text');
    }
    if (_text.isNotEmpty) _text.write(' ');
    if (_breakPending || _lines.isEmpty) _lines.add((_text.length, _level));
    _breakPending = false;
    _placeHeadings(_number, _text.length);
    _text.write(text);
  }

  void _placeHeadings(int verse, int offset) {
    for (final (kind, text) in _waiting) {
      _headingList.add(ParsedHeading(_chapter, verse, offset, kind, text));
    }
    _waiting.clear();
  }

  void _finishVerse() {
    // Verses left out by a translation carry only a note, so they are empty.
    if (_text.isNotEmpty) {
      _verses.add(ParsedVerse(_chapter, _number, '$_text', [..._lines]));
    }
    _number = 0;
    _text.clear();
    _lines.clear();
  }

  void _finishChapter() {
    _finishVerse();
    if (_waiting.isNotEmpty) _placeHeadings(_verses.last.verse + 1, 0);
  }

  static String _clean(String raw) => raw
      .replaceAllMapped(_word, (match) => match[1]!)
      .replaceAll(_closing, '')
      .replaceAll(_opening, '')
      .replaceAll(_space, ' ')
      .trim();
}
