import 'dart:convert';

import '../core/text_utils.dart';

int _int(Object? v, [int fallback = 0]) {
  if (v == null) return fallback;
  if (v is int) return v;
  if (v is num) return v.toInt();
  return int.tryParse('$v') ?? fallback;
}

int? _intOrNull(Object? v) => v == null ? null : _int(v);

double _double(Object? v, [double fallback = 1.0]) {
  if (v == null) return fallback;
  if (v is double) return v;
  if (v is num) return v.toDouble();
  return double.tryParse('$v') ?? fallback;
}

String _str(Object? v, [String fallback = '']) => v == null ? fallback : '$v';

bool _bool(Object? v) => _int(v) == 1;

/// 语种：英语 / 日语 / 自定义。
class Language {
  const Language({
    required this.id,
    required this.name,
    this.code,
    required this.createdAt,
    this.sortOrder = 0,
  });

  final String id;
  final String name;
  final String? code;
  final int createdAt;
  final int sortOrder;

  factory Language.fromMap(Map<String, Object?> m) => Language(
        id: _str(m['id']),
        name: _str(m['name']),
        code: m['code'] == null ? null : _str(m['code']),
        createdAt: _int(m['created_at']),
        sortOrder: _int(m['sort_order']),
      );

  Map<String, Object?> toMap() => {
        'id': id,
        'name': name,
        'code': code,
        'created_at': createdAt,
        'sort_order': sortOrder,
      };

  Language copyWith({String? name, String? code, int? sortOrder}) => Language(
        id: id,
        name: name ?? this.name,
        code: code ?? this.code,
        createdAt: createdAt,
        sortOrder: sortOrder ?? this.sortOrder,
      );
}

