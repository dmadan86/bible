import 'dart:convert';

import 'package:flutter/foundation.dart';

/// The file of a translation that is not part of the app.
@immutable
class TranslationDownload {
  const TranslationDownload({required this.bytes, required this.sha256});

  /// Size and checksum of the packed file.
  final int bytes;
  final String sha256;

  String get size => '${(bytes / 1e6).toStringAsFixed(1)} MB';
}

@immutable
class Translation {
  const Translation({
    required this.id,
    required this.abbreviation,
    required this.name,
    required this.sha256,
    this.language = 'English',
    this.nativeLanguage = 'English',
    this.locale = 'en',
    this.rightToLeft = false,
    this.books = 66,
    this.licence = '',
    this.detailsUrl = '',
    this.download,
  });

  /// One that is part of the app.
  factory Translation.fromJson(Map<String, Object?> json) => Translation(
    id: json['id']! as String,
    abbreviation: json['abbreviation']! as String,
    name: json['name']! as String,
    sha256: json['sha256']! as String,
    licence: json['licence']! as String,
    detailsUrl: json['details_url']! as String,
  );

  /// One that can be downloaded, from `assets/bible/world.json`.
  factory Translation.fromCatalogue(Map<String, Object?> json) => Translation(
    id: json['id']! as String,
    abbreviation: json['abbreviation']! as String,
    name: json['name']! as String,
    sha256: json['sha256']! as String,
    language: json['language']! as String,
    nativeLanguage: json['native']! as String,
    locale: json['locale']! as String,
    rightToLeft: json['rtl'] == true,
    books: json['books']! as int,
    licence: json['licence']! as String,
    detailsUrl: json['details_url']! as String,
    download: TranslationDownload(
      bytes: json['bytes']! as int,
      sha256: json['sha256']! as String,
    ),
  );

  final String id;
  final String abbreviation;
  final String name;
  final String sha256;

  /// Name of the language in English, and as its speakers write it.
  final String language;
  final String nativeLanguage;

  /// Language code, such as `ta`.
  final String locale;
  final bool rightToLeft;

  /// How many of the 66 books it has.
  final int books;
  final String licence;
  final String detailsUrl;

  /// Null for a translation that is part of the app.
  final TranslationDownload? download;

  static List<Translation> listFromManifest(String manifest) => [
    for (final json in _translations(manifest)) Translation.fromJson(json),
  ];

  static List<Translation> listFromCatalogue(String catalogue) => [
    for (final json in _translations(catalogue))
      Translation.fromCatalogue(json),
  ];

  static Iterable<Map<String, Object?>> _translations(String json) =>
      ((jsonDecode(json) as Map<String, Object?>)['translations']!
              as List<Object?>)
          .cast();
}
