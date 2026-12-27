import 'package:bible_app/bible/book.dart';
import 'package:bible_app/bible/canon.dart';
import 'package:bible_app/bible/reference.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('parses chapters and verses', () {
    expect(Reference.tryParse('PSA.23'), const Reference(Book.psalms, 23));
    expect(
      Reference.tryParse('1pe.2.25'),
      const Reference(Book.firstPeter, 2, 25),
    );
  });

  test('rejects malformed or impossible places', () {
    for (final text in [
      '', 'PSA', 'PSA.', 'PSA.0', 'PSA.151', 'PSA.23.0', 'XYZ.1', //
      'PSA.23.1.2', 'PSA 23', 'PSA.-1',
    ]) {
      expect(Reference.tryParse(text), isNull, reason: text);
    }
  });

  test('text form round-trips', () {
    for (final text in ['GEN.1', 'PSA.119.176', '3JN.1.14']) {
      expect('${Reference.tryParse(text)}', text);
    }
  });

  test('titles read naturally', () {
    expect(const Reference(Book.psalms, 23).title, 'Psalm 23');
    expect(const Reference(Book.john, 3, 16).title, 'John 3:16');
    expect(const Reference(Book.jude, 1).title, 'Jude');
    expect(const Reference(Book.jude, 1, 24).title, 'Jude 24');
  });

  test('canon numbers every chapter once', () {
    expect(Canon.chapterCount, 1189);
    for (var i = 0; i < Canon.chapterCount; i++) {
      expect(Canon.indexOf(Canon.chapterAt(i)), i);
    }
    expect(Canon.chapterAt(1188), const Reference(Book.revelation, 22));
    expect(() => Canon.chapterAt(1189), throwsRangeError);
  });
}
