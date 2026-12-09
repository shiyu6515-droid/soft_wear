import 'dart:convert';

import '../data/models.dart';

/// 词库导出（CSV / JSON），字段与导入格式对称。
class WordExporter {
  const WordExporter._();

  static String toCsv(List<Word> words, {Map<String, String> unitNames = const {}}) {
    final buffer = StringBuffer()
      ..writeln('term,phonetic,pos,meaning,answers,unit');
    for (final w in words) {
      buffer.writeln(
        [
          _escape(w.term),
          _escape(w.phonetic),
          _escape(w.partOfSpeech),
          _escape(w.meaning),
          _escape(w.answers.join('|')),
          _escape(w.unitId == null ? '' : (unitNames[w.unitId!] ?? '')),
        ].join(','),
      );
    }
    return buffer.toString();
  }

  static String toJson(List<Word> words, {Map<String, String> unitNames = const {}}) {
    final list = words
        .map(
          (w) => <String, Object?>{
            'term': w.term,
            'phonetic': w.phonetic,
            'pos': w.partOfSpeech,
            'meaning': w.meaning,
            'answers': w.answers,
            'unit': w.unitId == null ? null : (unitNames[w.unitId!] ?? ''),
          },
        )
        .toList();
    return const JsonEncoder.withIndent('  ').convert(<String, Object?>{'words': list});
  }

  static String _escape(String value) {
    if (value.contains(',') || value.contains('"') || value.contains('\n')) {
      final escaped = value.replaceAll('"', '""');
      return '"$escaped"';
    }
    return value;
  }
}
