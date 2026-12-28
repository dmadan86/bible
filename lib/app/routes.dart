import '../bible/book.dart';
import '../shell/destination.dart';

/// Screens that open over Home.
abstract final class AppRoutes {
  static final search = '${Destination.home.path}/search';

  static String thread(String id) => '${Destination.home.path}/thread/$id';

  static String progress(Section section) =>
      '${Destination.home.path}/progress/${section.name}';
}
