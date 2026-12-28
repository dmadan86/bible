import 'dart:convert';
import 'dart:io';

import 'package:add_2_calendar/add_2_calendar.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:url_launcher/url_launcher.dart';

typedef CalendarEntry = ({
  String title,
  String notes,
  DateTime start,
  DateTime end,
});

/// The system's calendar.
abstract interface class CalendarApp {
  /// Shows a new event for the person to change and save. False when it could
  /// not be shown, or was closed without saving where the system tells.
  Future<bool> propose(CalendarEntry entry);
}

/// Phones open their own event screen. Computers open an iCalendar file, which
/// their calendar app then offers to add.
class DeviceCalendar implements CalendarApp {
  @override
  Future<bool> propose(CalendarEntry entry) async {
    if (Platform.isAndroid || Platform.isIOS) {
      return Add2Calendar.addEvent2Cal(
        Event(
          title: entry.title,
          description: entry.notes,
          startDate: entry.start,
          endDate: entry.end,
        ),
      );
    }
    final folder = await getTemporaryDirectory();
    await folder.create(recursive: true);
    final file = File(p.join(folder.path, 'verse.ics'));
    await file.writeAsString(iCalendar(entry, now: DateTime.now()));
    return launchUrl(Uri.file(file.path));
  }
}

/// One event in the iCalendar format, RFC 5545.
String iCalendar(CalendarEntry entry, {required DateTime now}) {
  String time(DateTime time) =>
      '${time.toUtc().toIso8601String().substring(0, 19).replaceAll(RegExp('[-:]'), '')}Z';
  String text(String value) => value
      .replaceAllMapped(RegExp(r'[\\;,]'), (match) => '\\${match[0]}')
      .replaceAll('\n', r'\n');
  return [
    'BEGIN:VCALENDAR',
    'VERSION:2.0',
    'PRODID:-//Bible app//EN',
    'BEGIN:VEVENT',
    'UID:${now.microsecondsSinceEpoch}@bible-app',
    'DTSTAMP:${time(now)}',
    'DTSTART:${time(entry.start)}',
    'DTEND:${time(entry.end)}',
    'SUMMARY:${text(entry.title)}',
    'DESCRIPTION:${text(entry.notes)}',
    'END:VEVENT',
    'END:VCALENDAR',
  ].map((line) => '${_fold(line)}\r\n').join();
}

/// Breaks a line so that none is longer than 75 bytes.
String _fold(String line) {
  final folded = StringBuffer();
  var length = 0;
  for (final rune in line.runes) {
    final character = String.fromCharCode(rune);
    final size = utf8.encode(character).length;
    if (length + size > 75) {
      folded.write('\r\n ');
      length = 1;
    }
    folded.write(character);
    length += size;
  }
  return '$folded';
}

final calendarProvider = Provider<CalendarApp>((ref) => DeviceCalendar());
