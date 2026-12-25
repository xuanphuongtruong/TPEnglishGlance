import 'dart:io';
import 'package:flutter/material.dart';
import '../services/glance_controller.dart';
import '../strings.dart';
import 'settings_screen.dart';

/// Từng bước đưa từ ra màn khóa, khác nhau theo hệ điều hành.
class GuideScreen extends StatefulWidget {
  final GlanceController controller;
  const GuideScreen({super.key, required this.controller});
  @override
  State<GuideScreen> createState() => _GuideScreenState();
}

class _GuideScreenState extends State<GuideScreen> {
  bool _denied = false;

  @override
  void initState() {
    super.initState();
    // Đã bật nhưng sau đó người dùng chặn thông báo trong cài đặt máy.
    if (Platform.isAndroid && widget.controller.settings.lockEnabled) {
      widget.controller.bridge.notificationsAllowed().then((ok) {
        if (mounted && !ok) setState(() => _denied = true);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context), c = widget.controller;
    return Scaffold(
      appBar: AppBar(title: Text(s['guide'])),
      body: ListenableBuilder(
        listenable: c,
        builder: (_, _) => ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: Platform.isIOS
              ? [
                  const _LockPreview(),
                  for (var i = 1; i <= 5; i++) _step(i, s['gI$i'], s['gI${i}d']),
                ]
              : [
                  _step(1, s['gA1'], s['gA1d'],
                      c.settings.lockEnabled && !_denied
                          ? Row(children: [
                              const Icon(Icons.check_circle, color: Colors.green),
                              const SizedBox(width: 8),
                              Text(s['gA1ok']),
                            ])
                          : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              FilledButton(
                                key: const Key('enable'),
                                onPressed: () async {
                                  final ok = await enableLockScreen(c);
                                  if (mounted) setState(() => _denied = !ok);
                                },
                                child: Text(s['gA1b']),
                              ),
                              if (_denied) ...[
                                Text(s['gA1no'],
                                    style: TextStyle(color: Theme.of(context).colorScheme.error)),
                                TextButton(
                                    onPressed: c.bridge.openNotificationSettings,
                                    child: Text(s['open'])),
                              ],
                            ])),
                  _step(2, s['gA2'], s['gA2d'],
                      OutlinedButton(
                          onPressed: c.bridge.openBatterySettings, child: Text(s['open']))),
                  _step(3, s['gA3'], s['gA3d'],
                      OutlinedButton(
                          onPressed: c.bridge.openNotificationSettings, child: Text(s['open']))),
                ],
        ),
      ),
    );
  }

  Widget _step(int n, String title, String body, [Widget? action]) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          CircleAvatar(radius: 16, child: Text('$n')),
          const SizedBox(width: 16),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 4),
              Text(body, style: const TextStyle(height: 1.45)),
              if (action != null) ...[const SizedBox(height: 12), action],
            ]),
          ),
        ]),
      );
}

/// Hình minh họa màn khóa iPhone: vị trí hai widget.
class _LockPreview extends StatelessWidget {
  const _LockPreview();
  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
            color: const Color(0xFF6E141C), borderRadius: BorderRadius.circular(20)),
        child: const DefaultTextStyle(
          style: TextStyle(color: Color(0xFFFFF3E6)),
          child: Column(children: [
            Text('② borrow', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
            Text('12:05', style: TextStyle(fontSize: 72, height: 1.1, fontWeight: FontWeight.w700)),
            SizedBox(height: 6),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(child: Text('③ borrow 🔊\nmượn',
                  style: TextStyle(fontSize: 17, height: 1.3, fontWeight: FontWeight.w700))),
              SizedBox(width: 12),
              Expanded(child: Text('Can I borrow your pen?',
                  style: TextStyle(fontSize: 14, height: 1.3))),
            ]),
          ]),
        ),
      );
}
