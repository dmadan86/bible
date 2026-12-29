import 'package:flutter/painting.dart';

import '../bible/book.dart';

/// A part of a book that tells one story, with a picture in
/// `assets/scenes` that lights up as it is read.
class Scene {
  const Scene(
    this.title, {
    required this.first,
    required this.last,
    required this.picture,
    required this.color,
  });

  final String title;

  /// Chapters it begins and ends with.
  final int first;
  final int last;
  final String picture;

  /// Colour of its chapters.
  final Color color;

  int get chapterCount => last - first + 1;
}

/// The scenes of a book. Together they hold each chapter once, in order.
class BookScenes {
  const BookScenes({
    required this.cover,
    required this.picture,
    required this.scenes,
  });

  /// Null for a book that has no pictures yet.
  static BookScenes? of(Book book) => _all[book];

  /// On the cover of the book.
  final String cover;

  /// Behind the name of the book.
  final String picture;
  final List<Scene> scenes;

  static const _all = {
    Book.genesis: BookScenes(
      cover: 'genesis-cover',
      picture: 'genesis',
      scenes: [
        Scene(
          'In the garden',
          first: 1,
          last: 5,
          picture: 'genesis-eden',
          color: Color(0xFF9CCB7E),
        ),
        Scene(
          'The flood and the promise',
          first: 6,
          last: 11,
          picture: 'genesis-ark',
          color: Color(0xFF7FB8DE),
        ),
        Scene(
          'As many as the stars',
          first: 12,
          last: 25,
          picture: 'genesis-stars',
          color: Color(0xFFA9A6F0),
        ),
        Scene(
          'A stairway to heaven',
          first: 26,
          last: 36,
          picture: 'genesis-ladder',
          color: Color(0xFFF2B544),
        ),
        Scene(
          'Joseph in Egypt',
          first: 37,
          last: 50,
          picture: 'genesis-joseph',
          color: Color(0xFFE58A5C),
        ),
      ],
    ),
    Book.exodus: BookScenes(
      cover: 'exodus-cover',
      picture: 'exodus',
      scenes: [
        Scene(
          'Out of the river',
          first: 1,
          last: 4,
          picture: 'exodus-river',
          color: Color(0xFF8FC3C9),
        ),
        Scene(
          'Let my people go',
          first: 5,
          last: 12,
          picture: 'exodus-pharaoh',
          color: Color(0xFFE58A5C),
        ),
        Scene(
          'Through the sea',
          first: 13,
          last: 18,
          picture: 'exodus-sea',
          color: Color(0xFF63B9B4),
        ),
        Scene(
          'The mountain on fire',
          first: 19,
          last: 24,
          picture: 'exodus-sinai',
          color: Color(0xFF9DB1EE),
        ),
        Scene(
          'God comes to stay',
          first: 25,
          last: 40,
          picture: 'exodus-tabernacle',
          color: Color(0xFFF2B544),
        ),
      ],
    ),
  };
}
