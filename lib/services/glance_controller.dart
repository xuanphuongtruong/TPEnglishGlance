import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/schedule.dart';
import '../core/settings.dart';
import '../core/word.dart';
import 'native_bridge.dart';

/// Trạng thái chính: kho từ, cài đặt, từ đang hiện.
class GlanceController extends ChangeNotifier {
  GlanceController(this.words, this._prefs, this.bridge, {DateTime Function()? clock})
      : _clock = clock ?? DateTime.now;

  final List<Word> words;
  final SharedPreferences _prefs;
  final NativeBridge bridge;
  final DateTime Function() _clock;

  late Settings settings;
  late List<Word> deck;
  late int _seed, _anchorPos;
  late DateTime _anchor;
  int _pos = 0;
  int _orderRound = -1;
  List<int> _order = const [];
  Timer? _timer;
  DateTime? _lastManualTick;

  int get position => _pos;

  Word get current {
    final round = _pos ~/ deck.length;
    if (round != _orderRound) {
      _order = shuffledOrder(deck.length, _seed, round);
      _orderRound = round;
    }
    return deck[_order[_pos % deck.length]];
  }

  Future<void> init() async {
    settings = Settings.decode(_prefs.getString('settings'));
    _seed = _prefs.getInt('seed') ?? _newSeed();
    _anchorPos = _prefs.getInt('anchorPos') ?? 0;
    _anchor = DateTime.fromMillisecondsSinceEpoch(
        _prefs.getInt('anchorMs') ?? _clock().millisecondsSinceEpoch);
    _buildDeck();
    // Kho từ của bản app mới khác bản cũ -> thứ tự cũ vô nghĩa, bắt đầu lại.
    final sig = '${deck.length}:${deck.fold<int>(0, (h, w) => (h * 31 + w.id) & 0x3fffffff)}';
    if (_prefs.getString('deckSig') != sig) _restart();
    await _prefs.setString('deckSig', sig);
    bridge.onPosition(_setPos);
    await _sync();
    await refresh();
  }

  static int _newSeed() => Random().nextInt(0x7fffffff);

  void _restart() {
    _seed = _newSeed();
    _anchorPos = 0;
    _anchor = _clock();
    _pos = 0;
    _orderRound = -1;
  }

  void _buildDeck() {
    deck = words.where(settings.matches).toList();
    if (deck.isEmpty) deck = words; // không để màn khóa trống
    _orderRound = -1;
  }

  void _setPos(int p) {
    if (p == _pos) return;
    _pos = p;
    notifyListeners();
  }

  int _posNow() =>
      positionAt(_clock(), _anchor, _anchorPos, Settings.intervalSec, settings.quiet);

  /// Gọi khi app quay lại màn hình.
  Future<void> refresh() async {
    _lastManualTick = _clock();
    _setPos(bridge.nativeOwnsPosition ? await bridge.position() : _posNow());
    notifyListeners();
  }

  void startTicking() {
    _timer ??= Timer.periodic(const Duration(seconds: 1), (_) => tick());
  }

  void stopTicking() {
    _timer?.cancel();
    _timer = null;
  }

  @visibleForTesting
  Future<void> tick() async {
    if (!bridge.nativeOwnsPosition) {
      _setPos(_posNow());
      return;
    }
    // Android: service tự đổi từ; chỉ khi service tắt thì app tự đếm.
    if (settings.lockEnabled || settings.quiet.contains(_clock())) return;
    final last = _lastManualTick ??= _clock();
    if (_clock().difference(last).inSeconds >= Settings.intervalSec) await next();
  }

  Future<void> next() async {
    _lastManualTick = _clock();
    if (bridge.nativeOwnsPosition) {
      _setPos(await bridge.next());
    } else {
      _anchorPos = _posNow() + 1;
      _anchor = _clock();
      _setPos(_anchorPos);
      await _sync();
    }
  }

  Future<void> speak(Word w) => bridge.speak(w.text, settings.rate);

  Future<void> update(Settings s) async {
    final filterChanged = !s.sameFilter(settings);
    if (!filterChanged && !bridge.nativeOwnsPosition) {
      // Giữ nguyên từ đang hiện khi chỉ đổi giờ đêm/tốc độ.
      _anchorPos = _posNow();
      _anchor = _clock();
    }
    settings = s;
    await _prefs.setString('settings', s.encode());
    if (filterChanged) {
      _buildDeck();
      _restart();
      final sig = '${deck.length}:${deck.fold<int>(0, (h, w) => (h * 31 + w.id) & 0x3fffffff)}';
      await _prefs.setString('deckSig', sig);
    }
    notifyListeners();
    await _sync();
    if (bridge.nativeOwnsPosition) _setPos(await bridge.position());
  }

  Future<void> _sync() async {
    await _prefs.setInt('seed', _seed);
    await _prefs.setInt('anchorPos', _anchorPos);
    await _prefs.setInt('anchorMs', _anchor.millisecondsSinceEpoch);
    await bridge.syncDeck(deckJson());
  }

  @visibleForTesting
  String deckJson() => jsonEncode({
        'seed': _seed, 'anchorMs': _anchor.millisecondsSinceEpoch, 'anchorPos': _anchorPos,
        'intervalSec': Settings.intervalSec,
        'quietOn': settings.quiet.on, 'quietStart': settings.quiet.start,
        'quietEnd': settings.quiet.end,
        'rate': settings.rate, 'enabled': settings.lockEnabled,
        'wallpaper': settings.wallpaper, 'lang': settings.lang,
        'items': [for (final w in deck) w.toDeck()],
      });

  @override
  void dispose() {
    stopTicking();
    super.dispose();
  }
}
