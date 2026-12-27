import 'package:flutter/painting.dart';

/// Splits scripture into spans, setting the divine name in small capitals:
/// the sources write it "LORD" or "GOD". Inscriptions printed wholly in
/// capitals ("KING OF KINGS, AND LORD OF LORDS") are left alone.
List<TextSpan> scriptureSpans(String text, TextStyle style) {
  final spans = <TextSpan>[];
  var from = 0;
  for (final match in _divineName.allMatches(text)) {
    if (_endsInCapitals.hasMatch(text.substring(0, match.start)) ||
        _startsInCapitals.hasMatch(text.substring(match.end))) {
      continue;
    }
    spans
      ..add(TextSpan(text: text.substring(from, match.start + 1)))
      ..add(
        TextSpan(
          text: text.substring(match.start + 1, match.end),
          style: TextStyle(
            fontSize: style.fontSize! * 0.8,
            letterSpacing: style.fontSize! * 0.8 * 0.06,
          ),
        ),
      );
    from = match.end;
  }
  if (from < text.length) spans.add(TextSpan(text: text.substring(from)));
  return spans;
}

final _divineName = RegExp(r'\b(?:LORD|GOD)\b');
final _endsInCapitals = RegExp(r'\b[A-Z]{2,}[^\w]*$');
final _startsInCapitals = RegExp(r'^[^\w]*[A-Z]{2,}\b');
