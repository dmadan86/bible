import 'package:bible_app/bible/chapter.dart';

/// A verse as parsed, with line starts as `(offset in text, level)`.
class ParsedVerse {
  ParsedVerse(this.chapter, this.verse, this.last, this.text, this.lines);

  final int chapter;
  final int verse;

  /// The same as [verse], unless a translation joins some: "1-2".
  final int last;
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
  ParsedBook(
    this.code,
    this.name,
    this.chapterCount,
    this.verses,
    this.headings,
    this.leftOut,
  );

  final String code;

  /// What the translation itself calls the book, if it says so.
  final String? name;
  final int chapterCount;
  final List<ParsedVerse> verses;
  final List<ParsedHeading> headings;

  /// Text that is no part of the book, such as the source of a passage. Kept so
  /// that a check can tell it from words that were lost.
  final List<String> leftOut;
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
  'li', 'li1', 'li2', 'li3', 'li4', 'lh', 'lf', 'pi3', 'po', 'p1', 'cls', //
  'tr', 'pr', 'ph', 'ph1', 'ph2', 'ph3', 'lim', 'lim1', 'lim2',
};

const _headings = {
  'd': HeadingKind.title,
  's': HeadingKind.section,
  's1': HeadingKind.section,
  's2': HeadingKind.section,
  's3': HeadingKind.section,
  's4': HeadingKind.section,
  's5': HeadingKind.section,
  'qa': HeadingKind.section,
  'qd': HeadingKind.title,
  'sp': HeadingKind.speaker,
};

const _ignored = {
  'ide', 'h', 'toc1', 'toc2', 'toc3', 'mt', 'mt1', 'mt2', 'mt3', 'cl', //
  'r', 'mr', 'ms', 'ms1', 'ms2', 'ms3', 'b', 'sr', 'usfm', 'rem', 'sts', //
  'mt4', 'mte', 'mte1', 'mte2', 'toca1', 'toca2', 'toca3', 'pb', 'cp', 'cd', //
  'restore', 'lit', 'periph', 'sd', 'sd1', 'sd2', 'im',
};

const _character = {
  'w',
  'nd',
  'add',
  'wj',
  'qt',
  'tl',
  'pn',
  'k',
  'bd',
  'it',
  'em',
  'sc',
  'qs', //
  'bk', 'sls', 'sig', 'dc', 'ord', 'no', 'bdit', 'xt', 'wg', 'wh', 'rb', 'litl',
};

class _Parser {
  // Notes, pictures, and numbers that only an older edition used. Some notes
  // are closed as if they were of another kind.
  static final _note = RegExp(
    r'\\(?:f|fe|ef|x|ex) .*?\\(?:f|fe|ef|x|ex)\*|'
    r'\\(fig|vp|va|ca|rq|fm) .*?\\\1\*',
    dotAll: true,
  );
  static final _word = RegExp(r'\\\+?w ([^|\\]*)(?:\|[^\\]*)?\\\+?w\*');
  static final _closing = RegExp(r'\\\+?[a-z]+\d*\*');
  static final _opening = RegExp(r'\\\+?[a-z]+\d* ');
  static final _space = RegExp(r'\s+');
  static final _line = RegExp(r'^\\([a-z]+\d*)(?:\s+(.*))?$');
  static final _verse = RegExp(
    '^(\\d+)[a-zα-ω]?(?:\u200F?[-\u2013,]\u200F?(\\d+)[a-z]?)*(?:\\s+(.*))?\$',
  );

  /// A Hebrew letter with its name, over a part of Psalm 119.
  static final _acrostic = RegExp(r'^\(?[\u05D0-\u05EA]\)?(?: [A-Z]+\.?)?\s*$');
  static final _letter = RegExp(r'\p{L}', unicode: true);
  static final _cell = RegExp(r'^t[ch][rc]?\d$');

  String? _code;
  String? _name;
  int _chapter = 0;
  int _number = 0;
  int _last = 0;
  int _level = 0;
  bool _breakPending = false;
  final _text = StringBuffer();
  final _lines = <(int, int)>[];
  final _verses = <ParsedVerse>[];
  final _headingList = <ParsedHeading>[];
  final _leftOut = <String>[];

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
    return ParsedBook(code, _name, _chapter, _verses, _headingList, _leftOut);
  }

  void _handle(String marker, String rest) {
    if (marker == 'id') {
      _code = rest.split(' ').first.toUpperCase();
    } else if (marker == 'h' || marker == 'toc2' && _name == null) {
      final name = _clean(rest);
      if (name.isNotEmpty) _name = name;
    } else if (marker == 'c') {
      _finishChapter();
      _chapter = int.parse(rest.trim());
    } else if (marker == 'v') {
      final match = _verse.firstMatch(rest);
      if (match == null) throw FormatException('Bad verse: $rest');
      final number = int.parse(match[1]!);
      // The second half of a verse, "9b", goes on with the first.
      if (number != _number) _finishVerse();
      _number = number;
      _last = int.parse(match[2] ?? match[1]!);
      _append(match[3] ?? '');
    } else if (marker == 'qc' && _acrostic.hasMatch(rest)) {
      _handle('qa', rest);
    } else if (_poetry[marker] case final level?) {
      _startLine(level, rest);
    } else if (_prose.contains(marker)) {
      _startLine(0, rest);
    } else if (marker == 'nb' || _cell.hasMatch(marker)) {
      _append(rest);
    } else if (_headings[marker] case final kind?) {
      if (_chapter == 0) return;
      final text = _clean(rest);
      if (text.isEmpty) return;
      _waiting.add((kind, text));
      _breakPending = true;
    } else if (_character.contains(marker)) {
      // The line starts with a word in a style of its own.
      _append('\\$marker $rest');
    } else if (_ignored.contains(marker) || marker.startsWith('i')) {
      if (_chapter > 0) _leftOut.add(_clean(rest));
    } else {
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
      // Before the first verse: the title of a psalm, or a line that leads in.
      if (!text.contains(_letter)) {
        _leftOut.add(text);
      } else {
        _waiting.add((HeadingKind.title, text));
        _breakPending = true;
      }
      return;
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
      _verses.add(ParsedVerse(_chapter, _number, _last, '$_text', [..._lines]));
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
      // A place where a line may be broken.
      .replaceAll('//', ' ')
      .replaceAll(_space, ' ')
      .trim();
}
