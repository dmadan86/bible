import '../shell/destination.dart';

/// Screens that open over Home.
abstract final class AppRoutes {
  static final search = '${Destination.home.path}/search';

  static String thread(String id) => '${Destination.home.path}/thread/$id';
}
