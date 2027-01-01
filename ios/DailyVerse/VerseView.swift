import SwiftUI

/// The words on the picture, which is dark enough for them.
struct VerseView: View {
  let verse: LeftVerse?
  let isSmall: Bool

  var body: some View {
    VStack(alignment: .leading, spacing: isSmall ? 6 : 8) {
      Text(verse?.label ?? "Verse of the day")
        .font(.caption.weight(.semibold))
        .lineLimit(1)
      Text(verse?.text ?? "Open Bible Waves once to see the verse here.")
        .font(.system(size: isSmall ? 17 : 21, weight: .medium, design: .serif))
        .minimumScaleFactor(0.6)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
      if let verse {
        Text(verse.place)
          .font(.caption.weight(.semibold))
          .lineLimit(1)
          .minimumScaleFactor(0.8)
      }
    }
    .foregroundColor(.white)
    .accessibilityElement(children: .combine)
  }
}