/// 词库。
class WordBook {
  const WordBook({
    required this.id,
    required this.languageId,
    required this.name,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String languageId;
  final String name;
  final int createdAt;
  final int updatedAt;

  factory WordBook.fromMap(Map<String, Object?> m) => WordBook(
        id: _str(m['id']),
        languageId: _str(m['language_id']),
        name: _str(m['name']),
        createdAt: _int(m['created_at']),
        updatedAt: _int(m['updated_at']),
      );

  Map<String, Object?> toMap() => {
        'id': id,
        'language_id': languageId,
        'name': name,
        'created_at': createdAt,
        'updated_at': updatedAt,
      };

  WordBook copyWith({String? name, String? languageId, int? updatedAt}) => WordBook(
        id: id,
        languageId: languageId ?? this.languageId,
        name: name ?? this.name,
        createdAt: createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
      );
}

/// 单元 / 文件夹。单词可以不属于任何单元（未分类）。
class UnitFolder {
  const UnitFolder({
    required this.id,
    required this.wordbookId,
    required this.name,
    required this.createdAt,
    required this.updatedAt,
    this.sortOrder = 0,
  });

  final String id;
  final String wordbookId;
  final String name;
  final int createdAt;
  final int updatedAt;
  final int sortOrder;

  factory UnitFolder.fromMap(Map<String, Object?> m) => UnitFolder(
        id: _str(m['id']),
        wordbookId: _str(m['wordbook_id']),
        name: _str(m['name']),
        createdAt: _int(m['created_at']),
        updatedAt: _int(m['updated_at']),
        sortOrder: _int(m['sort_order']),
      );

  Map<String, Object?> toMap() => {
        'id': id,
        'wordbook_id': wordbookId,
        'name': name,
        'created_at': createdAt,
        'updated_at': updatedAt,
        'sort_order': sortOrder,
      };

  UnitFolder copyWith({String? name, int? sortOrder, int? updatedAt}) => UnitFolder(
        id: id,
        wordbookId: wordbookId,
        name: name ?? this.name,
        createdAt: createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
        sortOrder: sortOrder ?? this.sortOrder,
      );
}

/// 单词。
class Word {
  const Word({
    required this.id,
    required this.languageId,
    required this.wordbookId,
    this.unitId,
    required this.term,
    this.phonetic = '',
    this.partOfSpeech = '',
    this.meaning = '',
    this.answers = const <String>[],
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String languageId;
  final String wordbookId;

  /// null 表示「未分类」。
  final String? unitId;
  final String term;
  final String phonetic;
  final String partOfSpeech;
  final String meaning;

  /// 可接受答案（不含主单词本身），用于测试判定。
  final List<String> answers;
  final int createdAt;
  final int updatedAt;

  bool get isUncategorized => unitId == null || unitId!.isEmpty;

  /// 主单词 + 别名答案。
  List<String> get acceptedAnswers {
    final list = <String>[term];
    for (final a in answers) {
      if (a.trim().isNotEmpty) list.add(a);
    }
    return list;
  }

  bool accepts(String input) => answerMatches(input, acceptedAnswers);

  factory Word.fromMap(Map<String, Object?> m) => Word(
        id: _str(m['id']),
        languageId: _str(m['language_id']),
        wordbookId: _str(m['wordbook_id']),
        unitId: (m['unit_id'] == null || '${m['unit_id']}'.isEmpty) ? null : _str(m['unit_id']),
        term: _str(m['term']),
        phonetic: _str(m['phonetic']),
        partOfSpeech: _str(m['part_of_speech']),
        meaning: _str(m['meaning']),
        answers: parseAnswers(m['answers']),
        createdAt: _int(m['created_at']),
        updatedAt: _int(m['updated_at']),
      );

  Map<String, Object?> toMap() => {
        'id': id,
        'language_id': languageId,
        'wordbook_id': wordbookId,
        'unit_id': unitId,
        'term': term,
        'phonetic': phonetic,
        'part_of_speech': partOfSpeech,
        'meaning': meaning,
        'answers': jsonEncode(answers),
        'created_at': createdAt,
        'updated_at': updatedAt,
      };

  Word copyWith({
    String? unitId,
    bool clearUnit = false,
    String? term,
    String? phonetic,
    String? partOfSpeech,
    String? meaning,
    List<String>? answers,
    int? updatedAt,
  }) =>
      Word(
        id: id,
        languageId: languageId,
        wordbookId: wordbookId,
        unitId: clearUnit ? null : (unitId ?? this.unitId),
        term: term ?? this.term,
        phonetic: phonetic ?? this.phonetic,
        partOfSpeech: partOfSpeech ?? this.partOfSpeech,
        meaning: meaning ?? this.meaning,
        answers: answers ?? this.answers,
        createdAt: createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
      );
}

/// 单词的学习状态（推荐权重相关字段全部在这里）。
class WordStat {
  const WordStat({
    required this.wordId,
    this.wrongCount = 0,
    this.correctStreak = 0,
    this.correctCount = 0,
    this.wrongTotal = 0,
    this.lastWrongAt,
    this.lastStudiedAt,
    this.lastKnown,
    this.inWrongBook = false,
    this.weight = 1.0,
  });

  final String wordId;

  /// 累计错误次数（测试答错 + 记忆模式标记不认识）。
  final int wrongCount;

  /// 连续答对次数。
  final int correctStreak;
  final int correctCount;

  /// 测试答错总次数。
  final int wrongTotal;
  final int? lastWrongAt;
  final int? lastStudiedAt;

  /// 最近一次记忆模式的标记：true 认识 / false 不认识 / null 未标记。
  final bool? lastKnown;
  final bool inWrongBook;
  final double weight;

  bool get studied => lastStudiedAt != null;

  bool get mastered => correctStreak >= 5;

  factory WordStat.fromMap(Map<String, Object?> m) => WordStat(
        wordId: _str(m['word_id'] ?? m['id']),
        wrongCount: _int(m['wrong_count']),
        correctStreak: _int(m['correct_streak']),
        correctCount: _int(m['correct_count']),
        wrongTotal: _int(m['wrong_total']),
        lastWrongAt: _intOrNull(m['last_wrong_at']),
        lastStudiedAt: _intOrNull(m['last_studied_at']),
        lastKnown: m['last_known'] == null ? null : _bool(m['last_known']),
        inWrongBook: _bool(m['in_wrong_book']),
        weight: _double(m['weight'], 1.0),
      );

  factory WordStat.empty(String wordId) => WordStat(wordId: wordId);

  Map<String, Object?> toMap() => {
        'word_id': wordId,
        'wrong_count': wrongCount,
        'correct_streak': correctStreak,
        'correct_count': correctCount,
        'wrong_total': wrongTotal,
        'last_wrong_at': lastWrongAt,
        'last_studied_at': lastStudiedAt,
        'last_known': lastKnown == null ? null : (lastKnown! ? 1 : 0),
        'in_wrong_book': inWrongBook ? 1 : 0,
        'weight': weight,
      };
}

/// 单词 + 学习状态，UI 与推荐算法都用它。
class WordEntry {
  const WordEntry({required this.word, required this.stat});

  final Word word;
  final WordStat stat;

  String get id => word.id;
}

/// 错题本条目：单词 + 最近一次错误输入。
class WrongEntry {
  const WrongEntry({required this.entry, this.lastWrongInput = '', required this.lastWrongAt});

  final WordEntry entry;
  final String lastWrongInput;
  final int lastWrongAt;

  Word get word => entry.word;
  WordStat get stat => entry.stat;
}

/// 当前范围统计。
class ScopeStats {
  const ScopeStats({
    this.total = 0,
    this.studied = 0,
    this.testCorrect = 0,
    this.testWrong = 0,
    this.wrongBook = 0,
  });

  final int total;
  final int studied;
  final int testCorrect;
  final int testWrong;
  final int wrongBook;

  double get accuracy {
    final attempts = testCorrect + testWrong;
    if (attempts == 0) return 0;
    return testCorrect / attempts;
  }

  String get accuracyText => testCorrect + testWrong == 0 ? '—' : '${(accuracy * 100).round()}%';
}

/// 学习/测试范围：整个词库（unitId == null）或某个单元。
class Scope {
  const Scope({required this.languageId, required this.wordbookId, this.unitId});

  final String? languageId;
  final String? wordbookId;
  final String? unitId;

  bool get isWholeBook => unitId == null;
}
