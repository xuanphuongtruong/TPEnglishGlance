import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tpenglishglance/core/schedule.dart';
import 'package:tpenglishglance/core/settings.dart';
import 'package:tpenglishglance/core/word.dart';
import 'package:tpenglishglance/services/ad_service.dart';
import 'package:tpenglishglance/services/glance_controller.dart';
import 'package:tpenglishglance/strings.dart';
import 'fake_bridge.dart';

final words = Word.parseAll(File('assets/words.json').readAsStringSync());

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  var now = DateTime(2026, 12, 1, 9);
  Future<(GlanceController, FakeBridge)> make({bool native = false}) async {
    final b = FakeBridge(native: native);
    final c = GlanceController(words, await SharedPreferences.getInstance(), b, clock: () => now);
    await c.init();
    return (c, b);
  }

  setUp(() {
    now = DateTime(2026, 12, 1, 9);
    SharedPreferences.setMockInitialValues({});
  });

  test('kho từ: đủ trường, id duy nhất, chủ đề nào cũng có từ', () {
    expect(words.length, greaterThan(500));
    expect(words.map((w) => w.id).toSet().length, words.length);
    for (final t in allTopics) {
      expect(words.where((w) => w.topic == t).length, greaterThan(20), reason: t);
    }
    for (final w in words) {
      expect(w.ipa, matches(r'^/[^/]+/$'), reason: w.text);
      expect(w.inline.length, lessThanOrEqualTo(20), reason: w.text);
    }
  });

  test('chuỗi giao diện có đủ hai ngôn ngữ', () {
    for (final k in S.keys) {
      expect(const S('vi')[k], isNotEmpty);
      expect(const S('en')[k], isNotEmpty);
    }
  });

  test('iOS: đổi từ sau 30 giây; Next đổi ngay và tính lại 30 giây', () async {
    final (c, b) = await make();
    final a = c.current;
    now = now.add(const Duration(seconds: 29));
    await c.tick();
    expect(c.current, a);
    now = now.add(const Duration(seconds: 1));
    await c.tick();
    expect(c.position, 1);
    now = now.add(const Duration(seconds: 20));
    await c.next();
    expect(c.position, 2);
    now = now.add(const Duration(seconds: 29));
    await c.tick();
    expect(c.position, 2);
    expect(jsonDecode(b.deck!)['anchorPos'], 2);
  });

  test('iOS: mở lại app vẫn đúng từ', () async {
    final (c, _) = await make();
    now = now.add(const Duration(minutes: 10));
    await c.tick();
    final (c2, _) = await make();
    expect(c2.current.id, c.current.id);
    expect(c2.position, 20);
  });

  test('đổi tốc độ/giờ đêm giữ nguyên từ; đổi bộ lọc thì làm lại', () async {
    final (c, b) = await make();
    now = now.add(const Duration(minutes: 5));
    await c.tick();
    final w = c.current;
    await c.update(c.settings.copyWith(rate: .5, quiet: const QuietHours(start: 1380)));
    expect(c.current, w);
    await c.update(c.settings.copyWith(topics: {'food'}));
    expect(c.position, 0);
    expect(c.deck.every((w) => w.topic == 'food'), true);
    expect((jsonDecode(b.deck!)['items'] as List).length, c.deck.length);
  });

  test('Android: service giữ vị trí; service tắt thì app tự đếm', () async {
    final (c, b) = await make(native: true);
    b.push(3);
    expect(c.position, 3);
    now = now.add(const Duration(seconds: 31));
    await c.tick();
    expect(c.position, 4);
    await c.update(c.settings.copyWith(lockEnabled: true));
    now = now.add(const Duration(seconds: 90));
    await c.tick();
    expect(c.position, 4);
  });

  test('cài đặt hỏng về mặc định, lưu rồi đọc lại giống nhau', () {
    expect(Settings.decode('{hỏng').levels, {'A2', 'B1'});
    expect(Settings.decode('{"topics":[]}').topics.length, 10);
    final s = Settings.defaults().copyWith(topics: {'work'}, wallpaper: true, lang: 'en');
    expect(Settings.decode(s.encode()).encode(), s.encode());
  });

  test('giới hạn quảng cáo toàn màn hình', () {
    final t = DateTime(2026);
    final p = InterstitialPolicy(t);
    expect(p.allow(t.add(const Duration(seconds: 59))), false);
    expect(p.allow(t.add(const Duration(seconds: 60))), true);
    p.lastShown = t.add(const Duration(seconds: 60));
    expect(p.allow(t.add(const Duration(minutes: 3))), false);
    expect(p.allow(t.add(const Duration(minutes: 4))), true);
  });
}
