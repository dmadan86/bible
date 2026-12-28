import 'package:meta/meta.dart';

import '../bible/reference.dart';

/// A verse to be reminded of at a set time.
@immutable
class Reminder {
  const Reminder({required this.id, required this.verse, required this.at});

  final String id;
  final Reference verse;
  final DateTime at;

  /// Number the system knows the notification by, taken from the random [id].
  int get notificationId => int.parse(id.substring(0, 8), radix: 16) >> 1;
}
