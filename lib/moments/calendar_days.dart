/// Easter Sunday of the western churches (Gauss, as printed by Meeus).
DateTime easter(int year) {
  final a = year % 19;
  final b = year ~/ 100;
  final c = year % 100;
  final d = (19 * a + b - b ~/ 4 - (b - (b + 8) ~/ 25 + 1) ~/ 3 + 15) % 30;
  final e = (32 + 2 * (b % 4) + 2 * (c ~/ 4) - d - c % 4) % 7;
  final f = d + e - 7 * ((a + 11 * d + 22 * e) ~/ 451) + 114;
  return DateTime(year, f ~/ 31, f % 31 + 1);
}

/// Which feast without a fixed date falls on [day], if any.
String? movableDay(DateTime day) {
  final sunday = easter(day.year);
  bool isAfterEaster(int days) {
    final feast = DateTime(sunday.year, sunday.month, sunday.day + days);
    return feast.month == day.month && feast.day == day.day;
  }

  // The nth Sunday of a month falls on its days 7n - 6 to 7n.
  bool isSunday(int month, int nth) =>
      day.month == month &&
      day.weekday == DateTime.sunday &&
      (day.day + 6) ~/ 7 == nth;

  if (isAfterEaster(-2)) return 'good-friday';
  if (isAfterEaster(0)) return 'easter';
  if (isAfterEaster(49)) return 'pentecost';
  if (isSunday(5, 2)) return 'mothers-day';
  if (isSunday(6, 3)) return 'fathers-day';
  return null;
}
