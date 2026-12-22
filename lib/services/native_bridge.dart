import 'dart:io';
import 'package:flutter/services.dart';

/// Kênh nói chuyện với Kotlin (Android) và Swift (iOS).
class NativeBridge {
  static const _ch = MethodChannel('tpenglishglance/native');

  /// Android tự giữ vị trí từ (service đổi từ); iOS tính theo giờ trong Dart/Swift.
  bool get nativeOwnsPosition => Platform.isAndroid;

  void onPosition(void Function(int pos) cb) {
    _ch.setMethodCallHandler((c) async {
      if (c.method == 'position') cb(c.arguments as int);
    });
  }

  Future<void> syncDeck(String json) => _ch.invokeMethod('syncDeck', json);
  Future<void> speak(String text, double rate) =>
      _ch.invokeMethod('speak', {'text': text, 'rate': rate});
  Future<int> position() async => await _ch.invokeMethod<int>('position') ?? 0;
  Future<int> next() async => await _ch.invokeMethod<int>('next') ?? 0;

  /// true nếu được phép hiện thông báo.
  Future<bool> requestNotifications() async =>
      await _ch.invokeMethod<bool>('requestNotifications') ?? false;
  Future<bool> notificationsAllowed() async =>
      await _ch.invokeMethod<bool>('notificationsAllowed') ?? false;
  Future<void> openBatterySettings() => _ch.invokeMethod('openBatterySettings');
  Future<void> openNotificationSettings() => _ch.invokeMethod('openNotificationSettings');
}
