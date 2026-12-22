import 'dart:convert';
import 'schedule.dart';
import 'word.dart';

/// Cài đặt người dùng. Bất biến; đổi bằng [copyWith].
class Settings {
  static const intervalSec = 30;

  final Set<String> topics, levels, kinds;
  final QuietHours quiet;
  final double rate; // 0.5 chậm … 1.0 bình thường
  final bool lockEnabled, wallpaper; // chỉ dùng trên Android
  final String lang;

  const Settings({
    required this.topics, required this.levels, required this.kinds,
    this.quiet = const QuietHours(), this.rate = 0.9,
    this.lockEnabled = false, this.wallpaper = false, this.lang = 'vi',
  });

  factory Settings.defaults() => Settings(
        topics: allTopics.toSet(), levels: {'A2', 'B1'}, kinds: {'word', 'phrase'});

  Settings copyWith({
    Set<String>? topics, Set<String>? levels, Set<String>? kinds, QuietHours? quiet,
    double? rate, bool? lockEnabled, bool? wallpaper, String? lang,
  }) => Settings(
        topics: topics ?? this.topics, levels: levels ?? this.levels, kinds: kinds ?? this.kinds,
        quiet: quiet ?? this.quiet, rate: rate ?? this.rate,
        lockEnabled: lockEnabled ?? this.lockEnabled, wallpaper: wallpaper ?? this.wallpaper,
        lang: lang ?? this.lang,
      );

  bool matches(Word w) =>
      topics.contains(w.topic) && levels.contains(w.level) && kinds.contains(w.kind);

  /// Hai cài đặt có lọc ra cùng một bộ từ không.
  bool sameFilter(Settings o) =>
      _eq(topics, o.topics) && _eq(levels, o.levels) && _eq(kinds, o.kinds);
  static bool _eq(Set<String> a, Set<String> b) => a.length == b.length && a.containsAll(b);

  String encode() => jsonEncode({
        'topics': topics.toList(), 'levels': levels.toList(), 'kinds': kinds.toList(),
        'quietOn': quiet.on, 'quietStart': quiet.start, 'quietEnd': quiet.end,
        'rate': rate, 'lockEnabled': lockEnabled, 'wallpaper': wallpaper, 'lang': lang,
      });

  factory Settings.decode(String? raw) {
    final d = Settings.defaults();
    if (raw == null) return d;
    try {
      final j = jsonDecode(raw) as Map<String, dynamic>;
      Set<String> pick(String k, Iterable<String> valid, Set<String> def) {
        final s = (j[k] as List).cast<String>().where(valid.contains).toSet();
        return s.isEmpty ? def : s;
      }
      return Settings(
        topics: pick('topics', allTopics, d.topics),
        levels: pick('levels', allLevels, d.levels),
        kinds: pick('kinds', const ['word', 'phrase'], d.kinds),
        quiet: QuietHours(on: j['quietOn'], start: j['quietStart'], end: j['quietEnd']),
        rate: (j['rate'] as num).toDouble(),
        lockEnabled: j['lockEnabled'], wallpaper: j['wallpaper'], lang: j['lang'],
      );
    } catch (_) {
      return d; // dữ liệu hỏng -> về mặc định, không để app chết lúc mở
    }
  }
}
