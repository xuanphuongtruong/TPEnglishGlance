import Foundation

// Bản Swift của lib/core/schedule.dart. Phải khớp test/golden.json
// (Codemagic kiểm tra bằng tool/golden/main.swift trước khi build).

struct GlanceWord: Codable, Equatable {
  let text, inline, ipa, pos, mean, ex, exVi: String
}

struct QuietHours {
  let on: Bool
  let start: Int  // phút trong ngày
  let end: Int
  var calendar = Calendar.current

  var active: Bool { on && start != end }

  func contains(_ t: Date) -> Bool {
    guard active else { return false }
    let c = calendar.dateComponents([.hour, .minute], from: t)
    let m = c.hour! * 60 + c.minute!
    return start < end ? (m >= start && m < end) : (m >= start || m < end)
  }

  private func next(_ t: Date, _ minute: Int) -> Date {
    calendar.nextDate(
      after: t, matching: DateComponents(hour: minute / 60, minute: minute % 60, second: 0),
      matchingPolicy: .nextTime)!
  }

  /// Thời điểm sau `from` đúng `seconds` giây "được đổi từ" (bỏ qua giờ đêm).
  func advance(_ from: Date, seconds: TimeInterval) -> Date {
    guard active else { return from.addingTimeInterval(seconds) }
    var t = from
    var left = seconds
    while true {
      if contains(t) { t = next(t, end) }
      let qs = next(t, start)
      let room = qs.timeIntervalSince(t)
      if left <= room { return t.addingTimeInterval(left) }
      left -= room
      t = qs
    }
  }

  /// Số giây "được đổi từ" giữa hai thời điểm.
  func activeSeconds(_ from: Date, _ to: Date) -> TimeInterval {
    guard to > from else { return 0 }
    guard active else { return to.timeIntervalSince(from) }
    var t = from
    var sum: TimeInterval = 0
    while true {
      if contains(t) { t = next(t, end) }
      if t >= to { return sum }
      let qs = next(t, start)
      if qs >= to { return sum + to.timeIntervalSince(t) }
      sum += qs.timeIntervalSince(t)
      t = qs
    }
  }
}

enum GlanceCore {
  private static func rawOrder(_ n: Int, _ seed: Int, _ round: Int) -> [Int] {
    var a = Array(0..<n)
    var s = (seed + round * 7919) & 0x7fff_ffff
    var i = n - 1
    while i > 0 {
      s = (s * 1_103_515_245 + 12345) & 0x7fff_ffff
      a.swapAt(i, (s >> 8) % (i + 1))
      i -= 1
    }
    return a
  }

  static func order(_ n: Int, seed: Int, round: Int) -> [Int] {
    var a = rawOrder(n, seed, round)
    if n > 2, round > 0, rawOrder(n, seed, round - 1).last == a[0] { a.swapAt(0, 1) }
    return a
  }
}

/// Dữ liệu app Flutter ghi vào App Group.
struct GlanceDeck: Codable {
  let seed: Int
  let anchorMs: Double
  let anchorPos: Int
  let intervalSec: Int
  let quietOn: Bool
  let quietStart: Int
  let quietEnd: Int
  let rate: Double
  let items: [GlanceWord]

  static let appGroup = "group.com.thuphuc.tpenglishglance"

  static var url: URL? {
    FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroup)?
      .appendingPathComponent("deck.json")
  }

  static func load() -> GlanceDeck? {
    guard let url, let data = try? Data(contentsOf: url),
      let deck = try? JSONDecoder().decode(GlanceDeck.self, from: data), !deck.items.isEmpty
    else { return nil }
    return deck
  }

  /// `count` mục kể từ `now`, mỗi mục một từ; giờ đêm được bỏ qua.
  func schedule(from now: Date, count: Int) -> [(date: Date, word: GlanceWord)] {
    let q = QuietHours(on: quietOn, start: quietStart, end: quietEnd)
    let anchor = Date(timeIntervalSince1970: anchorMs / 1000)
    let step = TimeInterval(intervalSec)
    // Đồng hồ chỉnh lùi về trước mốc: coi như đang đứng ở mốc.
    let elapsed = q.activeSeconds(anchor, now)
    let slot = Int(elapsed / step)
    var date = now
    var untilNext = step - (elapsed - Double(slot) * step)
    var round = -1
    var order: [Int] = []
    var out: [(date: Date, word: GlanceWord)] = []
    for k in 0..<count {
      let pos = anchorPos + slot + k
      if pos / items.count != round {
        round = pos / items.count
        order = GlanceCore.order(items.count, seed: seed, round: round)
      }
      out.append((date: date, word: items[order[pos % items.count]]))
      date = q.advance(date, seconds: untilNext)
      untilNext = step
    }
    return out
  }
}
