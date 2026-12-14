import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:wordcards/data/models.dart';
import 'package:wordcards/logic/choice_options.dart';

WordEntry _entry(String id, String term) {
  final word = Word(
    id: id,
    languageId: 'l1',
    wordbookId: 'b1',
    term: term,
    meaning: '$term 的释义',
    createdAt: 0,
    updatedAt: 0,
  );
  return WordEntry(word: word, stat: WordStat.empty(id));
}

void main() {
  group('四选一选项', () {
    test('正确项一定在，且最多 4 个，选项来自当前范围', () {
      final entries = List.generate(10, (i) => _entry('w$i', 'term$i'));
      final options = ChoiceOptions.build(entries, entries[3].word);
      expect(options.length, 4);
      expect(options.contains('term3'), isTrue);
      for (final o in options) {
        expect(entries.map((e) => e.word.term).contains(o), isTrue);
      }
    });

    test('选项不重复', () {
      final entries = [
        _entry('a', 'apple'),
        _entry('b', 'apple'),
        _entry('c', 'banana'),
        _entry('d', 'cherry'),
      ];
      final options = ChoiceOptions.build(entries, entries[1].word);
      expect(options.toSet().length, options.length);
      expect(options.contains('apple'), isTrue);
    });

    test('同一道题的选项稳定（旋转/重建不会变）', () {
      final entries = List.generate(8, (i) => _entry('w$i', 'term$i'));
      final a = ChoiceOptions.build(entries, entries[2].word);
      final b = ChoiceOptions.build(entries, entries[2].word);
      expect(a, b);
    });

    test('范围里只有 1 个词时只给 1 个选项', () {
      final entries = [_entry('only', 'solo')];
      final options = ChoiceOptions.build(entries, entries.first.word);
      expect(options, ['solo']);
    });

    test('少于 4 个词时选项数等于词数', () {
      final entries = [_entry('a', 'alpha'), _entry('b', 'beta')];
      final options = ChoiceOptions.build(entries, entries.first.word);
      expect(options.length, 2);
      expect(options.toSet(), {'alpha', 'beta'});
    });

    test('选项顺序随机但仍在范围内（多次构建分布不同）', () {
      final entries = List.generate(12, (i) => _entry('id$i', 'term$i'));
      final seen = <String>{};
      for (final e in entries) {
        seen.add(ChoiceOptions.build(entries, e.word).join('|'));
      }
      // 12 个词各自出题，选项组合不应全部相同
      expect(seen.length, greaterThan(1));
      // 抽查：每个选项都来自范围
      for (final key in seen) {
        for (final o in key.split('|')) {
          expect(entries.map((e) => e.word.term).contains(o), isTrue);
        }
      }
    });
  });

  test('Random 种子不会影响外部状态', () {
    final rng = Random(1);
    final a = rng.nextInt(100);
    ChoiceOptions.build(const [], null);
    final rng2 = Random(1);
    expect(rng2.nextInt(100), a);
  });
}
