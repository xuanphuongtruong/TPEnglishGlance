import 'package:tpenglishglance/services/native_bridge.dart';

class FakeBridge implements NativeBridge {
  FakeBridge({this.native = false, this.allowed = true});
  final bool native, allowed;
  int pos = 0;
  String? deck;
  final spoken = <String>[];
  void Function(int)? _cb;
  void push(int p) => _cb?.call(pos = p);

  @override
  bool get nativeOwnsPosition => native;
  @override
  void onPosition(void Function(int) cb) => _cb = cb;
  @override
  Future<void> syncDeck(String json) async => deck = json;
  @override
  Future<void> speak(String text, double rate) async => spoken.add(text);
  @override
  Future<int> position() async => pos;
  @override
  Future<int> next() async => ++pos;
  @override
  Future<bool> requestNotifications() async => allowed;
  @override
  Future<bool> notificationsAllowed() async => allowed;
  @override
  Future<void> openBatterySettings() async {}
  @override
  Future<void> openNotificationSettings() async {}
}
