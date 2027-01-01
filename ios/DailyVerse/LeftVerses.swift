import Foundation

/// A verse that the app left for the widget. See lib/device/daily_widget.dart.
struct LeftVerse: Decodable {
  /// Times on the wall clock, wherever the phone is. They sort as text.
  let from: String
  let until: String
  let evening: Bool
  /// Whether it belongs to a special day, such as Christmas.
  let special: Bool
  let label: String
  let text: String
  let place: String
  let verse: String
}

/// The verses of the coming weeks, which the widget goes through on its own.
struct LeftVerses {
  static let group = "group.app.waves.bible"
  static let key = "daily_verses"

  /// When the verse changes, as in lib/moments/moments.dart.
  private static let morning = 4
  private static let evening = 18

  let verses: [LeftVerse]
  let calendar: Calendar

  init(json: String?, calendar: Calendar = Calendar(identifier: .gregorian)) {
    verses = json.flatMap { try? JSONDecoder().decode([LeftVerse].self, from: Data($0.utf8)) } ?? []
    self.calendar = calendar
  }

  static func stored() -> LeftVerses {
    LeftVerses(json: UserDefaults(suiteName: group)?.string(forKey: key))
  }

  func isEvening(_ date: Date) -> Bool {
    let hour = calendar.component(.hour, from: date)
    return hour < Self.morning || hour >= Self.evening
  }

  func verse(at date: Date) -> LeftVerse? {
    let time = Self.wallClock(date, calendar)
    return verses.last { $0.from <= time && time < $0.until } ?? again(at: date)
  }

  /// The app was not opened for weeks. Its verses start over, without those of
  /// special days, which belong to their day.
  private func again(at date: Date) -> LeftVerse? {
    let isEvening = isEvening(date)
    let some = verses.filter { $0.evening == isEvening && !$0.special }
    // The small hours are part of the night before.
    guard !some.isEmpty,
      let start = calendar.date(byAdding: .hour, value: -Self.morning, to: date),
      let day = calendar.ordinality(of: .day, in: .era, for: start)
    else { return nil }
    return some[day % some.count]
  }

  /// The next times at which the verse changes.
  func turns(after date: Date, count: Int) -> [Date] {
    var turns: [Date] = []
    var last = date
    while turns.count < count {
      let next = [Self.morning, Self.evening].compactMap {
        calendar.nextDate(
          after: last, matching: DateComponents(hour: $0, minute: 0, second: 0),
          matchingPolicy: .nextTime)
      }.min()
      guard let next else { break }
      turns.append(next)
      last = next
    }
    return turns
  }

  private static func wallClock(_ date: Date, _ calendar: Calendar) -> String {
    let now = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: date)
    return String(
      format: "%04d-%02d-%02dT%02d:%02d", now.year!, now.month!, now.day!, now.hour!, now.minute!)
  }
}
