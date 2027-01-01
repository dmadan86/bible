import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../bible/reference.dart';

/// A verse for the home screen, from one moment until another.
@immutable
class WidgetVerse {
  const WidgetVerse({
    required this.from,
    required this.until,
    required this.evening,
    required this.special,
    required this.label,
    required this.text,
    required this.place,
    required this.share,
    required this.verse,
  });

  /// Both are times on the wall clock, wherever the phone is.
  final DateTime from;
  final DateTime until;
  final bool evening;

  /// Whether it belongs to a special day, such as Christmas.
  final bool special;
  final String label;
  final String text;
  final String place;

  /// What is sent when the verse is shared.
  final String share;
  final Reference verse;

  static String _minute(DateTime time) =>
      time.toIso8601String().substring(0, 'yyyy-MM-ddTHH:mm'.length);

  Map<String, Object> toJson() => {
    'from': _minute(from),
    'until': _minute(until),
    'evening': evening,
    'special': special,
    'label': label,
    'text': text,
    'place': place,
    'share': share,
    'verse': '$verse',
  };
}

/// The verse of the day on the home screen of the phone.
abstract interface class DailyWidget {
  /// Whether this device can have one.
  bool get works;

  /// Leaves the verses of the coming days with the widget.
  Future<void> keep(List<WidgetVerse> verses);

  /// Verses that were tapped there, including the one that started the app.
  Stream<Reference> get opened;

  /// Whether the home screen takes a widget from the app.
  Future<bool> canAdd();

  /// Asks the system to put the widget on the home screen.
  Future<bool> add();
}

/// Android and iPhones have it. On an iPhone only people can put it there.
class DeviceDailyWidget implements DailyWidget {
  DeviceDailyWidget() {
    if (!works) return;
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'tapped') await _take();
    });
    _take().ignore();
  }

  static const _channel = MethodChannel('app.waves.bible/daily_widget');
  final _opened = StreamController<Reference>();

  Future<void> _take() async {
    final verse = await _channel.invokeMethod<String>('take');
    if (verse == null) return;
    if (Reference.tryParse(verse) case final reference?) {
      _opened.add(reference);
    }
  }

  @override
  bool get works => Platform.isAndroid || Platform.isIOS;

  @override
  Future<void> keep(List<WidgetVerse> verses) =>
      _channel.invokeMethod('keep', jsonEncode(verses));

  @override
  Stream<Reference> get opened => _opened.stream;

  @override
  Future<bool> canAdd() async =>
      works && (await _channel.invokeMethod<bool>('canAdd') ?? false);

  @override
  Future<bool> add() async => await _channel.invokeMethod<bool>('add') ?? false;
}

final dailyWidgetProvider = Provider<DailyWidget>((ref) => DeviceDailyWidget());

final canAddWidgetProvider = FutureProvider<bool>(
  (ref) => ref.watch(dailyWidgetProvider).canAdd(),
);
