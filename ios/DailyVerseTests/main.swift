// Checks which verse the widget shows, without a simulator:
// swiftc ios/DailyVerse/LeftVerses.swift ios/DailyVerseTests/main.swift -o check && ./check
import Foundation

var calendar = Calendar(identifier: .gregorian)
calendar.timeZone = TimeZone(identifier: "Europe/Berlin")!

func at(_ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
  calendar.date(
    from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute))!
}

func check(_ condition: Bool, _ what: String) {
  if !condition {
    print("Wrong: \(what)")
    exit(1)
  }
}

func left(_ from: String, _ until: String, _ evening: Bool, _ special: Bool, _ text: String)
  -> String
{
  """
  {"from":"\(from)","until":"\(until)","evening":\(evening),"special":\(special),
  "label":"","text":"\(text)","place":"","share":"","verse":"PSA.23.1"}
  """
}

let json =
  "["
  + [
    left("2026-12-24T04:00", "2026-12-24T18:00", false, false, "morning"),
    left("2026-12-24T18:00", "2026-12-25T04:00", true, false, "evening"),
    left("2026-12-25T04:00", "2026-12-25T18:00", false, true, "christmas"),
  ].joined(separator: ",") + "]"
let verses = LeftVerses(json: json, calendar: calendar)

check(verses.verses.count == 3, "the verses of the app are read")
check(verses.verse(at: at(24, 4))?.text == "morning", "the morning begins at four")
check(verses.verse(at: at(24, 17, 59))?.text == "morning", "the morning lasts until six")
check(verses.verse(at: at(24, 18))?.text == "evening", "the evening begins at six")
check(verses.verse(at: at(25, 3, 59))?.text == "evening", "the night lasts into the small hours")
check(verses.verse(at: at(25, 9))?.text == "christmas", "a special day has its verse")
check(verses.verse(at: at(28, 9))?.text == "morning", "verses start over without special days")
check(verses.verse(at: at(28, 22))?.text == "evening", "an evening gets a verse for the evening")
check(
  verses.turns(after: at(24, 9), count: 3) == [at(24, 18), at(25, 4), at(25, 18)],
  "the verse changes at four and at six")
check(LeftVerses(json: nil).verse(at: at(24, 9)) == nil, "nothing before the app was opened")
check(LeftVerses(json: "no").verse(at: at(24, 9)) == nil, "nothing when it cannot be read")
print("The widget shows the right verses.")
