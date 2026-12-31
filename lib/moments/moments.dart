import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../ads/ad_rules.dart';
import '../bible/reference.dart';
import '../content/content_providers.dart';
import 'calendar_days.dart';

/// One or more verses of a chapter, written `PSA.121.1-2`.
@immutable
class VersePick {
  const VersePick(this.id, this.verses);

  factory VersePick.parse(String id) {
    final [place, ...end] = id.split('-');
    final first = Reference.tryParse(place)!;
    final last = end.isEmpty ? first.verse! : int.parse(end.single);
    return VersePick(id, [
      for (var verse = first.verse!; verse <= last; verse++)
        Reference(first.book, first.chapter, verse),
    ]);
  }

  final String id;
  final List<Reference> verses;

  Reference get first => verses.first;
}

/// What Charles Spurgeon wrote about a verse.
@immutable
class PastorWords {
  const PastorWords({required this.text, required this.book});

  factory PastorWords.fromJson(Map<String, Object?> json) =>
      PastorWords(text: json['text']! as String, book: books[json['from']]!);

  static const author = 'Charles Spurgeon';
  static const books = {
    'cheque': 'The Cheque Book of the Bank of Faith',
    'am': 'Morning by Morning',
    'pm': 'Evening by Evening',
  };

  final String text;
  final String book;
}

/// Verses for one situation in life.
class Topic {
  const Topic({
    required this.id,
    required this.title,
    required this.line,
    required this.verses,
  });

  factory Topic.fromJson(Map<String, Object?> json) => Topic(
    id: json['id']! as String,
    title: json['title']! as String,
    line: json['line']! as String,
    verses: _picks(json['verses']),
  );

  final String id;
  final String title;
  final String line;
  final List<VersePick> verses;
}

/// The verse of a morning or an evening.
@immutable
class DailyVerse {
  const DailyVerse({
    required this.pick,
    required this.evening,
    this.occasion,
    this.words,
  });

  final VersePick pick;
  final bool evening;

  /// The name of a special day, such as "Christmas Day".
  final String? occasion;
  final PastorWords? words;

  String get label => evening ? 'Verse for tonight' : 'Verse of the day';
}

List<VersePick> _picks(Object? json) => [
  for (final id in json! as List<Object?>) VersePick.parse(id! as String),
];

/// The verses put together for each day and for moments of life.
class Moments {
  Moments.fromJson(Map<String, Object?> json)
    : _days = {
        for (final MapEntry(:key, :value)
            in (json['days']! as Map<String, Object?>).entries)
          key: VersePick.parse(value! as String),
      },
      _occasions = (json['occasions']! as Map<String, Object?>).cast(),
      _movable = {
        for (final MapEntry(:key, :value)
            in (json['movable']! as Map<String, Object?>).entries)
          key: (value! as Map<String, Object?>).cast(),
      },
      _evenings = _picks(json['evenings']),
      topics = [
        for (final topic in json['topics']! as List<Object?>)
          Topic.fromJson(topic! as Map<String, Object?>),
      ],
      _words = {
        for (final MapEntry(:key, :value)
            in (json['words']! as Map<String, Object?>).entries)
          key: PastorWords.fromJson(value! as Map<String, Object?>),
      } {
    if (_days.length != 366 || _evenings.length < 2) {
      throw const FormatException('Days without a verse');
    }
  }

  final Map<String, VersePick> _days;
  final Map<String, String> _occasions;
  final Map<String, Map<String, String>> _movable;
  final List<VersePick> _evenings;
  final List<Topic> topics;
  final Map<String, PastorWords> _words;

  PastorWords? wordsOn(VersePick pick) => _words[pick.id];

  DailyVerse morning(DateTime day) {
    if (_movable[movableDay(day)] case final special?) {
      final pick = VersePick.parse(special['verse']!);
      return DailyVerse(
        pick: pick,
        evening: false,
        occasion: special['name'],
        words: wordsOn(pick),
      );
    }
    String two(int number) => '$number'.padLeft(2, '0');
    final key = '${two(day.month)}-${two(day.day)}';
    final pick = _days[key]!;
    return DailyVerse(
      pick: pick,
      evening: false,
      occasion: _occasions[key],
      words: wordsOn(pick),
    );
  }

  /// The evenings follow their own list, which starts again every two months.
  DailyVerse evening(DateTime day) {
    final number =
        DateTime.utc(day.year, day.month, day.day).millisecondsSinceEpoch ~/
        Duration.millisecondsPerDay;
    var pick = _evenings[number % _evenings.length];
    if (pick.first == morning(day).pick.first) {
      pick = _evenings[(number + _evenings.length ~/ 2) % _evenings.length];
    }
    return DailyVerse(pick: pick, evening: true, words: wordsOn(pick));
  }

  /// What belongs to this moment. The small hours are part of the night.
  DailyVerse at(DateTime now) => now.hour < morningStarts
      ? evening(DateTime(now.year, now.month, now.day - 1))
      : now.hour >= eveningStarts
      ? evening(now)
      : morning(now);

  /// The widget of Android has the same hours, in DailyWidget.kt.
  static const morningStarts = 4;
  static const eveningStarts = 18;
}

final momentsProvider = FutureProvider<Moments>(
  (ref) async => (await ref.watch(contentProvider.future)).moments,
);

/// The time the app was last opened or returned to.
class _Visit extends Notifier<DateTime> {
  @override
  DateTime build() {
    final now = ref.watch(clockProvider);
    final listener = AppLifecycleListener(onResume: () => state = now());
    ref.onDispose(listener.dispose);
    return now();
  }
}

final visitProvider = NotifierProvider<_Visit, DateTime>(_Visit.new);

final dailyVerseProvider = Provider<DailyVerse?>((ref) {
  final moments = ref.watch(momentsProvider).value;
  return moments?.at(ref.watch(visitProvider));
});
