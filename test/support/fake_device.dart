import 'dart:async';
import 'dart:typed_data';
import 'dart:ui';

import 'package:bible_app/bible/reference.dart';
import 'package:bible_app/device/backup_files.dart';
import 'package:bible_app/device/calendar.dart';
import 'package:bible_app/device/notifications.dart';
import 'package:bible_app/device/sharing.dart';
import 'package:bible_app/user/reminder.dart';

/// Stands in for the system and records what the app asks of it.
class FakeDevice implements Notifications, CalendarApp, Sharing, BackupFiles {
  FakeDevice({this.allow = true, this.failing = false});

  final bool allow;
  final bool failing;

  final taps = StreamController<Reference>();
  final scheduled = <Reminder, String>{};
  final entries = <CalendarEntry>[];
  final sharedTexts = <String>[];
  final sharedImages = <String, Uint8List>{};

  /// Files saved by the app. The last one is what it opens again.
  final files = <String, Uint8List>{};

  @override
  Stream<Reference> get opened => taps.stream;

  @override
  Future<bool> allowed() async => allow;

  @override
  Future<void> schedule(Reminder reminder, {required String text}) async {
    if (failing) throw Exception('no');
    scheduled[reminder] = text;
  }

  @override
  Future<void> cancel(Reminder reminder) async =>
      scheduled.removeWhere((key, _) => key.id == reminder.id);

  @override
  Future<bool> propose(CalendarEntry entry) async {
    if (failing) throw Exception('no');
    entries.add(entry);
    return true;
  }

  @override
  Future<bool> save(Uint8List bytes, {required String name}) async {
    if (failing) throw Exception('no');
    files[name] = bytes;
    return true;
  }

  @override
  Future<Uint8List?> open() async => files.values.lastOrNull;

  @override
  Future<void> text(String text, {required Rect from}) async =>
      sharedTexts.add(text);

  @override
  Future<void> image(
    Uint8List png, {
    required String name,
    required Rect from,
  }) async => sharedImages[name] = png;
}
