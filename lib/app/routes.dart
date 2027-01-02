import '../bible/book.dart';
import '../mine/marked_screen.dart';
import '../shell/destination.dart';

/// Screens that open over a tab.
abstract final class AppRoutes {
  static final search = '${Destination.home.path}/search';

  static final account = '${Destination.mine.path}/account';

  static final sources = '${Destination.mine.path}/sources';

  static final privacy = '${Destination.mine.path}/privacy';

  static String verses(MarkKind kind) =>
      '${Destination.mine.path}/verses/${kind.name}';

  static String thread(String id) => '${Destination.home.path}/thread/$id';

  static String topic(String id) => '${Destination.home.path}/topic/$id';

  static String progress(Book book) =>
      '${Destination.home.path}/progress/${book.name}';
}
