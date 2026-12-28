/// What a downloaded voice gets to say, in pieces that are made and played one
/// after another. The first sound comes sooner that way.
List<String> piecesOf(String text, {required bool usesWordList}) {
  final plain = inWords(text)
      .replaceAll('’', "'")
      .replaceAll(RegExp('[“”"‘()\\[\\]]'), '')
      .replaceAll(RegExp(r'\s*—\s*'), ', ')
      .replaceAll(RegExp('[-–]'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  final pieces = <String>[];
  var piece = '';
  // A pause fits after these. After a comma only when a piece gets long.
  for (final part in plain.split(RegExp('(?<=[.;:?!,]) '))) {
    if (piece.isNotEmpty) {
      final strong = !piece.endsWith(',');
      if (piece.length + part.length > (strong ? 60 : 160)) {
        pieces.add(piece);
        piece = '';
      }
    }
    piece = piece.isEmpty ? part : '$piece $part';
  }
  if (piece.isNotEmpty) pieces.add(piece);
  return [
    for (final piece in pieces)
      // Without a letter there is nothing to say, and the engine fails.
      if (piece.contains(RegExp('[A-Za-zÆæ]')))
        usesWordList ? piece.toLowerCase() : piece,
  ];
}

const _ones = [
  'zero', 'one', 'two', 'three', 'four', 'five', 'six', 'seven', 'eight', //
  'nine', 'ten', 'eleven', 'twelve', 'thirteen', 'fourteen', 'fifteen',
  'sixteen', 'seventeen', 'eighteen', 'nineteen',
];
const _tens = [
  '', '', 'twenty', 'thirty', 'forty', 'fifty', 'sixty', 'seventy', //
  'eighty', 'ninety',
];

/// Writes numbers such as 603,550 as words.
String inWords(String text) =>
    text.replaceAllMapped(RegExp(r'\d{1,3}(?:,\d{3})+|\d+'), (match) {
      final number = int.tryParse(match[0]!.replaceAll(',', ''));
      return number == null ? match[0]! : _number(number);
    });

String _number(int n) {
  String rest(int size, String name) {
    final left = n % size;
    return '${_number(n ~/ size)} $name${left == 0 ? '' : ' ${_number(left)}'}';
  }

  if (n < 20) return _ones[n];
  if (n < 100) {
    final one = n % 10;
    return _tens[n ~/ 10] + (one == 0 ? '' : ' ${_ones[one]}');
  }
  if (n < 1000) return rest(100, 'hundred');
  if (n < 1000000) return rest(1000, 'thousand');
  return rest(1000000, 'million');
}
