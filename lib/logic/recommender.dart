import 'dart:math';

import '../data/models.dart';

/// 推荐算法（只在当前选择范围内部生效）。
///
/// 权重规则：
/// - 基础权重 1.0；
/// - 每次错误 +0.9，进错题本再 +1.6；
/// - 连续答对每次 -0.45（最多抵扣 4 次）；
/// - 最近 7 天内错过的词额外加权（1 天内 +2.0，3 天内 +1.2，7 天内 +0.6）；
/// - 连续答对 >= 5 次 → 权重 0（暂时不再主动推荐，仍可在词库中复习）；
/// - 最低权重 0.15，避免任何词永远不出现。
class Recommender {
  const Recommender._();

  static const int streakMasteryThreshold = 3;
  static const int streakSuppressThreshold = 5;

  static double computeWeight({
    required int wrongCount,
    required int correctStreak,
    required int? lastWrongAt,
    required bool inWrongBook,
    DateTime? now,
  }) {
    if (correctStreak >= streakSuppressThreshold) return 0.0;

    final current = now ?? DateTime.now();
    var weight = 1.0;
    weight += wrongCount * 0.9;
    if (inWrongBook) weight += 1.6;
    weight -= min(correctStreak, 4) * 0.45;

    if (lastWrongAt != null) {
      final diff = current.difference(DateTime.fromMillisecondsSinceEpoch(lastWrongAt));
      final hours = diff.inHours;
      if (hours <= 24) {
        weight += 2.0;
      } else if (hours <= 72) {
        weight += 1.2;
      } else if (hours <= 168) {
        weight += 0.6;
      }
    }

    if (weight < 0.15) weight = 0.15;
    return double.parse(weight.toStringAsFixed(3));
  }

  /// 当前范围是否已经有学习记录（用于「初期随机」判断）。
  static bool isColdStart(List<WordEntry> entries) {
    return entries.every((e) => e.stat.lastStudiedAt == null);
  }

  /// 在范围内挑下一个词，返回索引；[excludeId] 用于避免连续重复。
  ///
  /// 返回 -1 表示范围为空。
  static int pick(
    List<WordEntry> entries, {
    String? excludeId,
    Random? random,
  }) {
    if (entries.isEmpty) return -1;
    final rng = random ?? Random();

    final candidates = <int>[];
    for (var i = 0; i < entries.length; i++) {
      if (entries[i].word.id != excludeId) candidates.add(i);
    }
    final pool = candidates.isEmpty ? List<int>.generate(entries.length, (i) => i) : candidates;
    if (pool.length == 1) return pool.first;

    // 初期随机：没有学习记录时等概率取，仍然避开连续重复。
    if (isColdStart(entries)) {
      return pool[rng.nextInt(pool.length)];
    }

    final weights = <double>[];
    var total = 0.0;
    for (final index in pool) {
      final w = entries[index].stat.weight;
      final effective = w <= 0 ? 0.0 : w;
      weights.add(effective);
      total += effective;
    }

    // 全部权重为 0（都背熟了）：退化为随机复习。
    if (total <= 0) {
      return pool[rng.nextInt(pool.length)];
    }

    var r = rng.nextDouble() * total;
    for (var i = 0; i < pool.length; i++) {
      r -= weights[i];
      if (r <= 0) return pool[i];
    }
    return pool.last;
  }

  /// 为错题本 / 词库列表生成「优先级」用于排序展示。
  static double priority(WordStat stat, {DateTime? now}) {
    return computeWeight(
      wrongCount: stat.wrongCount,
      correctStreak: stat.correctStreak,
      lastWrongAt: stat.lastWrongAt,
      inWrongBook: stat.inWrongBook,
      now: now,
    );
  }
}
