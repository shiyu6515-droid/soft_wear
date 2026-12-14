import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wordcards/logic/plan_pack.dart';
import 'package:wordcards/logic/word_import.dart';

Map<String, List<Map<String, Object?>>> sampleRaw() => <String, List<Map<String, Object?>>>{
      'languages': [
        {'id': 'l1', 'name': '英语', 'code': 'en', 'created_at': 1, 'sort_order': 0},
        {'id': 'l2', 'name': '日语', 'code': 'ja', 'created_at': 2, 'sort_order': 1},
      ],
      'wordbooks': [
        {'id': 'b1', 'language_id': 'l1', 'name': '四级词汇', 'created_at': 1, 'updated_at': 1},
        {'id': 'b2', 'language_id': 'l2', 'name': 'N2', 'created_at': 2, 'updated_at': 2},
      ],
      'units': [
        {'id': 'u1', 'wordbook_id': 'b1', 'name': '单元 1', 'sort_order': 0, 'created_at': 1, 'updated_at': 1},
      ],
      'words': [
        {
          'id': 'w1',
          'language_id': 'l1',
          'wordbook_id': 'b1',
          'unit_id': 'u1',
          'term': 'apple',
          'phonetic': '/ˈæpl/',
          'part_of_speech': 'n.',
          'meaning': '苹果',
          'answers': '["apples"]',
          'created_at': 1,
          'updated_at': 1,
        },
        {
          'id': 'w2',
          'language_id': 'l1',
          'wordbook_id': 'b1',
          'unit_id': null,
          'term': 'banana',
          'phonetic': '',
          'part_of_speech': 'n.',
          'meaning': '香蕉',
          'answers': '',
          'created_at': 2,
          'updated_at': 2,
        },
        {
          'id': 'w3',
          'language_id': 'l2',
          'wordbook_id': 'b2',
          'unit_id': null,
          'term': 'ねこ',
          'phonetic': '',
          'part_of_speech': 'n.',
          'meaning': '猫',
          'answers': '',
          'created_at': 3,
          'updated_at': 3,
        },
      ],
      'word_stats': [
        {
          'word_id': 'w1',
          'wrong_count': 2,
          'correct_streak': 1,
          'correct_count': 3,
          'wrong_total': 2,
          'last_wrong_at': 100,
          'last_studied_at': 200,
          'last_known': 1,
          'in_wrong_book': 1,
          'weight': 4.2,
        },
      ],
      'study_records': [
        {'id': 's1', 'word_id': 'w1', 'known': 1, 'created_at': 200},
      ],
      'test_records': [
        {'id': 't1', 'word_id': 'w1', 'wordbook_id': 'b1', 'unit_id': 'u1', 'correct': 1, 'input': 'apple', 'created_at': 200},
      ],
      'wrong_records': [
        {'id': 'r1', 'word_id': 'w1', 'wordbook_id': 'b1', 'unit_id': 'u1', 'input': 'aple', 'created_at': 150},
      ],
    };

