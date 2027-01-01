import Flutter
import UIKit
import WidgetKit

/// Between the app and its widget. See lib/device/daily_widget.dart.
final class DailyVerseLink {
  static let shared = DailyVerseLink()

  private var channel: FlutterMethodChannel?
  /// A verse that was tapped and that the app has not taken yet.
  private var tapped: String?

  func connect(_ messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(
      name: "app.waves.bible/daily_widget", binaryMessenger: messenger)
    channel.setMethodCallHandler { [weak self] call, result in
      switch call.method {
      case "keep":
        // As in ios/DailyVerse/LeftVerses.swift.
        UserDefaults(suiteName: "group.app.waves.bible")?
          .set(call.arguments as? String, forKey: "daily_verses")
        WidgetCenter.shared.reloadAllTimelines()
        result(nil)
      case "take":
        result(self?.tapped)
        self?.tapped = nil
      case "canAdd", "add":
        // Only people can put widgets on an iPhone.
        result(false)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
    self.channel = channel
  }

  /// Takes the address of a verse from the widget, and leaves others alone.
  func open(_ contexts: Set<UIOpenURLContext>) {
    for context in contexts {
      guard
        let parts = URLComponents(url: context.url, resolvingAgainstBaseURL: false),
        parts.scheme == "bible-waves", parts.host == "verse",
        let verse = parts.queryItems?.first(where: { $0.name == "at" })?.value
      else { continue }
      tapped = verse
      channel?.invokeMethod("tapped", arguments: nil)
    }
  }
}
