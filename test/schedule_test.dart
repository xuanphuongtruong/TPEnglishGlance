import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:tpenglishglance/core/schedule.dart';

const q = QuietHours();
DateTime at(int d, int h, [int m = 0, int s = 0]) => DateTime(2026, 12, d, h, m, s);

void main() {
  test('mỗi vòng đi hết kho, không lặp', () {
    for (final n in [1, 2, 3, 10, 573]) {
      for (var r = 0; r < 5; r++) {
        expect(shuffledOrder(n, 12345, r).toSet().length, n);
      }
    }
  });

  test('không lặp từ ở chỗ nối hai vòng', () {
    for (var seed = 0; seed < 300; seed++) {
      for (var r = 1; r < 5; r++) {
        expect(shuffledOrder(5, seed, r).first, isNot(shuffledOrder(5, seed, r - 1).last));
      }
    }
  });

  test('thứ tự hai vòng khác nhau', () {
    expect(shuffledOrder(50, 7, 0), isNot(shuffledOrder(50, 7, 1)));
  });

  test('giờ đêm qua nửa đêm và trong ngày', () {
    expect(q.contains(at(1, 21, 59, 59)), false);
    expect(q.contains(at(1, 22)), true);
    expect(q.contains(at(1, 3)), true);
    expect(q.contains(at(1, 6)), false);
    const noon = QuietHours(start: 12 * 60, end: 13 * 60);
    expect(noon.contains(at(1, 12, 30)), true);
    expect(noon.contains(at(1, 13)), false);
    expect(const QuietHours(start: 60, end: 60).contains(at(1, 1)), false);
  });

  test('30 giây đổi một từ, đêm đứng yên, sáng đổi tiếp', () {
    int p(DateTime t) => positionAt(t, at(1, 21, 59), 5, 30, q);
    expect(p(at(1, 21, 59, 29)), 5);
    expect(p(at(1, 21, 59, 30)), 6);
    expect(p(at(1, 22)), 7);
    expect(p(at(2, 3)), 7);
    expect(p(at(2, 6)), 7);
    expect(p(at(2, 6, 0, 30)), 8);
  });

  test('advance và activeMs là hai chiều của nhau', () {
    for (var i = 0; i < 3000; i += 7) {
      final t = q.advance(at(1, 20, 13, 7), i * 30000);
      expect(q.activeMs(at(1, 20, 13, 7), t), i * 30000);
    }
  });

  test('đồng hồ bị chỉnh lùi không làm hỏng', () {
    expect(positionAt(at(1, 9), at(1, 10), 4, 30, q), 4);
  });

  test('golden dùng chung với Kotlin và Swift', () {
    final orders = [
      for (final c in [[1, 5, 0], [2, 5, 3], [5, 1, 4], [20, 2147483646, 1], [573, 123456789, 2]])
        {'n': c[0], 'seed': c[1], 'round': c[2], 'order': shuffledOrder(c[0], c[1], c[2])}
    ];
    List<int> f(DateTime d) => [d.year, d.month, d.day, d.hour, d.minute, d.second];
    final times = [
      for (final c in [
        [at(1, 9), at(1, 9, 5, 10), q], [at(1, 21, 58, 45), at(2, 6, 1), q],
        [at(1, 23), at(4, 23, 30), q], [at(1, 12, 30), at(3, 12, 59), const QuietHours(start: 720, end: 780)],
        [at(1, 1), at(2, 1), const QuietHours(on: false)],
      ])
        {
          'anchor': f(c[0] as DateTime), 'now': f(c[1] as DateTime),
          'on': (c[2] as QuietHours).on, 'start': (c[2] as QuietHours).start, 'end': (c[2] as QuietHours).end,
          'pos': positionAt(c[1] as DateTime, c[0] as DateTime, 0, 30, c[2] as QuietHours),
          'next100': f((c[2] as QuietHours).advance(c[0] as DateTime, 100 * 30000)),
        }
    ];
    final actual = {'orders': orders, 'times': times};
    final file = File('test/golden.json');
    if (Platform.environment['UPDATE_GOLDEN'] == '1') file.writeAsStringSync(jsonEncode(actual));
    expect(jsonDecode(file.readAsStringSync()), jsonDecode(jsonEncode(actual)));
  });
}