void main() {
  group('.wcard 打包', () {
    test('完整方案可打包并解析回来', () {
      final package = PlanPacker.build(
        raw: sampleRaw(),
        scopeType: PlanScopeType.full,
        languageId: 'l1',
        wordbookId: 'b1',
        languageName: '英语',
        wordbookName: '四级词汇',
      );
      expect(package.fileName.endsWith('.wcard'), isTrue);
      expect(package.wordCount, 3);

      final parsed = PlanPacker.parse(package.bytes);
      expect(parsed.schemaVersion, 1);
      expect(parsed.words().length, 3);
      expect(parsed.tables['word_stats']!.length, 1);
      expect(parsed.tables['wrong_records']!.length, 1);
      expect(parsed.scope, PlanScopeType.full);
    });

    test('单元范围只包含该单元的词', () {
      final package = PlanPacker.build(
        raw: sampleRaw(),
        scopeType: PlanScopeType.unit,
        languageId: 'l1',
        wordbookId: 'b1',
        unitId: 'u1',
        languageName: '英语',
        wordbookName: '四级词汇',
        unitName: '单元 1',
      );
      expect(package.wordCount, 1);
      final parsed = PlanPacker.parse(package.bytes);
      expect(parsed.tables['words']!.single['id'], 'w1');
      expect(parsed.tables['word_stats']!.single['word_id'], 'w1');
      expect(parsed.scopeLabel, '英语 / 四级词汇 / 单元 1');
    });

    test('data.json 被篡改时 sha256 校验失败', () {
      final package = PlanPacker.build(raw: sampleRaw(), scopeType: PlanScopeType.full);
      // 重新打一个包：只改 data.json 内容，manifest 里的 sha256 保持原值
      final decoded = ZipDecoder().decodeBytes(package.bytes);
      final out = Archive();
      for (final f in decoded.files) {
        final bytes = <int>[...(f.content as List<int>)];
        if (f.name == 'data.json') {
          final text = utf8.decode(bytes).replaceFirst('apple', 'app1e');
          final tampered = utf8.encode(text);
          out.addFile(ArchiveFile(f.name, tampered.length, tampered));
        } else {
          out.addFile(ArchiveFile(f.name, bytes.length, bytes));
        }
      }
      final tamperedBytes = Uint8List.fromList(ZipEncoder().encode(out)!);
      expect(() => PlanPacker.parse(tamperedBytes), throwsA(isA<FormatException>()));
    });

    test('仓库里的样例 .wcard 能被解析', () {
      final file = File('samples/sample-full-plan.wcard');
      expect(file.existsSync(), isTrue, reason: '样例文件缺失：samples/sample-full-plan.wcard');
      final plan = PlanPacker.parse(file.readAsBytesSync());
      expect(plan.wordCount, 10);
      expect(plan.bookCount, 1);
      expect(plan.unitCount, 2);
      expect(plan.tables['word_stats']!.length, 7);
      expect(plan.tables['wrong_records']!.length, 4);
    });

    test('单 JSON 方案也能导入', () {
      final json = jsonEncode(<String, Object?>{
        'schemaVersion': 1,
        'appVersion': '1.0.0',
        'exportedAt': '2026-01-01T00:00:00.000',
        'scope': {'type': 'full'},
        'tables': sampleRaw(),
      });
      final parsed = PlanPacker.parse(Uint8List.fromList(utf8.encode(json)));
      expect(parsed.tables['words']!.length, 3);
      expect(parsed.scope, PlanScopeType.full);
    });

    test('未来版本拒绝导入', () {
      final json = jsonEncode(<String, Object?>{
        'schemaVersion': 99,
        'appVersion': '9.0.0',
        'exportedAt': '2030-01-01T00:00:00.000',
        'tables': sampleRaw(),
      });
      expect(() => PlanPacker.parse(Uint8List.fromList(utf8.encode(json))), throwsA(isA<FormatException>()));
    });

    test('随机文件报格式错误', () {
      expect(
        () => PlanPacker.parse(Uint8List.fromList(utf8.encode('hello world'))),
        throwsA(isA<FormatException>()),
      );
    });
  });

  group('单词文件解析', () {
    test('CSV 带表头', () {
      const csv = 'term,phonetic,pos,meaning,answers,unit\n'
          'apple,/ˈæpl/,n.,苹果,apples,单元 1\n'
          'banana,,n.,香蕉,,单元 2\n';
      final drafts = WordFileParser.parseCsv(csv);
      expect(drafts.length, 2);
      expect(drafts.first.term, 'apple');
      expect(drafts.first.answers, ['apples']);
      expect(drafts.first.unitName, '单元 1');
      expect(drafts[1].meaning, '香蕉');
    });

    test('CSV 无表头按顺序解析', () {
      const csv = 'apple,/ˈæpl/,n.,苹果\nbanana,,n.,香蕉\n';
      final drafts = WordFileParser.parseCsv(csv);
      expect(drafts.length, 2);
      expect(drafts.first.partOfSpeech, 'n.');
      expect(drafts.first.meaning, '苹果');
    });

    test('CSV 引号与逗号', () {
      const csv = 'term,meaning\n"hello, world","你好，世界"\n';
      final drafts = WordFileParser.parseCsv(csv);
      expect(drafts.single.term, 'hello, world');
      expect(drafts.single.meaning, '你好，世界');
    });

    test('带 UTF-8 BOM 的 CSV 仍能识别表头', () {
      const csv = '\uFEFFterm,meaning\napple,苹果\n';
      final drafts = WordFileParser.parse(csv, isJson: false);
      expect(drafts.length, 1);
      expect(drafts.single.term, 'apple');
      expect(drafts.single.meaning, '苹果');
    });

    test('JSON 数组', () {
      const json = '[{"term":"apple","meaning":"苹果","answers":["apples"],"unit":"单元 1"}]';
      final drafts = WordFileParser.parseJson(json);
      expect(drafts.single.term, 'apple');
      expect(drafts.single.answers, ['apples']);
      expect(drafts.single.unitName, '单元 1');
    });
  });
}

extension on ParsedPlan {
  List<Map<String, Object?>> words() => tables['words'] ?? const <Map<String, Object?>>[];
}
