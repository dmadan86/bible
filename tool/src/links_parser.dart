import 'package:bible_app/bible/bible_database.dart';
import 'package:bible_app/bible/book.dart';

/// One row of the OpenBible.info cross-reference file, as verse ids.
class ParsedLink {
  const ParsedLink({
    required this.from,
    required this.to,
    required this.toEnd,
    required this.votes,
  });

  final int from;
  final int to;

  /// Last verse of the target. The same as [to] unless it is a passage.
  final int toEnd;
  final int votes;
}

/// Reads the file, strongest links of each verse first. Rows that readers have
/// voted down to zero or below are left out.
List<ParsedLink> parseLinks(Iterable<String> lines) {
  final links = <ParsedLink>[];
  for (final line in lines.skip(1)) {
    if (line.trim().isEmpty) continue;
    final [from, to, votes, ...] = line.split('\t');
    final count = int.parse(votes);
    if (count < 1) continue;
    final ends = to.split('-');
    links.add(
      ParsedLink(
        from: _verseId(from),
        to: _verseId(ends.first),
        toEnd: _verseId(ends.last),
        votes: count,
      ),
    );
  }
  return links..sort((a, b) {
    if (a.from != b.from) return a.from.compareTo(b.from);
    if (a.votes != b.votes) return b.votes.compareTo(a.votes);
    return a.to != b.to ? a.to.compareTo(b.to) : a.toEnd.compareTo(b.toEnd);
  });
}

int _verseId(String text) {
  final [code, chapter, verse] = text.split('.');
  final index = _codes.indexOf(code);
  if (index < 0) throw FormatException('Unknown book', text);
  final book = Book.values[index];
  var number = int.parse(verse);
  // Some editions split the last verse of 3 John in two. Ours do not.
  if (book == Book.thirdJohn && number == 15) number = 14;
  return BibleDatabase.verseId(book, int.parse(chapter), number);
}

/// The file's own book names, in canonical order.
final _codes =
    'Gen Exod Lev Num Deut Josh Judg Ruth 1Sam 2Sam 1Kgs 2Kgs 1Chr 2Chr Ezra '
            'Neh Esth Job Ps Prov Eccl Song Isa Jer Lam Ezek Dan Hos Joel Amos '
            'Obad Jonah Mic Nah Hab Zeph Hag Zech Mal Matt Mark Luke John Acts '
            'Rom 1Cor 2Cor Gal Eph Phil Col 1Thess 2Thess 1Tim 2Tim Titus Phlm '
            'Heb Jas 1Pet 2Pet 1John 2John 3John Jude Rev'
        .split(' ');
