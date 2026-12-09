import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:wordcards/core/text_utils.dart';
import 'package:wordcards/data/models.dart';
import 'package:wordcards/logic/recommender.dart';

WordEntry entry({
  required String id,
  int wrongCount = 0,
  int streak = 0,
  bool inWrongBook = false,
  int? lastWrongAt,
  int? lastStudiedAt,
  double? weight,
}) {
  final now = DateTime.now().millisecondsSinceEpoch;
  final stat = WordStat(
    wordId: id,
    wrongCount: wrongCount,
    correctStreak: streak,
    lastWrongAt: lastWrongAt,
    lastStudiedAt: lastStudiedAt,
    inWrongBook: inWrongBook,
    weight: weight ??
        Recommender.computeWeight(
          wrongCount: wrongCount,
          correctStreak: streak,
          lastWrongAt: lastWrongAt,
          inWrongBook: inWrongBook,
        ),
  );
  final word = Word(
    id: id,
    languageId: 'l1',
    wordbookId: 'b1',
    term: 'word_$id',
    meaning: '释义 $id',
    createdAt: now,
    updatedAt: now,
  );
  return WordEntry(word: word, stat: stat);
}

void main() {
  group('答案判定', () {
    test('忽略大小写与首尾空格', () {
      expect(answerMatches('  Apple ', const ['apple']), isTrue);
      expect(answerMatches('APPLE', const ['apple']), isTrue);
      expect(answerMatches('apples', const ['apple']), isFalse);
    });

    test('支持多个可接受答案', () {
      const accepted = ['colour', 'color'];
      expect(answerMatches('Color', accepted), isTrue);
      expect(answerMatches('colour', accepted), isTrue);
      expect(answerMatches('colours', accepted), isFalse);
    });

    test('空输入不通过', () {
      expect(answerMatches('   ', const ['apple']), isFalse);
    });

    test('Word.accepts 使用主单词 + 别名', () {
      final word = Word(
        id: 'w1',
        languageId: 'l1',
        wordbookId: 'b1',
        term: 'gray',
        answers: const ['grey'],
        createdAt: 0,
        updatedAt: 0,
      );
      expect(word.accepts('GREY'), isTrue);
      expect(word.accepts('gray'), isTrue);
      expect(word.accepts('groy'), isFalse);
    });
  });

  group('推荐权重', () {
    test('连续答对 3 次仍会推荐，5 次后权重为 0', () {
      final w3 = Recommender.computeWeight(wrongCount: 2, correctStreak: 3, lastWrongAt: null, inWrongBook: false);
      final w5 = Recommender.computeWeight(wrongCount: 2, correctStreak: 5, lastWrongAt: null, inWrongBook: false);
      expect(w3, greaterThan(0));
      expect(w5, 0);
    });

    test('错误次数越多权重越高', () {
      final low = Recommender.computeWeight(wrongCount: 0, correctStreak: 0, lastWrongAt: null, inWrongBook: false);
      final high = Recommender.computeWeight(wrongCount: 4, correctStreak: 0, lastWrongAt: null, inWrongBook: false);
      expect(high, greaterThan(low));
    });

    test('连续答对降低权重', () {
      final streak0 = Recommender.computeWeight(wrongCount: 3, correctStreak: 0, lastWrongAt: null, inWrongBook: false);
      final streak2 = Recommender.computeWeight(wrongCount: 3, correctStreak: 2, lastWrongAt: null, inWrongBook: false);
      expect(streak2, lessThan(streak0));
    });

    test('最近错误额加权', () {
      final recent = Recommender.computeWeight(
        wrongCount: 1,
        correctStreak: 0,
        lastWrongAt: DateTime.now().millisecondsSinceEpoch,
        inWrongBook: true,
      );
      final old = Recommender.computeWeight(
        wrongCount: 1,
        correctStreak: 0,
        lastWrongAt: DateTime.now().subtract(const Duration(days: 60)).millisecondsSinceEpoch,
        inWrongBook: true,
      );
      expect(recent, greaterThan(old));
    });

    test('权重有下限，不会为负', () {
      final w = Recommender.computeWeight(
        wrongCount: 0,
        correctStreak: 4,
        lastWrongAt: DateTime.now().subtract(const Duration(days: 100)).millisecondsSinceEpoch,
        inWrongBook: false,
      );
      expect(w, greaterThanOrEqualTo(0));
      expect(w, lessThanOrEqualTo(1.0));
    });
  });

  group('推荐取词', () {
    test('空范围返回 -1', () {
      expect(Recommender.pick(const <WordEntry>[]), -1);
    });

    test('避免连续重复', () {
      final entries = List<WordEntry>.generate(5, (i) => entry(id: '$i', lastStudiedAt: 1));
      final rng = Random(7);
      for (var i = 0; i < 200; i++) {
        final picked = Recommender.pick(entries, excludeId: '2', random: rng);
        expect(picked, isNot(2));
      }
    });

    test('只有一个词时仍然返回它', () {
      final entries = [entry(id: 'only')];
      expect(Recommender.pick(entries, excludeId: 'only'), 0);
    });

    test('初期随机分布比较均匀', () {
      final entries = List<WordEntry>.generate(4, (i) => entry(id: '$i'));
      final counts = List<int>.filled(4, 0);
      final rng = Random(42);
      for (var i = 0; i < 4000; i++) {
        counts[Recommender.pick(entries, random: rng)] += 1;
      }
      for (final c in counts) {
        expect(c, greaterThan(600));
      }
    });

    test('错题更容易被抽到', () {
      final entries = [
        entry(id: 'ok', lastStudiedAt: 1),
        entry(id: 'bad', wrongCount: 6, inWrongBook: true, lastWrongAt: DateTime.now().millisecondsSinceEpoch, lastStudiedAt: 1),
      ];
      final rng = Random(3);
      var badPicked = 0;
      for (var i = 0; i < 500; i++) {
        if (Recommender.pick(entries, random: rng) == 1) badPicked++;
      }
      expect(badPicked, greaterThan(250));
    });
  });
}
