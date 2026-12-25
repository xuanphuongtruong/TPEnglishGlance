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

// Ô chữ nhật chỉ khoảng 160 x 72 điểm và app không đổi được. Màu chữ do người dùng chọn
// trong phần Tùy chỉnh màn hình khóa, app cũng không đặt được.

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
    HStack(spacing: 2) {
      Group {
        if word.pos == "phrase" { phraseText } else { wordText }
      }
      .frame(maxWidth: .infinity, alignment: .leading)
      if #available(iOS 17.0, *) {
        Button(intent: SpeakWordIntent(text: word.text)) {
          Image(systemName: "speaker.wave.2.fill").font(.system(size: 18))
            .frame(width: 30, height: 44)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Listen")
      }
    }
  }

  private var wordText: some View {
    VStack(alignment: .leading, spacing: 0) {
      Text(word.text).font(.system(size: 24, weight: .bold)).minimumScaleFactor(0.5)
      Text(word.mean).font(.system(size: 17, weight: .semibold)).minimumScaleFactor(0.6)
      Text(word.ipa).font(.system(size: 13)).minimumScaleFactor(0.6)
    }
    .lineLimit(1)
  }

  /// Cụm từ dài: bỏ phiên âm để chữ được to.
  private var phraseText: some View {
    VStack(alignment: .leading, spacing: 1) {
      Text(word.text).font(.system(size: 17, weight: .bold))
      Text(word.mean).font(.system(size: 14, weight: .semibold))
    }
    .lineLimit(2)
    .minimumScaleFactor(0.7)
  }
}

/// Câu ví dụ và bản dịch, đặt cạnh widget từ. Cùng lịch nên luôn cùng một từ.
struct GlanceExampleView: View {
  let word: GlanceWord

  var body: some View {
    VStack(alignment: .leading, spacing: 1) {
      Text(word.ex).font(.system(size: 16, weight: .semibold)).minimumScaleFactor(0.7)
      Text(word.exVi).font(.system(size: 13)).minimumScaleFactor(0.75)
    }
    .lineLimit(2)
    .frame(maxWidth: .infinity, alignment: .leading)
  }
}

extension View {
  @ViewBuilder func glanceBackground() -> some View {
    if #available(iOS 17.0, *) {
      containerBackground(.clear, for: .widget)
    } else {
      self
    }
  }
}

struct GlanceWidget: Widget {
  var body: some WidgetConfiguration {
    StaticConfiguration(kind: "GlanceWidget", provider: GlanceProvider()) { entry in
      GlanceView(word: entry.word).glanceBackground()
    }
    .configurationDisplayName("Từ và nút nghe")
    .description("Từ tiếng Anh, nghĩa và nút nghe.")
    .supportedFamilies([.accessoryInline, .accessoryRectangular])
  }
}

struct GlanceExampleWidget: Widget {
  var body: some WidgetConfiguration {
    StaticConfiguration(kind: "GlanceExample", provider: GlanceProvider()) { entry in
      GlanceExampleView(word: entry.word).glanceBackground()
    }
    .configurationDisplayName("Câu ví dụ")
    .description("Đặt cạnh widget từ để xem câu ví dụ và bản dịch.")
    .supportedFamilies([.accessoryRectangular])
  }
}

@main
struct GlanceWidgetBundle: WidgetBundle {
  var body: some Widget {
    GlanceWidget()
    GlanceExampleWidget()
  }
}
