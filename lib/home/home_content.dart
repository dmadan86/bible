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
    required this.start,
  });

  factory ThreadBanner.fromJson(Map<String, Object?> json) {
    final banner = json['banner']! as Map<String, Object?>;
    final first = (json['places']! as List<Object?>).first;
    return ThreadBanner(
      label: banner['label']! as String,
      headline: banner['headline']! as String,
      body: banner['body']! as String,
      action: banner['action']! as String,
      start: Reference.tryParse(
        (first! as Map<String, Object?>)['ref']! as String,
      )!,
    );
  }

  final String label;
  final String headline;
  final String body;
  final String action;

  /// First place on the thread.
  final Reference start;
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

final threadBannersProvider = FutureProvider<List<ThreadBanner>>(
  (ref) => _load('threads', ThreadBanner.fromJson),
);
