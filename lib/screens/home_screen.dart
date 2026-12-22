import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../core/word.dart';
import '../main.dart';
import '../services/ad_service.dart';
import '../services/glance_controller.dart';
import '../strings.dart';
import '../widgets/banner_ad_box.dart';
import 'guide_screen.dart';
import 'library_screen.dart';
import 'settings_screen.dart';

/// Đọc từ, báo người dùng nếu máy không có giọng tiếng Anh.
Future<void> speakWord(BuildContext context, GlanceController c, Word w) async {
  final messenger = ScaffoldMessenger.of(context);
  final msg = S.of(context)['speakErr'];
  try {
    await c.speak(w);
  } on PlatformException {
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg)));
  }
}

class HomeScreen extends StatefulWidget {
  final GlanceController controller;
  const HomeScreen({super.key, required this.controller});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int? _translatedId;

  Future<void> _open(Widget page) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
    AdService.instance.maybeShowInterstitial();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller, s = S.of(context), w = c.current;
    final translated = _translatedId == w.id;
    final night = c.settings.quiet.contains(DateTime.now());
    final showSetup = !(Platform.isAndroid && c.settings.lockEnabled);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: ink,
        body: DecoratedBox(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
                begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [wine, ink]),
          ),
          child: SafeArea(
            child: Column(children: [
              Row(mainAxisAlignment: MainAxisAlignment.end, children: [
                IconButton(
                    key: const Key('library'), color: cream, tooltip: s['library'],
                    icon: const Icon(Icons.menu_book_outlined),
                    onPressed: () => _open(LibraryScreen(controller: c))),
                IconButton(
                    key: const Key('settings'), color: cream, tooltip: s['settings'],
                    icon: const Icon(Icons.tune),
                    onPressed: () => _open(SettingsScreen(controller: c))),
                const SizedBox(width: 8),
              ]),
              Expanded(
                child: LayoutBuilder(
                  builder: (_, box) => SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(horizontal: 28),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(minHeight: box.maxHeight),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(night ? s['nightNow'] : s['every30'],
                              style: const TextStyle(color: amber, fontSize: 14)),
                          const SizedBox(height: 12),
                          _BigWord(w.text),
                          const SizedBox(height: 10),
                          Text('${w.ipa}  ·  ${s['p_${w.pos}']}  ·  ${w.level}',
                              style: TextStyle(color: cream.withValues(alpha: .8), fontSize: 17)),
                          const SizedBox(height: 20),
                          Text(w.mean,
                              style: const TextStyle(
                                  color: cream, fontSize: 26, height: 1.3, fontWeight: FontWeight.w500)),
                          const SizedBox(height: 24),
                          InkWell(
                            key: const Key('example'),
                            onTap: () => setState(() => _translatedId = translated ? null : w.id),
                            child: Container(
                              width: double.infinity,
                              padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
                              decoration: const BoxDecoration(
                                  border: Border(left: BorderSide(color: amber, width: 2))),
                              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                Text(w.ex,
                                    style: const TextStyle(color: cream, fontSize: 18, height: 1.4)),
                                const SizedBox(height: 6),
                                Text(translated ? w.exVi : s['showEx'],
                                    style: TextStyle(
                                        color: cream.withValues(alpha: translated ? .9 : .65),
                                        fontSize: translated ? 17 : 14, height: 1.4)),
                              ]),
                            ),
                          ),
                          const SizedBox(height: 16),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(28, 8, 28, 16),
                child: Row(children: [
                  Expanded(
                    child: FilledButton.icon(
                      key: const Key('speak'),
                      style: FilledButton.styleFrom(
                          backgroundColor: amber, foregroundColor: ink,
                          minimumSize: const Size.fromHeight(56)),
                      onPressed: () => speakWord(context, c, w),
                      icon: const Icon(Icons.volume_up),
                      label: Text(s['listen'], style: const TextStyle(fontSize: 17)),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: OutlinedButton(
                      key: const Key('next'),
                      style: OutlinedButton.styleFrom(
                          foregroundColor: cream, minimumSize: const Size.fromHeight(56),
                          side: BorderSide(color: cream.withValues(alpha: .5))),
                      onPressed: c.next,
                      child: Text(s['next'], style: const TextStyle(fontSize: 17)),
                    ),
                  ),
                ]),
              ),
              if (showSetup)
                ListTile(
                  key: const Key('setup'),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 28),
                  leading: const Icon(Icons.lock_clock_outlined, color: amber),
                  title: Text(s['setupTitle'], style: const TextStyle(color: cream)),
                  trailing: const Icon(Icons.chevron_right, color: amber),
                  onTap: () => _open(GuideScreen(controller: c)),
                ),
              const BannerAdBox(),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Chữ to như đồng hồ; tự thu nhỏ để không bao giờ gãy giữa từ.
class _BigWord extends StatelessWidget {
  final String text;
  const _BigWord(this.text);

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        var size = text.contains(' ') ? 46.0 : 64.0;
        // Gộp kiểu chữ thừa hưởng (giãn chữ...) để số đo khớp với chữ Text vẽ ra.
        final base = DefaultTextStyle.of(context).style;
        TextStyle style(double z) => base.merge(TextStyle(
            fontFamily: 'serif', fontFamilyFallback: const ['Georgia'], letterSpacing: 0,
            color: cream, fontSize: z, height: 1.1, fontWeight: FontWeight.w700));
        final scaler = MediaQuery.textScalerOf(context);
        // Từ rộng nhất trong cụm.
        double widthAt(double z) {
          final p = TextPainter(
              text: TextSpan(text: text.replaceAll(' ', '\n'), style: style(z)),
              textDirection: TextDirection.ltr, textScaler: scaler)
            ..layout();
          final width = p.width;
          p.dispose();
          return width;
        }

        while (size > 10 && widthAt(size) > box.maxWidth - 1) {
          size -= 2;
        }
        return Text(text, key: const Key('word'), style: style(size));
      });
}
