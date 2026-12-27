/// Kind of book, used for cover colours and labels.
enum Section { law, history, poetry, prophet, gospel, acts, letter, revelation }

/// The 66 books, in canonical order.
enum Book {
  genesis('GEN', 'Genesis', Section.law, 50),
  exodus('EXO', 'Exodus', Section.law, 40),
  leviticus('LEV', 'Leviticus', Section.law, 27),
  numbers('NUM', 'Numbers', Section.law, 36),
  deuteronomy('DEU', 'Deuteronomy', Section.law, 34),
  joshua('JOS', 'Joshua', Section.history, 24),
  judges('JDG', 'Judges', Section.history, 21),
  ruth('RUT', 'Ruth', Section.history, 4),
  firstSamuel('1SA', '1 Samuel', Section.history, 31),
  secondSamuel('2SA', '2 Samuel', Section.history, 24),
  firstKings('1KI', '1 Kings', Section.history, 22),
  secondKings('2KI', '2 Kings', Section.history, 25),
  firstChronicles('1CH', '1 Chronicles', Section.history, 29),
  secondChronicles('2CH', '2 Chronicles', Section.history, 36),
  ezra('EZR', 'Ezra', Section.history, 10),
  nehemiah('NEH', 'Nehemiah', Section.history, 13),
  esther('EST', 'Esther', Section.history, 10),
  job('JOB', 'Job', Section.poetry, 42),
  psalms('PSA', 'Psalms', Section.poetry, 150),
  proverbs('PRO', 'Proverbs', Section.poetry, 31),
  ecclesiastes('ECC', 'Ecclesiastes', Section.poetry, 12),
  songOfSolomon('SNG', 'Song of Solomon', Section.poetry, 8),
  isaiah('ISA', 'Isaiah', Section.prophet, 66),
  jeremiah('JER', 'Jeremiah', Section.prophet, 52),
  lamentations('LAM', 'Lamentations', Section.prophet, 5),
  ezekiel('EZK', 'Ezekiel', Section.prophet, 48),
  daniel('DAN', 'Daniel', Section.prophet, 12),
  hosea('HOS', 'Hosea', Section.prophet, 14),
  joel('JOL', 'Joel', Section.prophet, 3),
  amos('AMO', 'Amos', Section.prophet, 9),
  obadiah('OBA', 'Obadiah', Section.prophet, 1),
  jonah('JON', 'Jonah', Section.prophet, 4),
  micah('MIC', 'Micah', Section.prophet, 7),
  nahum('NAM', 'Nahum', Section.prophet, 3),
  habakkuk('HAB', 'Habakkuk', Section.prophet, 3),
  zephaniah('ZEP', 'Zephaniah', Section.prophet, 3),
  haggai('HAG', 'Haggai', Section.prophet, 2),
  zechariah('ZEC', 'Zechariah', Section.prophet, 14),
  malachi('MAL', 'Malachi', Section.prophet, 4),
  matthew('MAT', 'Matthew', Section.gospel, 28),
  mark('MRK', 'Mark', Section.gospel, 16),
  luke('LUK', 'Luke', Section.gospel, 24),
  john('JHN', 'John', Section.gospel, 21),
  acts('ACT', 'Acts', Section.acts, 28),
  romans('ROM', 'Romans', Section.letter, 16),
  firstCorinthians('1CO', '1 Corinthians', Section.letter, 16),
  secondCorinthians('2CO', '2 Corinthians', Section.letter, 13),
  galatians('GAL', 'Galatians', Section.letter, 6),
  ephesians('EPH', 'Ephesians', Section.letter, 6),
  philippians('PHP', 'Philippians', Section.letter, 4),
  colossians('COL', 'Colossians', Section.letter, 4),
  firstThessalonians('1TH', '1 Thessalonians', Section.letter, 5),
  secondThessalonians('2TH', '2 Thessalonians', Section.letter, 3),
  firstTimothy('1TI', '1 Timothy', Section.letter, 6),
  secondTimothy('2TI', '2 Timothy', Section.letter, 4),
  titus('TIT', 'Titus', Section.letter, 3),
  philemon('PHM', 'Philemon', Section.letter, 1),
  hebrews('HEB', 'Hebrews', Section.letter, 13),
  james('JAS', 'James', Section.letter, 5),
  firstPeter('1PE', '1 Peter', Section.letter, 5),
  secondPeter('2PE', '2 Peter', Section.letter, 3),
  firstJohn('1JN', '1 John', Section.letter, 5),
  secondJohn('2JN', '2 John', Section.letter, 1),
  thirdJohn('3JN', '3 John', Section.letter, 1),
  jude('JUD', 'Jude', Section.letter, 1),
  revelation('REV', 'Revelation', Section.revelation, 22);

  const Book(this.code, this.title, this.section, this.chapterCount);

  /// Three-letter USFM code, such as `PSA`.
  final String code;
  final String title;
  final Section section;
  final int chapterCount;

  /// Position in the canon, starting at 1. Also the book id in the databases.
  int get number => index + 1;

  bool get isOldTestament => index < matthew.index;

  static final _byCode = {for (final book in values) book.code: book};

  static Book? fromCode(String code) => _byCode[code.toUpperCase()];

  /// Name for one chapter: "Psalm 23", "John 3", or "Jude" when there is only
  /// one.
  String chapterTitle(int chapter) => switch (this) {
    psalms => 'Psalm $chapter',
    _ when chapterCount == 1 => title,
    _ => '$title $chapter',
  };
}
