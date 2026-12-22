/// Thuật toán chọn từ. Bản Dart này là CHUẨN; bản Swift
/// (ios/Shared/GlanceCore.swift) và Kotlin (GlanceCore.kt) phải cho cùng kết quả,
/// được đối chiếu qua test/golden.json.
library;

/// Xáo trộn Fisher–Yates có hạt giống, mỗi vòng một thứ tự khác.
List<int> shuffledOrder(int n, int seed, int round) {
  final a = _rawOrder(n, seed, round);
  // Tránh cùng một từ đứng cuối vòng trước và đầu vòng này.
  if (n > 2 && round > 0 && _rawOrder(n, seed, round - 1).last == a.first) {
    final t = a[0];
    a[0] = a[1];
    a[1] = t;
  }
  return a;
}

List<int> _rawOrder(int n, int seed, int round) {
  final a = List<int>.generate(n, (i) => i);
  var s = (seed + round * 7919) & 0x7fffffff;
  for (var i = n - 1; i > 0; i--) {
    s = (s * 1103515245 + 12345) & 0x7fffffff;
    final j = (s >> 8) % (i + 1);
    final t = a[i];
    a[i] = a[j];
    a[j] = t;
  }
  return a;
}

/// Khung giờ ban đêm, tính bằng phút trong ngày. start == end nghĩa là tắt.
class QuietHours {
  final bool on;
  final int start, end;
  const QuietHours({this.on = true, this.start = 22 * 60, this.end = 6 * 60});

  bool get active => on && start != end;

  bool contains(DateTime t) {
    if (!active) return false;
    final m = t.hour * 60 + t.minute;
    return start < end ? (m >= start && m < end) : (m >= start || m < end);
  }

  DateTime _next(DateTime t, int minute) {
    final d = DateTime(t.year, t.month, t.day, 0, minute);
    return d.isAfter(t) ? d : DateTime(t.year, t.month, t.day + 1, 0, minute);
  }

  /// Thời điểm sau [from] đúng [ms] mili giây "được đổi từ" (bỏ qua giờ đêm).
  DateTime advance(DateTime from, int ms) {
    if (!active) return from.add(Duration(milliseconds: ms));
    var t = from, left = ms;
    while (true) {
      if (contains(t)) t = _next(t, end);
      final qs = _next(t, start);
      final room = qs.difference(t).inMilliseconds;
      if (left <= room) return t.add(Duration(milliseconds: left));
      left -= room;
      t = qs;
    }
  }

  /// Số mili giây "được đổi từ" giữa hai thời điểm.
  int activeMs(DateTime from, DateTime to) {
    if (!to.isAfter(from)) return 0;
    if (!active) return to.difference(from).inMilliseconds;
    var t = from, sum = 0;
    while (true) {
      if (contains(t)) t = _next(t, end);
      if (!t.isBefore(to)) return sum;
      final qs = _next(t, start);
      if (!qs.isBefore(to)) return sum + to.difference(t).inMilliseconds;
      sum += qs.difference(t).inMilliseconds;
      t = qs;
    }
  }
}

/// Vị trí (đếm liên tục, không quay vòng) tại thời điểm [now].
int positionAt(DateTime now, DateTime anchor, int anchorPos, int intervalSec, QuietHours q) =>
    anchorPos + q.activeMs(anchor, now) ~/ (intervalSec * 1000);
