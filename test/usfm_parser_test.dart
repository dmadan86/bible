import 'package:bible_app/bible/chapter.dart';
import 'package:flutter_test/flutter_test.dart';

import '../tool/src/usfm_parser.dart';

ParsedBook parse(String body) => parseUsfm('\\id PSA test\n\\h Psalms\n$body');

void main() {
  test('strips word tags, notes and cross-references', () {
    final verse = parse(r'''
\c 1
\p
\v 1 \w The|strong="H1"\w* \nd \+w LORD|strong="H2"\+w*\nd* \add is\add* near.\f + \fr 1:1 \ft A note
over two lines.\f* Amen\x - \xo 1:1 \xt Gen 1:1\x*.
''').verses.single;
    expect(verse.text, 'The LORD is near. Amen.');
    expect(verse.isPlainProse, isTrue);
  });

  test('keeps punctuation that follows a tagged word', () {
    final verse = parse(
      '\\c 1\n\\p\n\\v 1 his \\w name|strong="H8"\\w*’s sake.',
    );
    expect(verse.verses.single.text, 'his name’s sake.');
  });

  test('records where each poetic line starts and its level', () {
    final verse = parse(r'''
\c 23
\q1
\v 1 The LORD is my shepherd;
\q2 I shall lack nothing.
''').verses.single;
    expect(verse.text, 'The LORD is my shepherd; I shall lack nothing.');
    expect(verse.lines, [(0, 1), (25, 2)]);
    expect(verse.text.substring(25), 'I shall lack nothing.');
  });

  test('a verse that starts mid-paragraph continues the same kind of line', () {
    final verses = parse('\\c 1\n\\q1\n\\v 1 One.\n\\v 2 Two.').verses;
    expect(verses.last.lines, [(0, 1)]);
  });

  test('leaves out verses that hold only a note', () {
    final verses = parse(
      '\\c 1\n\\p\n\\v 1 One.\n\\v 2 \\f + \\ft Omitted.\\f*\n\\v 3 Three.',
    ).verses;
    expect(verses.map((v) => v.verse), [1, 3]);
  });

  test('places headings before, inside and after verses', () {
    final headings = parse(r'''
\c 1
\d A Psalm.
\q1
\v 1 First half.
\sp Friends
\q1 Second half.
\d To the chief singer.
\c 2
\p
\v 1 Next.
''').headings;
    expect(
      [
        for (final h in headings)
          (h.chapter, h.verse, h.offset, h.kind, h.text),
      ],
      [
        (1, 1, 0, HeadingKind.title, 'A Psalm.'),
        (1, 1, 12, HeadingKind.speaker, 'Friends'),
        (1, 2, 0, HeadingKind.title, 'To the chief singer.'),
      ],
    );
  });

  test('refuses a marker it does not know', () {
    expect(() => parse('\\c 1\n\\zz surprise'), throwsFormatException);
  });
}
