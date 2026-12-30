import '../bible/book.dart';
import '../shell/destination.dart';

/// Screens that open over a tab.
abstract final class AppRoutes {
  static final search = '${Destination.home.path}/search';

  static String settings(Destination from) => '${from.path}/settings';

  static String account(Destination from) => '${settings(from)}/account';

  static String sources(Destination from) => '${settings(from)}/sources';

  static String privacy(Destination from) => '${settings(from)}/privacy';

  static String thread(String id) => '${Destination.home.path}/thread/$id';

  static String topic(String id) => '${Destination.home.path}/topic/$id';

  static String progress(Book book) =>
      '${Destination.home.path}/progress/${book.name}';
}
