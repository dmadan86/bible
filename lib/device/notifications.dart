import 'dart:async';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:timezone/timezone.dart' as tz;

import '../app/app_info.dart';
import '../bible/reference.dart';
import '../moments/daily_notes.dart';
import '../user/reminder.dart';

/// The system's notifications.
abstract interface class Notifications {
  /// Whether the app may notify. Asks if the question is still open.
  Future<bool> allowed();

  Future<void> schedule(Reminder reminder, {required String text});

  Future<void> cancel(Reminder reminder);

  /// Schedules the verses of the coming days in place of those before.
  Future<void> planVerses(List<VerseNote> notes);

  /// Verses whose notification was tapped, including the one that started the
  /// app.
  Stream<Reference> get opened;
}

class DeviceNotifications implements Notifications {
  static const _details = NotificationDetails(
    android: AndroidNotificationDetails(
      'reminders',
      'Reminders',
      channelDescription: 'Verses you asked to be reminded of',
      category: AndroidNotificationCategory.reminder,
      styleInformation: BigTextStyleInformation(''),
    ),
    iOS: DarwinNotificationDetails(presentBadge: false),
    macOS: DarwinNotificationDetails(presentBadge: false),
    windows: WindowsNotificationDetails(),
  );

  static const _dailyDetails = NotificationDetails(
    android: AndroidNotificationDetails(
      'daily',
      'Verse of the day',
      channelDescription: 'A verse in the morning or evening, if you want it',
      category: AndroidNotificationCategory.reminder,
      styleInformation: BigTextStyleInformation(''),
    ),
    iOS: DarwinNotificationDetails(presentBadge: false),
    macOS: DarwinNotificationDetails(presentBadge: false),
    windows: WindowsNotificationDetails(),
  );

  final _plugin = FlutterLocalNotificationsPlugin();
  final _opened = StreamController<Reference>();

  /// Started by the first use, which is `opened` when the app starts.
  late final Future<void> _ready = _start();

  Future<void> _start() async {
    // Permission is asked for with the first reminder, not at start.
    const darwin = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestSoundPermission: false,
      requestBadgePermission: false,
    );
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('ic_notification'),
        iOS: darwin,
        macOS: darwin,
        windows: WindowsInitializationSettings(
          appName: appName,
          appUserModelId: 'app.waves.bible',
          guid: '6f0b2f4e-6c0d-4a57-9d0e-3f5a7c1b8e24',
          groupName: 'reminders',
        ),
      ),
      onDidReceiveNotificationResponse: (response) => _open(response.payload),
    );
    final launch = await _plugin.getNotificationAppLaunchDetails();
    if (launch?.didNotificationLaunchApp ?? false) {
      _open(launch!.notificationResponse?.payload);
    }
  }

  void _open(String? payload) {
    final verse = payload == null ? null : Reference.tryParse(payload);
    if (verse != null) _opened.add(verse);
  }

  @override
  Stream<Reference> get opened {
    // Without notifications the app still reads; setting one reports it.
    _ready.ignore();
    return _opened.stream;
  }

  @override
  Future<bool> allowed() async {
    await _ready;
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    if (android != null) {
      return await android.requestNotificationsPermission() ?? false;
    }
    final ios = _plugin
        .resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin
        >();
    if (ios != null) {
      return await ios.requestPermissions(alert: true, sound: true) ?? false;
    }
    final macos = _plugin
        .resolvePlatformSpecificImplementation<
          MacOSFlutterLocalNotificationsPlugin
        >();
    if (macos != null) {
      return await macos.requestPermissions(alert: true, sound: true) ?? false;
    }
    return true;
  }

  @override
  Future<void> schedule(Reminder reminder, {required String text}) async {
    await _ready;
    await _plugin.zonedSchedule(
      id: reminder.notificationId,
      title: reminder.verse.title,
      body: text,
      payload: '${reminder.verse}',
      // One moment in time, so the zone it is written in does not matter.
      scheduledDate: tz.TZDateTime.from(reminder.at, tz.UTC),
      notificationDetails: _details,
      // May come some minutes late, but needs no alarm permission.
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
    );
  }

  @override
  Future<void> cancel(Reminder reminder) async {
    await _ready;
    await _plugin.cancel(id: reminder.notificationId);
  }

  @override
  Future<void> planVerses(List<VerseNote> notes) async {
    await _ready;
    // They have the first numbers. Those of reminders are random and large.
    // A new one takes the place of an old one with the same number.
    for (final old in await _plugin.pendingNotificationRequests()) {
      if (old.id >= notes.length && old.id < DailyNotesController.most) {
        await _plugin.cancel(id: old.id);
      }
    }
    for (final (id, note) in notes.indexed) {
      await _plugin.zonedSchedule(
        id: id,
        title: note.title,
        body: note.text,
        payload: '${note.verse}',
        scheduledDate: tz.TZDateTime.from(note.at, tz.UTC),
        notificationDetails: _dailyDetails,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      );
    }
  }
}

final notificationsProvider = Provider<Notifications>(
  (ref) => DeviceNotifications(),
);
