import 'dart:convert';

class Word {
  final int id;
  final String kind, text, inline, ipa, pos, mean, ex, exVi, level, topic;

  const Word({
    required this.id, required this.kind, required this.text, required this.inline,
    required this.ipa, required this.pos, required this.mean, required this.ex,
    required this.exVi, required this.level, required this.topic,
  });

  bool get isPhrase => kind == 'phrase';

  factory Word.fromJson(Map<String, dynamic> j) => Word(
        id: j['id'], kind: j['kind'], text: j['text'], inline: j['inline'], ipa: j['ipa'],
        pos: j['pos'], mean: j['mean'], ex: j['ex'], exVi: j['exVi'],
        level: j['level'], topic: j['topic'],
      );

  /// Phần gửi sang widget/thông báo.
  Map<String, dynamic> toDeck() => {
        'text': text, 'inline': inline, 'ipa': ipa, 'pos': pos,
        'mean': mean, 'ex': ex, 'exVi': exVi,
      };

  static List<Word> parseAll(String raw) =>
      (jsonDecode(raw) as List).map((e) => Word.fromJson(e)).toList();
}

const allTopics = [
  'daily', 'work', 'travel', 'food', 'health',
  'feeling', 'money', 'nature', 'study', 'social',
];
const allLevels = ['A2', 'B1', 'B2'];
