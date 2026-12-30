import 'package:flutter/foundation.dart';

import '../home/home_content.dart';
import '../moments/moments.dart';

/// What can be turned off from afar. Nothing can be turned on that a store has
/// not seen.
enum Feature { ads, languages }

/// A few words to all readers, on Home until they close it.
@immutable
class Notice {
  const Notice({
    required this.id,
    required this.title,
    required this.text,
    required this.until,
  });

  factory Notice.fromJson(Map<String, Object?> json) => Notice(
    id: json['id']! as String,
    title: json['title']! as String,
    text: json['text']! as String,
    until: DateTime.parse(json['until']! as String),
  );

  final String id;
  final String title;
  final String text;

  /// The first day on which it is no longer shown.
  final DateTime until;
}

/// A picture that is not in the app itself.
@immutable
class Photo {
  const Photo({required this.sha256, required this.bytes});

  factory Photo.fromJson(Map<String, Object?> json) {
    final sha256 = json['sha256']! as String;
    // It becomes part of an address and a path.
    if (!RegExp(r'^[0-9a-f]{64}$').hasMatch(sha256)) {
      throw FormatException('Not a checksum', sha256);
    }
    return Photo(sha256: sha256, bytes: json['bytes']! as int);
  }

  final String sha256;
  final int bytes;

  String get file => '$sha256.jpg';
}

/// Everything in the app that was put together by hand.
@immutable
class Content {
  const Content({
    required this.version,
    required this.moments,
    required this.collections,
    required this.threads,
    required this.photos,
    required this.off,
    required this.notice,
    this.photoPaths = const {},
  });

  /// Fails when anything is missing, so that nothing incomplete is ever shown.
  factory Content.fromJson(Map<String, Object?> json) => Content(
    version: json['version']! as int,
    moments: Moments.fromJson(json['moments']! as Map<String, Object?>),
    collections: _list(json, 'collections', Collection.fromJson),
    threads: _list(json, 'threads', Thread.fromJson),
    photos: {
      for (final MapEntry(:key, :value)
          in (json['photos'] as Map<String, Object?>? ?? const {}).entries)
        key: Photo.fromJson(value! as Map<String, Object?>),
    },
    off: {
      for (final name in json['off']! as List<Object?>)
        ?Feature.values.asNameMap()[name],
    },
    notice: switch (json['notice']) {
      final Map<String, Object?> notice => Notice.fromJson(notice),
      _ => null,
    },
  );

  Content withPhotoPaths(Map<String, String> paths) => Content(
    version: version,
    moments: moments,
    collections: collections,
    threads: threads,
    photos: photos,
    off: off,
    notice: notice,
    photoPaths: paths,
  );

  static List<T> _list<T>(
    Map<String, Object?> json,
    String name,
    T Function(Map<String, Object?> json) parse,
  ) => [
    for (final entry
        in (json[name]! as Map<String, Object?>)[name]! as List<Object?>)
      parse(entry! as Map<String, Object?>),
  ];

  final int version;
  final Moments moments;
  final List<Collection> collections;
  final List<Thread> threads;

  /// By the name that a cover uses, such as `photos/stars`.
  final Map<String, Photo> photos;

  /// Where those are that did not come with the app.
  final Map<String, String> photoPaths;
  final Set<Feature> off;
  final Notice? notice;
}
