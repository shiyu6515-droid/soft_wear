import 'dart:convert';

import '../core/text_utils.dart';

/// 导入前的草稿单词（还没写库）。
class DraftWord {
  const DraftWord({
    required this.term,
    this.phonetic = '',
    this.partOfSpeech = '',
    this.meaning = '',
    this.answers = const <String>[],
    this.unitName,
  });

  final String term;
  final String phonetic;
  final String partOfSpeech;
  final String meaning;
  final List<String> answers;

  /// 文件里指定的单元名；为空表示导入到用户选择的单元/未分类。
  final String? unitName;

  bool get isValid => term.trim().isNotEmpty;
}

/// 单词文件解析：支持 JSON / CSV。
///
/// JSON 形式：
/// - `[{"term":"apple","phonetic":"/ˈæpl/","pos":"n.","meaning":"苹果","answers":["apples"]}]`
/// - `{"words":[...]}`（也兼容 `word`/`单词` 等中英文字段名）
class WordFileParser {
  const WordFileParser._();

  static List<DraftWord> parse(String content, {required bool isJson}) {
    // 应用导出的 CSV 带 UTF-8 BOM；Excel 另存的 CSV 也常带。
    // 不剥掉的话表头第一格会是 "\uFEFFterm"，被当成无表头文件。
    final clean = content.startsWith('\uFEFF') ? content.substring(1) : content;
    if (isJson) return parseJson(clean);
    return parseCsv(clean);
  }

  static List<DraftWord> parseJson(String content) {
    final decoded = jsonDecode(content);
    final List<dynamic> list;
    if (decoded is List) {
      list = decoded;
    } else if (decoded is Map && decoded['words'] is List) {
      list = decoded['words'] as List;
    } else {
      throw const FormatException('JSON 需要是单词数组，或 {"words": [...]} 结构');
    }
    final result = <DraftWord>[];
    for (final item in list) {
      if (item is! Map) continue;
      final term = _pick(item, const ['term', 'word', '单词', 'text', 'name']);
      if (term.isEmpty) continue;
      result.add(
        DraftWord(
          term: term,
          phonetic: _pick(item, const ['phonetic', '音标', 'ipa']),
          partOfSpeech: _pick(item, const ['pos', 'partOfSpeech', 'part_of_speech', '词性']),
          meaning: _pick(item, const ['meaning', 'definition', '释义', 'translation', 'meaning_cn']),
          answers: parseAnswers(item['answers'] ?? item['alias'] ?? item['可接受答案']),
          unitName: _pickOrNull(item, const ['unit', 'unitName', '单元', 'folder']),
        ),
      );
    }
    return result;
  }

  static List<DraftWord> parseCsv(String content) {
    final rows = _splitCsv(content);
    if (rows.isEmpty) return const <DraftWord>[];
    final header = rows.first.map((e) => e.trim().toLowerCase()).toList();
    int indexOf(List<String> keys) {
      for (final key in keys) {
        final i = header.indexOf(key.toLowerCase());
        if (i >= 0) return i;
      }
      return -1;
    }

    final termIdx = indexOf(const ['term', 'word', '单词']);
    final phoneticIdx = indexOf(const ['phonetic', '音标', 'ipa']);
    final posIdx = indexOf(const ['pos', 'partofspeech', 'part_of_speech', '词性']);
    final meaningIdx = indexOf(const ['meaning', 'definition', '释义', 'translation']);
    final answersIdx = indexOf(const ['answers', 'alias', '可接受答案']);
    final unitIdx = indexOf(const ['unit', 'unitname', '单元', 'folder']);

    // 没有表头：按 单词,音标,词性,释义[,答案][,单元] 顺序猜。
    final hasHeader = termIdx >= 0;
    final start = hasHeader ? 1 : 0;

    final result = <DraftWord>[];
    for (var i = start; i < rows.length; i++) {
      final row = rows[i];
      if (row.every((c) => c.trim().isEmpty)) continue;
      String at(int idx) => (idx >= 0 && idx < row.length) ? row[idx].trim() : '';

      final term = hasHeader ? at(termIdx) : at(0);
      if (term.isEmpty) continue;
      result.add(
        DraftWord(
          term: term,
          phonetic: hasHeader ? at(phoneticIdx) : at(1),
          partOfSpeech: hasHeader ? at(posIdx) : at(2),
          meaning: hasHeader ? at(meaningIdx) : at(3),
          answers: parseAnswers(hasHeader ? at(answersIdx) : at(4)),
          unitName: (hasHeader ? at(unitIdx) : at(5)).isEmpty ? null : (hasHeader ? at(unitIdx) : at(5)),
        ),
      );
    }
    return result;
  }

  static String _pick(Map item, List<String> keys) {
    for (final key in keys) {
      final v = item[key];
      if (v != null && '$v'.trim().isNotEmpty) return '$v'.trim();
    }
    return '';
  }

  static String? _pickOrNull(Map item, List<String> keys) {
    final v = _pick(item, keys);
    return v.isEmpty ? null : v;
  }

  /// 支持引号、换行、逗号 / 制表符的轻量 CSV 解析。
  static List<List<String>> _splitCsv(String content) {
    final delimiter = _detectDelimiter(content);
    final rows = <List<String>>[];
    var row = <String>[];
    final buffer = StringBuffer();
    var inQuotes = false;

    void endField() {
      row.add(buffer.toString());
      buffer.clear();
    }

    void endRow() {
      endField();
      if (row.any((c) => c.trim().isNotEmpty)) rows.add(row);
      row = <String>[];
    }

    for (var i = 0; i < content.length; i++) {
      final ch = content[i];
      if (inQuotes) {
        if (ch == '"') {
          if (i + 1 < content.length && content[i + 1] == '"') {
            buffer.write('"');
            i++;
          } else {
            inQuotes = false;
          }
        } else {
          buffer.write(ch);
        }
        continue;
      }
      if (ch == '"') {
        inQuotes = true;
      } else if (ch == delimiter) {
        endField();
      } else if (ch == '\n') {
        endRow();
      } else if (ch == '\r') {
        // 忽略，等 \n
      } else {
        buffer.write(ch);
      }
    }
    if (buffer.isNotEmpty || row.isNotEmpty) endRow();
    return rows;
  }

  static String _detectDelimiter(String content) {
    final firstLine = content.split('\n').first;
    if (firstLine.contains('\t')) return '\t';
    if (firstLine.contains(';') && !firstLine.contains(',')) return ';';
    return ',';
  }
}
