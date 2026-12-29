import '../bible/book.dart';
import '../shell/destination.dart';

/// Screens that open over a tab.
abstract final class AppRoutes {
  static final search = '${Destination.home.path}/search';

  static final account = '${Destination.mine.path}/account';

  static String thread(String id) => '${Destination.home.path}/thread/$id';

  static String progress(Book book) =>
      '${Destination.home.path}/progress/${book.name}';
}
