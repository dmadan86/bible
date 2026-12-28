import 'dart:io';

/// Where eBible.org lists all its translations.
final worldListUrl = Uri.parse(
  'https://ebible.org/Scriptures/translations.csv',
);

/// The rows of a list with a line of headings, by the name of the column.
List<Map<String, String>> readCatalogue(File file) {
  final text = file.readAsStringSync().replaceFirst('\uFEFF', '');
  final rows = <List<String>>[[]];
  final cell = StringBuffer();
  var quoted = false;
  for (var i = 0; i < text.length; i++) {
    final char = text[i];
    if (quoted) {
      if (char != '"') {
        cell.write(char);
      } else if (i + 1 < text.length && text[i + 1] == '"') {
        cell.write(char);
        i++;
      } else {
        quoted = false;
      }
    } else if (char == '"') {
      quoted = true;
    } else if (char == ',' || char == '\n') {
      rows.last.add('$cell'.trim());
      cell.clear();
      if (char == '\n') rows.add([]);
    } else {
      cell.write(char);
    }
  }
  final names = rows.first;
  return [
    for (final row in rows.skip(1))
      if (row.length == names.length) Map.fromIterables(names, row),
  ];
}

/// Whether the app, which shows ads, may pass a translation on. Not when only
/// non-commercial use is allowed, nor when nothing may be changed, as notes are
/// left out. The three that are part of the app are not needed again.
bool isFree(Map<String, String> row) {
  final licence = row['license']!;
  return row['Redistributable'] == 'True' &&
      row['downloadable'] == 'True' &&
      const {
        'Public Domain',
        'Creative Commons Attribution',
        'Creative Commons Attribution Share Alike',
      }.contains(licence) &&
      !const {
        'eng-kjv2006',
        'engwebp',
        'engbsb',
      }.contains(row['translationId']);
}
