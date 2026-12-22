import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tpenglishglance/config.dart';
import 'package:tpenglishglance/core/word.dart';
import 'package:tpenglishglance/main.dart';
import 'package:tpenglishglance/screens/guide_screen.dart';
import 'package:tpenglishglance/screens/library_screen.dart';
import 'package:tpenglishglance/services/glance_controller.dart';
import 'package:tpenglishglance/services/purchase_service.dart';
import 'fake_bridge.dart';

final words = Word.parseAll(File('assets/words.json').readAsStringSync());

Future<(GlanceController, FakeBridge)> open(WidgetTester t, {double scale = 1}) async {
  t.view.physicalSize = const Size(720, 1280); // máy nhỏ 360x640
  t.view.devicePixelRatio = 2;
  t.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(t.view.reset);
  addTearDown(t.platformDispatcher.clearAllTestValues);
  final b = FakeBridge();
  final c = GlanceController(words, await SharedPreferences.getInstance(), b);
  await c.init();
  await t.pumpWidget(GlanceApp(controller: c));
  addTearDown(c.stopTicking);
  return (c, b);
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('trang chính: nghe chỉ đọc từ, Từ tiếp, xem nghĩa câu', (t) async {
    final (c, b) = await open(t);
    expect(find.text(c.current.text), findsOneWidget);
    await t.tap(find.byKey(const Key('speak')));
    expect(b.spoken, [c.current.text]);
    await t.ensureVisible(find.byKey(const Key('example'))); // cụm dài nằm dưới mép máy nhỏ
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('example')));
    await t.pump();
    expect(find.text(c.current.exVi), findsOneWidget);
    final old = c.current.text;
    await t.tap(find.byKey(const Key('next')));
    await t.pump();
    expect(c.current.text, isNot(old));
    expect(find.text(c.current.text), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('mọi từ hiển thị không tràn khi cỡ chữ máy lớn', (t) async {
    final (c, _) = await open(t, scale: 1.6);
    for (var i = 0; i < c.deck.length; i++) {
      await c.next();
      await t.pump();
      expect(t.takeException(), isNull, reason: c.current.text);
    }
    await t.pumpWidget(const SizedBox());
  });

  for (final width in [320.0, 360.0, 393.0, 412.0]) {
    testWidgets('chữ to không gãy giữa từ, máy rộng $width', (t) async {
      final (c, _) = await open(t);
      t.view.physicalSize = Size(width * 2, 1600);
      final broken = <String>{};
      for (var i = 0; i < c.deck.length; i++) {
        await c.next();
        await t.pump();
        final text = c.current.text;
        final p = t.renderObject<RenderParagraph>(
            find.descendant(of: find.byKey(const Key('word')), matching: find.byType(RichText)));
        for (final m in RegExp(r'\S+').allMatches(text)) {
          final tops = p
              .getBoxesForSelection(TextSelection(baseOffset: m.start, extentOffset: m.end))
              .map((b) => b.top.round())
              .toSet();
          if (tops.length > 1) broken.add(text);
        }
      }
      expect(broken, isEmpty);
      await t.pumpWidget(const SizedBox());
    });
  }

  testWidgets('kho từ: tìm không dấu và lọc', (t) async {
    await open(t);
    await t.tap(find.byKey(const Key('library')));
    await t.pumpAndSettle();
    expect(find.text('${words.length} mục'), findsOneWidget);
    await t.enterText(find.byKey(const Key('search')), 'khach san');
    await t.pump();
    expect(find.textContaining('hotel', findRichText: true), findsWidgets);
    await t.enterText(find.byKey(const Key('search')), 'zzzz');
    await t.pump();
    expect(find.textContaining('Không có từ nào khớp'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('kho từ: ba bộ lọc cộng dồn, chọn Tất cả thì bỏ lọc', (t) async {
    await open(t);
    await t.tap(find.byKey(const Key('library')));
    await t.pumpAndSettle();
    Future<void> pick(String filter, String item) async {
      await t.ensureVisible(find.byKey(Key('filter_$filter')));
      await t.tap(find.byKey(Key('filter_$filter')));
      await t.pumpAndSettle();
      await t.tap(find.widgetWithText(PopupMenuItem<String>, item));
      await t.pumpAndSettle();
    }

    int count(bool Function(Word) f) => words.where(f).length;
    Finder shown(int n) => find.text('$n mục');
    await pick('topic', 'Ăn uống');
    expect(shown(count((w) => w.topic == 'food')), findsOneWidget);
    await pick('level', 'A2');
    expect(shown(count((w) => w.topic == 'food' && w.level == 'A2')), findsOneWidget);
    await pick('kind', 'Cụm giao tiếp');
    expect(shown(count((w) => w.topic == 'food' && w.level == 'A2' && w.kind == 'phrase')),
        findsOneWidget);
    for (final f in ['topic', 'level', 'kind']) {
      await pick(f, 'Tất cả');
    }
    expect(shown(words.length), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('hướng dẫn Android: bấm bật thì bật màn khóa', (t) async {
    final (c, _) = await open(t);
    expect(c.settings.lockEnabled, false);
    await t.pumpWidget(MaterialApp(home: GuideScreen(controller: c)));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('enable')));
    await t.pumpAndSettle();
    expect(c.settings.lockEnabled, true);
    expect(find.byIcon(Icons.check_circle), findsOneWidget);
    await t.drag(find.byType(ListView), const Offset(0, -600));
    await t.pump();
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('cài đặt: lọc cấp độ, giữ ít nhất một mục, đổi tiếng Anh', (t) async {
    final (c, _) = await open(t);
    await t.tap(find.byKey(const Key('settings')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('chip_A2')));
    await t.pump();
    expect(c.settings.levels, {'B1'});
    await t.tap(find.byKey(const Key('chip_B1')));
    await t.pump();
    expect(c.settings.levels, {'B1'});
    await t.pumpAndSettle(const Duration(seconds: 5));
    await t.scrollUntilVisible(find.text('English'), 200);
    await t.tap(find.text('English'));
    await t.pumpAndSettle();
    expect(c.settings.lang, 'en');
    expect(find.text('Language'), findsOneWidget);
    await t.scrollUntilVisible(find.byKey(const Key('buy')), 100);
    expect(find.text('9.99 USD'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });

  test('mua xong hoặc khôi phục thì bỏ quảng cáo; đang chờ thì chưa', () async {
    PurchaseDetails p(String id, PurchaseStatus st) => PurchaseDetails(
        productID: id, transactionDate: null, status: st,
        verificationData: PurchaseVerificationData(
            localVerificationData: '', serverVerificationData: '', source: 'test'));
    final s = PurchaseService.instance;
    await s.handle([p(AppConfig.removeAdsProductId, PurchaseStatus.pending)]);
    await s.handle([p('khac', PurchaseStatus.purchased)]);
    expect(s.premium.value, false);
    await s.handle([p(AppConfig.removeAdsProductId, PurchaseStatus.restored)]);
    expect(s.premium.value, true);
    s.premium.value = false;
    await s.loadCached();
    expect(s.premium.value, true);
  });

  test('bỏ dấu', () => expect(fold('Đắt, Ăn ngon ưỡn'), 'dat, an ngon uon'));
}
