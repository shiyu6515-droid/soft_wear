import 'dart:math';

import '../data/models.dart';

/// 四选一选项生成：正确项 + 从当前范围里抽的 3 个干扰项。
///
/// 用词的稳定 ID 做种子，保证同一道题在旋转屏幕 / 重建界面后选项不变；
/// 选项只来自当前选择范围（scope），不会跨词库。
class ChoiceOptions {
  const ChoiceOptions._();

  static const int maxOptions = 4;

  static List<String> build(List<WordEntry> entries, Word? current) {
    if (current == null) return const <String>[];
    final correct = current.term;
    final seen = <String>{correct};
    final others = <String>[];
    for (final e in entries) {
      final t = e.word.term;
      if (seen.add(t)) others.add(t);
    }
    final rng = Random(_seed(current.id));
    others.shuffle(rng);
    final result = <String>[correct];
    for (final t in others) {
      if (result.length >= maxOptions) break;
      result.add(t);
    }
    if (result.length > 1) result.shuffle(rng);
    return result;
  }

  static int _seed(String id) {
    var h = 17;
    for (final c in id.codeUnits) {
      h = (h * 31 + c) & 0x7fffffff;
    }
    return h;
  }
}
