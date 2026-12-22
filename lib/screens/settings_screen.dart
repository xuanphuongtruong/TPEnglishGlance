import 'dart:io';
import 'package:flutter/material.dart';
import '../config.dart';
import '../core/schedule.dart';
import '../core/settings.dart';
import '../core/word.dart';
import '../services/glance_controller.dart';
import '../services/purchase_service.dart';
import '../strings.dart';
import 'guide_screen.dart';
import 'home_screen.dart';

/// Xin quyền rồi bật thông báo màn khóa. Trả về false nếu bị từ chối.
Future<bool> enableLockScreen(GlanceController c) async {
  final ok = await c.bridge.requestNotifications();
  if (ok) await c.update(c.settings.copyWith(lockEnabled: true));
  return ok;
}

class SettingsScreen extends StatelessWidget {
  final GlanceController controller;
  const SettingsScreen({super.key, required this.controller});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
      listenable: controller, builder: (context, _) => _build(context, controller.settings));

  Widget _build(BuildContext context, Settings st) {
    final s = S.of(context), c = controller;
    void toast(String m) => ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(m)));

    Widget head(String t) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 24, 16, 8),
        child: Text(t, style: Theme.of(context).textTheme.titleMedium
            ?.copyWith(color: Theme.of(context).colorScheme.primary)));

    Widget chips(Set<String> sel, List<String> all, String Function(String) name,
            Settings Function(Set<String>) apply) =>
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: Wrap(spacing: 8, children: [
            for (final v in all)
              FilterChip(
                key: Key('chip_$v'),
                label: Text(name(v)),
                selected: sel.contains(v),
                onSelected: (on) {
                  final n = {...sel};
                  on ? n.add(v) : n.remove(v);
                  if (n.isEmpty) return toast(s['atLeast']);
                  c.update(apply(n));
                },
              ),
          ]),
        );

    Widget time(String label, int min, QuietHours Function(int) apply) => ListTile(
          title: Text(label),
          trailing: Text(TimeOfDay(hour: min ~/ 60, minute: min % 60).format(context),
              style: Theme.of(context).textTheme.titleMedium),
          onTap: () async {
            final t = await showTimePicker(
                context: context, initialTime: TimeOfDay(hour: min ~/ 60, minute: min % 60));
            if (t != null) c.update(c.settings.copyWith(quiet: apply(t.hour * 60 + t.minute)));
          },
        );
    final q = st.quiet;

    return Scaffold(
      appBar: AppBar(title: Text(s['settings'])),
      body: ListView(padding: const EdgeInsets.only(bottom: 40), children: [
        head(s['lockscreen']),
        if (Platform.isAndroid) ...[
          SwitchListTile(
            key: const Key('lockEnabled'),
            title: Text(s['lockOn']), subtitle: Text(s['lockSub']),
            value: st.lockEnabled,
            onChanged: (on) async {
              if (!on) return c.update(c.settings.copyWith(lockEnabled: false));
              if (!await enableLockScreen(c)) toast(s['gA1no']);
            },
          ),
          SwitchListTile(
            key: const Key('wallpaper'),
            title: Text(s['wallOn']), subtitle: Text(s['wallSub']),
            value: st.wallpaper,
            onChanged: !st.lockEnabled ? null : (on) async {
              if (on) {
                final ok = await showDialog<bool>(context: context, builder: (d) => AlertDialog(
                  title: Text(s['wallAskT']), content: Text(s['wallAsk']),
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(d, false), child: Text(s['cancel'])),
                    FilledButton(onPressed: () => Navigator.pop(d, true), child: Text(s['replace'])),
                  ],
                ));
                if (ok != true) return;
              }
              await c.update(c.settings.copyWith(wallpaper: on));
            },
          ),
        ],
        ListTile(
          title: Text(s['guide']), leading: const Icon(Icons.help_outline),
          onTap: () => Navigator.push(context,
              MaterialPageRoute(builder: (_) => GuideScreen(controller: c))),
        ),
        head(s['content']),
        chips(st.kinds, const ['word', 'phrase'], (v) => s[v], (n) => st.copyWith(kinds: n)),
        chips(st.levels, allLevels, (v) => v, (n) => st.copyWith(levels: n)),
        chips(st.topics, allTopics, (v) => s['t_$v'], (n) => st.copyWith(topics: n)),
        Padding(padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
            child: Text('${c.deck.length} ${s['count']}', key: const Key('deckCount'))),
        head(s['night']),
        SwitchListTile(
          title: Text(s['nightOn']), value: q.on,
          onChanged: (on) => c.update(st.copyWith(
              quiet: QuietHours(on: on, start: q.start, end: q.end))),
        ),
        if (q.on) ...[
          time(s['from'], q.start, (m) => QuietHours(on: true, start: m, end: c.settings.quiet.end)),
          time(s['to'], q.end, (m) => QuietHours(on: true, start: c.settings.quiet.start, end: m)),
        ],
        head(s['rate']),
        Row(children: [
          Expanded(child: _RateSlider(value: st.rate,
              onDone: (v) => c.update(c.settings.copyWith(rate: v)))),
          TextButton.icon(
              onPressed: () => speakWord(context, c, c.current),
              icon: const Icon(Icons.volume_up), label: Text(s['try'])),
          const SizedBox(width: 8),
        ]),
        head(s['language']),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: SegmentedButton<String>(
            segments: const [
              ButtonSegment(value: 'vi', label: Text('Tiếng Việt')),
              ButtonSegment(value: 'en', label: Text('English')),
            ],
            selected: {st.lang},
            onSelectionChanged: (v) => c.update(st.copyWith(lang: v.first)),
          ),
        ),
        head(s['removeAds']),
        ListenableBuilder(
          listenable: Listenable.merge(
              [PurchaseService.instance.premium, PurchaseService.instance.product]),
          builder: (_, _) {
            final p = PurchaseService.instance;
            if (p.premium.value) {
              return ListTile(leading: const Icon(Icons.check_circle), title: Text(s['bought']));
            }
            return ListTile(
              title: Text(s['once']),
              trailing: _BuyButton(
                label: p.product.value?.price ?? AppConfig.fallbackPrice,
                onBuy: () async {
                  if (!await p.buy()) toast(s['storeErr']);
                },
              ),
            );
          },
        ),
        ListTile(
          title: Text(s['restore']),
          onTap: () async => toast(
              await PurchaseService.instance.restore() ? s['restoreSent'] : s['storeErr']),
        ),
        ListTile(
          title: Text(s['licenses']),
          onTap: () => showLicensePage(context: context, applicationName: AppConfig.appName),
        ),
      ]),
    );
  }
}

