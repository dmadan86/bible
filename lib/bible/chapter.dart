/// One printed line of a verse.
class VerseLine {
  const VerseLine(this.text, {this.start = 0, this.level = 0});

  final String text;

  /// Offset of this line in the text of the verse.
  final int start;

  /// 0 for prose, 1 and up for lines of poetry (USFM `\q1`, `\q2`, ...).
  final int level;

  bool get isPoetry => level > 0;
}

class Verse {
  const Verse({required this.number, required this.text, required this.lines});

  final int number;
  final String text;
  final List<VerseLine> lines;

  /// [text] for screen readers, without the printed paragraph signs.
  static String spoken(String text) => text.replaceAll(RegExp('¶ ?'), '');
}

enum HeadingKind {
  /// Title that is part of the text, such as "A Psalm of David".
  title,

  /// Heading added by the translators, or a letter in an acrostic poem.
  section,

  /// Speaker label in the Song of Solomon.
  speaker,
}

class Heading {
  const Heading({
    required this.verse,
    this.offset = 0,
    required this.kind,
    required this.text,
  });

  /// The heading stands before character [offset] of [verse]. A closing title
  /// has the number after the last verse.
  final int verse;
  final int offset;
  final HeadingKind kind;
  final String text;
}

class Chapter {
  const Chapter({required this.verses, required this.headings});

  final List<Verse> verses;
  final List<Heading> headings;
}
