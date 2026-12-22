import AppIntents
import SwiftUI
import WidgetKit

struct GlanceEntry: TimelineEntry {
  let date: Date
  let word: GlanceWord

  static let sample = GlanceEntry(
    date: Date(),
    word: GlanceWord(
      text: "borrow", inline: "borrow", ipa: "/ˈbɑːroʊ/", pos: "v", mean: "mượn",
      ex: "Can I borrow your pen?", exVi: "Tôi mượn bút của bạn được không?"))
}

struct GlanceProvider: TimelineProvider {
  /// 480 mục x 30 giây = 4 giờ mỗi lần nạp, khoảng 4-6 lần nạp một ngày.
  static let entryCount = 480

  func placeholder(in context: Context) -> GlanceEntry { .sample }

  func getSnapshot(in context: Context, completion: @escaping (GlanceEntry) -> Void) {
    let first = GlanceDeck.load()?.schedule(from: Date(), count: 1).first
    completion(first.map { GlanceEntry(date: $0.date, word: $0.word) } ?? .sample)
  }

  func getTimeline(in context: Context, completion: @escaping (Timeline<GlanceEntry>) -> Void) {
    guard let deck = GlanceDeck.load() else {
      // App chưa mở lần nào; app sẽ tự gọi nạp lại khi có dữ liệu.
      completion(Timeline(entries: [.sample], policy: .never))
      return
    }
    let entries = deck.schedule(from: Date(), count: Self.entryCount)
      .map { GlanceEntry(date: $0.date, word: $0.word) }
    completion(Timeline(entries: entries, policy: .atEnd))
  }
}

struct GlanceView: View {
  @Environment(\.widgetFamily) private var family
  let word: GlanceWord

  var body: some View {
    if family == .accessoryInline {
      Label(word.inline, systemImage: "character.book.closed")
    } else {
      rectangular
    }
  }

  private var rectangular: some View {
    HStack(spacing: 4) {
      VStack(alignment: .leading, spacing: 1) {
        (Text(word.text).bold() + Text(" " + word.ipa))
          .font(.system(size: 14))
          .minimumScaleFactor(0.7)
        Text(word.mean).font(.system(size: 14, weight: .semibold)).minimumScaleFactor(0.7)
        Text(word.ex).font(.system(size: 11)).foregroundStyle(.secondary)
      }
      .lineLimit(1)
      .frame(maxWidth: .infinity, alignment: .leading)
      if #available(iOS 17.0, *) {
        Button(intent: SpeakWordIntent(text: word.text)) {
          Image(systemName: "speaker.wave.2.fill").frame(width: 30, height: 44)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Listen")
      }
    }
  }
}

struct GlanceWidget: Widget {
  var body: some WidgetConfiguration {
    StaticConfiguration(kind: "GlanceWidget", provider: GlanceProvider()) { entry in
      if #available(iOS 17.0, *) {
        GlanceView(word: entry.word).containerBackground(.clear, for: .widget)
      } else {
        GlanceView(word: entry.word)
      }
    }
    .configurationDisplayName("TPEnglishGlance")
    .description("Từ tiếng Anh, đổi mỗi 30 giây.")
    .supportedFamilies([.accessoryInline, .accessoryRectangular])
  }
}

@main
struct GlanceWidgetBundle: WidgetBundle {
  var body: some Widget { GlanceWidget() }
}
