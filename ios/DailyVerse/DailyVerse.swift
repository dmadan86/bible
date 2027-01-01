import SwiftUI
import WidgetKit

struct VerseEntry: TimelineEntry {
  let date: Date
  let verse: LeftVerse?
  let evening: Bool
}

struct VerseProvider: TimelineProvider {
  private func entry(_ date: Date, _ verses: LeftVerses) -> VerseEntry {
    VerseEntry(date: date, verse: verses.verse(at: date), evening: verses.isEvening(date))
  }

  func placeholder(in context: Context) -> VerseEntry {
    VerseEntry(date: Date(), verse: .sample, evening: false)
  }

  func getSnapshot(in context: Context, completion: @escaping (VerseEntry) -> Void) {
    let now = entry(Date(), .stored())
    // In the list of widgets, before the app was ever opened.
    completion(context.isPreview && now.verse == nil ? placeholder(in: context) : now)
  }

  func getTimeline(in context: Context, completion: @escaping (Timeline<VerseEntry>) -> Void) {
    let verses = LeftVerses.stored()
    let now = Date()
    // A week. Then the system asks again.
    let times = [now] + verses.turns(after: now, count: 14)
    completion(Timeline(entries: times.map { entry($0, verses) }, policy: .atEnd))
  }
}

extension LeftVerse {
  static let sample = LeftVerse(
    from: "", until: "", evening: false, special: false, label: "Verse for today",
    text: "The LORD is my shepherd; I shall not want.", place: "Psalm 23:1 KJV",
    verse: "")
}

struct VerseWidgetView: View {
  @Environment(\.widgetFamily) private var family
  let entry: VerseEntry

  private var picture: some View {
    Image(entry.evening ? "Evening" : "Morning")
      .resizable()
      .scaledToFill()
  }

  private var words: some View {
    VerseView(verse: entry.verse, isSmall: family == .systemSmall)
      // Only the app itself gets this address.
      .widgetURL(entry.verse.flatMap(\.address))
  }

  var body: some View {
    if #available(iOS 17, *) {
      words.containerBackground(for: .widget) { picture }
    } else {
      words.padding(16).background(picture)
    }
  }
}

extension LeftVerse {
  var address: URL? {
    var parts = URLComponents()
    parts.scheme = "bible-waves"
    parts.host = "verse"
    parts.queryItems = [URLQueryItem(name: "at", value: verse)]
    return parts.url
  }
}

@main
struct DailyVerse: Widget {
  var body: some WidgetConfiguration {
    StaticConfiguration(kind: "DailyVerse", provider: VerseProvider()) {
      VerseWidgetView(entry: $0)
    }
    .configurationDisplayName("Verse of the day")
    .description("A verse for the morning, and one for the night.")
    .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
  }
}