/// Khóa nút trong lúc chờ cửa hàng để không bấm mua hai lần.
class _BuyButton extends StatefulWidget {
  final String label;
  final Future<void> Function() onBuy;
  const _BuyButton({required this.label, required this.onBuy});
  @override
  State<_BuyButton> createState() => _BuyButtonState();
}

class _BuyButtonState extends State<_BuyButton> {
  bool _busy = false;
  @override
  Widget build(BuildContext context) => FilledButton(
        key: const Key('buy'),
        onPressed: _busy ? null : () async {
          setState(() => _busy = true);
          await widget.onBuy();
          if (mounted) setState(() => _busy = false);
        },
        child: _busy
            ? const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2))
            : Text(widget.label),
      );
}

class _RateSlider extends StatefulWidget {
  final double value;
  final ValueChanged<double> onDone;
  const _RateSlider({required this.value, required this.onDone});
  @override
  State<_RateSlider> createState() => _RateSliderState();
}

class _RateSliderState extends State<_RateSlider> {
  late double _v = widget.value;
  @override
  Widget build(BuildContext context) => Slider(
        min: .5, max: 1.2, divisions: 7, value: _v.clamp(.5, 1.2),
        label: '${_v.toStringAsFixed(1)}×',
        onChanged: (v) => setState(() => _v = v),
        onChangeEnd: widget.onDone,
      );
}
