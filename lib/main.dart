import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'config.dart';
import 'core/word.dart';
import 'screens/home_screen.dart';
import 'services/ad_service.dart';
import 'services/glance_controller.dart';
import 'services/native_bridge.dart';
import 'services/purchase_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks(
        const ['CMUdict'], await rootBundle.loadString('tool/CMUDICT_LICENSE.txt'));
  });
  final words = Word.parseAll(await rootBundle.loadString('assets/words.json'));
  final c = GlanceController(words, await SharedPreferences.getInstance(), NativeBridge());
  await c.init();
  await PurchaseService.instance.loadCached();
  runApp(GlanceApp(controller: c));
  unawaited(PurchaseService.instance.init());
  // Đợi giao diện hiện xong rồi mới hỏi đồng ý quảng cáo.
  WidgetsBinding.instance.addPostFrameCallback((_) => AdService.instance.init());
}

const ink = Color(0xFF2A0B0E);
const wine = Color(0xFF6E141C);
const cream = Color(0xFFFFF3E6);
const amber = Color(0xFFFFC27A);

class GlanceApp extends StatefulWidget {
  final GlanceController controller;
  const GlanceApp({super.key, required this.controller});
  @override
  State<GlanceApp> createState() => _GlanceAppState();
}

class _GlanceAppState extends State<GlanceApp> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.controller.startTicking();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.controller.stopTicking();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      widget.controller.refresh();
      widget.controller.startTicking();
    } else if (state == AppLifecycleState.paused) {
      widget.controller.stopTicking();
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: widget.controller,
        builder: (_, _) => MaterialApp(
          title: AppConfig.appName,
          debugShowCheckedModeBanner: false,
          locale: Locale(widget.controller.settings.lang),
          supportedLocales: const [Locale('vi'), Locale('en')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          theme: ThemeData(
            colorScheme: ColorScheme.fromSeed(seedColor: wine, surface: const Color(0xFFFFFBF7)),
            appBarTheme: const AppBarTheme(centerTitle: false),
          ),
          home: HomeScreen(controller: widget.controller),
        ),
      );
}
