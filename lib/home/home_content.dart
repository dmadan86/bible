import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../bible/reference.dart';
import 'cover_card.dart';

/// A shelf put together by hand.
class Collection {
  const Collection({required this.title, required this.covers, this.eyebrow});

  factory Collection.fromJson(Map<String, Object?> json) => Collection(
    eyebrow: json['eyebrow'] as String?,
    title: json['title']! as String,
    covers: [
      for (final item
          in (json['items']! as List<Object?>).cast<Map<String, Object?>>())
        Cover(
          place: Reference.tryParse(item['ref']! as String)!,
          label: item['label']! as String,
          lettering: item['big']! as String,
          caption: item['caption']! as String,
          tag: item['tag']! as String,
          meta: '${item['verses']} verses',
          photo: item['photo'] as String?,
        ),
    ],
  );

  final String? eyebrow;
  final String title;
  final List<Cover> covers;
}

/// Invitation to follow one word through the Bible.
class ThreadBanner {
  const ThreadBanner({
    required this.label,
    required this.headline,
    required this.body,
    required this.action,
  });

  factory ThreadBanner.fromJson(Map<String, Object?> json) {
    return ThreadBanner(
      label: json['label']! as String,
      headline: json['headline']! as String,
      body: json['body']! as String,
      action: json['action']! as String,
    );
  }

  final String label;
  final String headline;
  final String body;
  final String action;
}

/// A place on a thread, with the few words that belong to it.
typedef ThreadPlace = ({Reference place, String snippet});

/// One word followed through the Bible.
class Thread {
  const Thread({
    required this.id,
    required this.title,
    required this.banner,
    required this.places,
  });

  factory Thread.fromJson(Map<String, Object?> json) => Thread(
    id: json['id']! as String,
    title: json['title']! as String,
    banner: ThreadBanner.fromJson(json['banner']! as Map<String, Object?>),
    places: [
      for (final place
          in (json['places']! as List<Object?>).cast<Map<String, Object?>>())
        (
          place: Reference.tryParse(place['ref']! as String)!,
          snippet: place['snippet']! as String,
        ),
    ],
  );

  final String id;
  final String title;
  final ThreadBanner banner;
  final List<ThreadPlace> places;
}

Future<List<T>> _load<T>(
  String name,
  T Function(Map<String, Object?> json) parse,
) async {
  final json = jsonDecode(
    await rootBundle.loadString('assets/content/$name.json'),
  ) as Map<String, Object?>;
  return [
    for (final entry in json[name]! as List<Object?>)
      parse(entry! as Map<String, Object?>),
  ];
}

final collectionsProvider = FutureProvider<List<Collection>>(
  (ref) => _load('collections', Collection.fromJson),
);

final threadsProvider = FutureProvider<List<Thread>>(
  (ref) => _load('threads', Thread.fromJson),
);
