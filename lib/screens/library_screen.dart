import 'package:flutter/material.dart';
import '../core/word.dart';
import '../services/glance_controller.dart';
import '../strings.dart';
import '../widgets/banner_ad_box.dart';
import 'home_screen.dart';

class LibraryScreen extends StatefulWidget {
  final GlanceController controller;
  const LibraryScreen({super.key, required this.controller});
  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

/// Bỏ dấu tiếng Việt để gõ "an ngon" vẫn ra "ăn ngon".
String fold(String s) {
  const groups = {
    'a': 'àáảãạăằắẳẵặâầấẩẫậ', 'e': 'èéẻẽẹêềếểễệ', 'i': 'ìíỉĩị',
    'o': 'òóỏõọôồốổỗộơờớởỡợ', 'u': 'ùúủũụưừứửữự', 'y': 'ỳýỷỹỵ', 'd': 'đ',
  };
  final b = StringBuffer();
  for (final ch in s.toLowerCase().split('')) {
    b.write(groups.entries.where((g) => g.value.contains(ch)).firstOrNull?.key ?? ch);
  }
  return b.toString();
}

class _LibraryScreenState extends State<LibraryScreen> {
  String _q = '';
  String? _topic, _level, _kind;
  int? _open;
  late final _folded = {
    for (final w in widget.controller.words) w.id: fold('${w.text}\n${w.mean}'),
  };

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final q = fold(_q.trim());
    final list = widget.controller.words
        .where((w) =>
            (_topic == null || w.topic == _topic) &&
            (_level == null || w.level == _level) &&
            (_kind == null || w.kind == _kind) &&
            (q.isEmpty || _folded[w.id]!.contains(q)))
        .toList()
      ..sort((a, b) => a.text.toLowerCase().compareTo(b.text.toLowerCase()));

    Widget menu(String key, String label, String? value, List<String> values,
            String Function(String) name, void Function(String?) set) =>
        Padding(
          padding: const EdgeInsets.only(right: 8),
          child: PopupMenuButton<String>(
            key: Key('filter_$key'),
            onSelected: (v) => setState(() => set(v.isEmpty ? null : v)),
            itemBuilder: (_) => [
              PopupMenuItem(value: '', child: Text(s['all'])),
              for (final v in values) PopupMenuItem(value: v, child: Text(name(v))),
            ],
            child: Chip(
              label: Row(mainAxisSize: MainAxisSize.min, children: [
                Text(value == null ? label : name(value)),
                const Icon(Icons.arrow_drop_down, size: 20),
              ]),
              backgroundColor:
                  value == null ? null : Theme.of(context).colorScheme.secondaryContainer,
            ),
          ),
        );

    return Scaffold(
      appBar: AppBar(title: Text(s['library'])),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          child: TextField(
            key: const Key('search'),
            onChanged: (v) => setState(() => _q = v),
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
                hintText: s['search'], prefixIcon: const Icon(Icons.search),
                border: const OutlineInputBorder(), isDense: true),
          ),
        ),
        Align(alignment: Alignment.centerLeft, child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(children: [
            menu('topic', s['topics'], _topic, allTopics, (v) => s['t_$v'], (v) => _topic = v),
            menu('level', s['levels'], _level, allLevels, (v) => v, (v) => _level = v),
            menu('kind', s['kind'], _kind, const ['word', 'phrase'], (v) => s[v], (v) => _kind = v),
            Text('${list.length} ${s['count']}', key: const Key('count')),
          ]),
        )),
        Expanded(
          child: list.isEmpty
              ? Center(child: Padding(
                  padding: const EdgeInsets.all(32),
                  child: Text(s['noResult'], textAlign: TextAlign.center)))
              : ListView.builder(
                  itemCount: list.length,
                  itemBuilder: (_, i) {
                    final w = list[i];
                    return ListTile(
                      title: Text.rich(TextSpan(children: [
                        TextSpan(text: w.text, style: const TextStyle(fontWeight: FontWeight.w600)),
                        TextSpan(text: '  ${w.ipa}', style: Theme.of(context).textTheme.bodySmall),
                      ])),
                      subtitle: Text(_open == w.id ? '${w.mean}\n${w.ex}\n${w.exVi}' : w.mean),
                      onTap: () => setState(() => _open = _open == w.id ? null : w.id),
                      trailing: IconButton(
                        tooltip: s['listen'],
                        icon: const Icon(Icons.volume_up_outlined),
                        onPressed: () => speakWord(context, widget.controller, w),
                      ),
                    );
                  }),
        ),
        const BannerAdBox(),
      ]),
    );
  }
}
