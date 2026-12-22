import Foundation
// Đối chiếu GlanceCore.swift với kết quả chuẩn của Dart.
// swiftc ios/Shared/GlanceCore.swift tool/golden/main.swift -o /tmp/golden && /tmp/golden test/golden.json
let data = try Data(contentsOf: URL(fileURLWithPath: CommandLine.arguments[1]))
let root = try JSONSerialization.jsonObject(with: data) as! [String: Any]
var bad = 0
func check(_ ok: Bool, _ what: String) { if !ok { bad += 1; print("SAI: \(what)") } }

for o in root["orders"] as! [[String: Any]] {
  let n = o["n"] as! Int, seed = o["seed"] as! Int, round = o["round"] as! Int
  check(GlanceCore.order(n, seed: seed, round: round) == o["order"] as! [Int], "order \(n)/\(seed)/\(round)")
}
func date(_ v: Any?) -> Date {
  let a = v as! [Int]
  return Calendar.current.date(from: DateComponents(
    year: a[0], month: a[1], day: a[2], hour: a[3], minute: a[4], second: a[5]))!
}
for t in root["times"] as! [[String: Any]] {
  let start = t["start"] as! Int, end = t["end"] as! Int, on = t["on"] as! Bool
  let q = QuietHours(on: on, start: start, end: end)
  let anchor = date(t["anchor"]), now = date(t["now"])
  check(Int(q.activeSeconds(anchor, now) / 30) == t["pos"] as! Int, "pos \(t)")
  check(q.advance(anchor, seconds: 3000) == date(t["next100"]), "advance \(t)")
  // Lịch của widget phải trùng cách tính vị trí tại từng thời điểm.
  let items = (0..<7).map { GlanceWord(text: "\($0)", inline: "", ipa: "", pos: "", mean: "", ex: "", exVi: "") }
  let deck = GlanceDeck(seed: 99, anchorMs: anchor.timeIntervalSince1970 * 1000, anchorPos: 3,
    intervalSec: 30, quietOn: on, quietStart: start, quietEnd: end, rate: 1, items: items)
  for e in deck.schedule(from: now, count: 480) {
    let p = 3 + Int((q.activeSeconds(anchor, e.date) + 0.001) / 30)
    let want = items[GlanceCore.order(7, seed: 99, round: p / 7)[p % 7]]
    if e.word != want { check(false, "schedule \(e.date)"); break }
  }
}
print(bad == 0 ? "Golden: đạt" : "Golden: \(bad) lỗi")
exit(bad == 0 ? 0 : 1)
