/// 文本与答案判定工具。
library;

/// 归一化用户输入：去首尾空格、转小写、压缩内部连续空白。
/// 判定答案时忽略大小写与首尾空格。
String normalizeAnswer(String input) {
  return input.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
}

/// 判断 [input] 是否命中 [accepted] 中任意一个可接受答案。
/// [accepted] 通常包含主单词本身 + 用户配置的别名答案。
bool answerMatches(String input, List<String> accepted) {
  final normalized = normalizeAnswer(input);
  if (normalized.isEmpty) return false;
  for (final candidate in accepted) {
    if (candidate.trim().isEmpty) continue;
    if (normalizeAnswer(candidate) == normalized) return true;
  }
  return false;
}

/// 把 "hello, hi, hey" 或 JSON 数组字符串解析成答案列表。
List<String> parseAnswers(Object? raw) {
  if (raw == null) return const <String>[];
  if (raw is List) {
    return raw.map((e) => '$e'.trim()).where((e) => e.isNotEmpty).toList(growable: false);
  }
  final text = '$raw'.trim();
  if (text.isEmpty) return const <String>[];
  if (text.startsWith('[')) {
    // 轻量解析：避免为了一个字符串数组引入额外依赖
    final inner = text.substring(1, text.endsWith(']') ? text.length - 1 : text.length);
    return inner
        .split(',')
        .map((e) => e.replaceAll('"', '').replaceAll("'", '').trim())
        .where((e) => e.isNotEmpty)
        .toList(growable: false);
  }
  return text
      .split(RegExp(r'[,，;；/|]'))
      .map((e) => e.trim())
      .where((e) => e.isNotEmpty)
      .toList(growable: false);
}

String joinAnswers(List<String> answers) => answers.join(', ');

/// 超长文本截断，用于列表摘要。
String ellipsis(String text, int max) {
  if (text.length <= max) return text;
  return '${text.substring(0, max)}…';
}
