import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../core/ids.dart';
import '../logic/recommender.dart';
import 'models.dart';

/// 单元删除时对单词的处理方式。
enum UnitDeleteMode {
  /// 单词移动到「未分类」。
  moveToUncategorized,

  /// 单词移动到其他单元。
  moveToUnit,

  /// 连同单词一起删除。
  deleteWords,
}

/// 导入方式。
enum ImportMode { replace, merge }

/// 合并冲突时保留哪一条。
enum ConflictStrategy { newer, local, remote }

/// 测试判定结果。
class TestOutcome {
  const TestOutcome({
    required this.correct,
    required this.correctAnswer,
    required this.wordId,
    required this.enteredWrongBook,
  });

  final bool correct;
  final String correctAnswer;
  final String wordId;
  final bool enteredWrongBook;
}

/// 全部数据表（导出/导入用）。
const List<String> kDataTables = <String>[
  'languages',
  'wordbooks',
  'units',
  'words',
  'word_stats',
  'study_records',
  'test_records',
  'wrong_records',
];

/// SQLite 数据访问层（sqflite，手写 SQL，无代码生成）。
class AppDatabase {
  AppDatabase._();

  static final AppDatabase instance = AppDatabase._();

  static const int dbVersion = 1;
  static const String fileName = 'wordcards.db';

  Database? _db;

  Future<Database> get db async {
    await init();
    return _db!;
  }

  Future<void> init() async {
    if (_db != null) return;
    final dir = await getDatabasesPath();
    final path = p.join(dir, fileName);
    _db = await openDatabase(
      path,
      version: dbVersion,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
      onCreate: (db, version) async {
        final batch = db.batch();
        for (final sql in _schema) {
          batch.execute(sql);
        }
        await batch.commit(noResult: true);
      },
    );
  }

  Future<void> close() async {
    await _db?.close();
    _db = null;
  }

  static const List<String> _schema = <String>[
    '''
    CREATE TABLE languages(
      id TEXT PRIMARY KEY,
      name TEXT NOT NULL,
      code TEXT,
      created_at INTEGER NOT NULL,
      sort_order INTEGER NOT NULL DEFAULT 0
    )
    ''',
    '''
    CREATE TABLE wordbooks(
      id TEXT PRIMARY KEY,
      language_id TEXT NOT NULL,
      name TEXT NOT NULL,
      created_at INTEGER NOT NULL,
      updated_at INTEGER NOT NULL
    )
    ''',
    '''
    CREATE TABLE units(
      id TEXT PRIMARY KEY,
      wordbook_id TEXT NOT NULL,
      name TEXT NOT NULL,
      sort_order INTEGER NOT NULL DEFAULT 0,
      created_at INTEGER NOT NULL,
      updated_at INTEGER NOT NULL
    )
    ''',
    '''
    CREATE TABLE words(
      id TEXT PRIMARY KEY,
      language_id TEXT NOT NULL,
      wordbook_id TEXT NOT NULL,
      unit_id TEXT,
      term TEXT NOT NULL,
      phonetic TEXT NOT NULL DEFAULT '',
      part_of_speech TEXT NOT NULL DEFAULT '',
      meaning TEXT NOT NULL DEFAULT '',
      answers TEXT NOT NULL DEFAULT '',
      created_at INTEGER NOT NULL,
      updated_at INTEGER NOT NULL
    )
    ''',
    '''
    CREATE TABLE word_stats(
      word_id TEXT PRIMARY KEY,
      wrong_count INTEGER NOT NULL DEFAULT 0,
      correct_streak INTEGER NOT NULL DEFAULT 0,
      correct_count INTEGER NOT NULL DEFAULT 0,
      wrong_total INTEGER NOT NULL DEFAULT 0,
      last_wrong_at INTEGER,
      last_studied_at INTEGER,
      last_known INTEGER,
      in_wrong_book INTEGER NOT NULL DEFAULT 0,
      weight REAL NOT NULL DEFAULT 1.0
    )
    ''',
    '''
    CREATE TABLE study_records(
      id TEXT PRIMARY KEY,
      word_id TEXT NOT NULL,
      known INTEGER NOT NULL,
      created_at INTEGER NOT NULL
    )
    ''',
    '''
    CREATE TABLE test_records(
      id TEXT PRIMARY KEY,
      word_id TEXT NOT NULL,
      wordbook_id TEXT NOT NULL,
      unit_id TEXT,
      correct INTEGER NOT NULL,
      input TEXT NOT NULL DEFAULT '',
      created_at INTEGER NOT NULL
    )
    ''',
    '''
    CREATE TABLE wrong_records(
      id TEXT PRIMARY KEY,
      word_id TEXT NOT NULL,
      wordbook_id TEXT NOT NULL,
      unit_id TEXT,
      input TEXT NOT NULL DEFAULT '',
      created_at INTEGER NOT NULL
    )
    ''',
    '''
    CREATE TABLE app_settings(
      key TEXT PRIMARY KEY,
      value TEXT NOT NULL
    )
    ''',
    'CREATE INDEX idx_wordbooks_language ON wordbooks(language_id)',
    'CREATE INDEX idx_units_wordbook ON units(wordbook_id)',
    'CREATE INDEX idx_words_wordbook ON words(wordbook_id)',
    'CREATE INDEX idx_words_unit ON words(unit_id)',
    'CREATE INDEX idx_test_records_scope ON test_records(wordbook_id, unit_id)',
    'CREATE INDEX idx_wrong_records_word ON wrong_records(word_id)',
  ];

  // ---------------------------------------------------------------------------
  // 语种
  // ---------------------------------------------------------------------------

  Future<List<Language>> listLanguages() async {
    final rows = await (await db).query('languages', orderBy: 'sort_order ASC, created_at ASC');
    return rows.map(Language.fromMap).toList();
  }

  Future<Language> insertLanguage(String name, {String? code}) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    final lang = Language(id: newId('lang'), name: name.trim(), code: code, createdAt: now);
    await (await db).insert('languages', lang.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);
    return lang;
  }

  Future<void> renameLanguage(String id, String name) async {
    await (await db).update('languages', {'name': name.trim()}, where: 'id = ?', whereArgs: [id]);
  }

  /// 删除语种及其下所有词库/单词/记录。
  Future<void> deleteLanguage(String id) async {
    final database = await db;
    final books = await database.query('wordbooks', columns: ['id'], where: 'language_id = ?', whereArgs: [id]);
    await database.transaction((txn) async {
      for (final b in books) {
        await _deleteWordbookTx(txn, '${b['id']}');
      }
      await txn.delete('languages', where: 'id = ?', whereArgs: [id]);
    });
  }

  // ---------------------------------------------------------------------------
  // 词库
  // ---------------------------------------------------------------------------

  Future<List<WordBook>> listWordBooks(String languageId) async {
    final rows = await (await db).query(
      'wordbooks',
      where: 'language_id = ?',
      whereArgs: [languageId],
      orderBy: 'created_at ASC',
    );
    return rows.map(WordBook.fromMap).toList();
  }

  Future<WordBook> insertWordBook(String languageId, String name) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    final book = WordBook(
      id: newId('book'),
      languageId: languageId,
      name: name.trim(),
      createdAt: now,
      updatedAt: now,
    );
    await (await db).insert('wordbooks', book.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);
    return book;
  }

  Future<void> renameWordBook(String id, String name) async {
    await (await db).update(
      'wordbooks',
      {'name': name.trim(), 'updated_at': DateTime.now().millisecondsSinceEpoch},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> deleteWordBook(String id) async {
    final database = await db;
    await database.transaction((txn) => _deleteWordbookTx(txn, id));
  }

  Future<void> _deleteWordbookTx(DatabaseExecutor txn, String wordbookId) async {
    final words = await txn.query('words', columns: ['id'], where: 'wordbook_id = ?', whereArgs: [wordbookId]);
    for (final w in words) {
      final id = '${w['id']}';
      await txn.delete('word_stats', where: 'word_id = ?', whereArgs: [id]);
      await txn.delete('study_records', where: 'word_id = ?', whereArgs: [id]);
      await txn.delete('test_records', where: 'word_id = ?', whereArgs: [id]);
      await txn.delete('wrong_records', where: 'word_id = ?', whereArgs: [id]);
    }
    await txn.delete('words', where: 'wordbook_id = ?', whereArgs: [wordbookId]);
    await txn.delete('units', where: 'wordbook_id = ?', whereArgs: [wordbookId]);
    await txn.delete('wordbooks', where: 'id = ?', whereArgs: [wordbookId]);
  }

  /// 每个词库的单词数（管理页统计用）。
  Future<Map<String, int>> wordCountByBook() async {
    final rows = await (await db).rawQuery('SELECT wordbook_id, COUNT(*) AS c FROM words GROUP BY wordbook_id');
    return {
      for (final r in rows) '${r['wordbook_id']}': (r['c'] as num).toInt(),
    };
  }

  /// 每个词库的单元数。
  Future<Map<String, int>> unitCountByBook() async {
    final rows = await (await db).rawQuery('SELECT wordbook_id, COUNT(*) AS c FROM units GROUP BY wordbook_id');
    return {
      for (final r in rows) '${r['wordbook_id']}': (r['c'] as num).toInt(),
    };
  }

  // ---------------------------------------------------------------------------
  // 单元 / 文件夹
  // ---------------------------------------------------------------------------

  Future<List<UnitFolder>> listUnits(String wordbookId) async {
    final rows = await (await db).query(
      'units',
      where: 'wordbook_id = ?',
      whereArgs: [wordbookId],
      orderBy: 'sort_order ASC, created_at ASC',
    );
    return rows.map(UnitFolder.fromMap).toList();
  }

  Future<UnitFolder> insertUnit(String wordbookId, String name) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    final count = Sqflite.firstIntValue(
          await (await db).rawQuery('SELECT COUNT(*) FROM units WHERE wordbook_id = ?', [wordbookId]),
        ) ??
        0;
    final unit = UnitFolder(
      id: newId('unit'),
      wordbookId: wordbookId,
      name: name.trim(),
      createdAt: now,
      updatedAt: now,
      sortOrder: count,
    );
    await (await db).insert('units', unit.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);
    return unit;
  }

  Future<void> renameUnit(String id, String name) async {
    await (await db).update(
      'units',
      {'name': name.trim(), 'updated_at': DateTime.now().millisecondsSinceEpoch},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  /// 各单元单词数。
  Future<Map<String, int>> unitWordCounts(String wordbookId) async {
    final rows = await (await db).rawQuery(
      'SELECT unit_id, COUNT(*) AS c FROM words WHERE wordbook_id = ? GROUP BY unit_id',
      [wordbookId],
    );
    final map = <String, int>{};
    for (final r in rows) {
      final id = r['unit_id'];
      if (id == null) continue;
      map['$id'] = (r['c'] as num).toInt();
    }
    return map;
  }

  Future<int> uncategorizedWordCount(String wordbookId) async {
    return Sqflite.firstIntValue(
          await (await db).rawQuery(
            'SELECT COUNT(*) FROM words WHERE wordbook_id = ? AND (unit_id IS NULL OR unit_id = "")',
            [wordbookId],
          ),
        ) ??
        0;
  }

  /// 删除单元，并按用户选择处理单元内单词。
  Future<void> deleteUnit(
    String unitId, {
    required UnitDeleteMode mode,
    String? targetUnitId,
  }) async {
    final database = await db;
    await database.transaction((txn) async {
      switch (mode) {
        case UnitDeleteMode.moveToUncategorized:
          await txn.update('words', {'unit_id': null}, where: 'unit_id = ?', whereArgs: [unitId]);
          break;
        case UnitDeleteMode.moveToUnit:
          await txn.update('words', {'unit_id': targetUnitId}, where: 'unit_id = ?', whereArgs: [unitId]);
          break;
        case UnitDeleteMode.deleteWords:
          final words = await txn.query('words', columns: ['id'], where: 'unit_id = ?', whereArgs: [unitId]);
          for (final w in words) {
            final id = '${w['id']}';
            await txn.delete('word_stats', where: 'word_id = ?', whereArgs: [id]);
            await txn.delete('study_records', where: 'word_id = ?', whereArgs: [id]);
            await txn.delete('test_records', where: 'word_id = ?', whereArgs: [id]);
            await txn.delete('wrong_records', where: 'word_id = ?', whereArgs: [id]);
          }
          await txn.delete('words', where: 'unit_id = ?', whereArgs: [unitId]);
          break;
      }
      await txn.delete('units', where: 'id = ?', whereArgs: [unitId]);
    });
  }

  // ---------------------------------------------------------------------------
  // 单词
  // ---------------------------------------------------------------------------

  Future<List<Word>> listWords({required String wordbookId, String? unitId}) async {
    final database = await db;
    final rows = unitId == null
        ? await database.query('words', where: 'wordbook_id = ?', whereArgs: [wordbookId], orderBy: 'created_at ASC')
        : await database.query(
            'words',
            where: 'wordbook_id = ? AND unit_id = ?',
            whereArgs: [wordbookId, unitId],
            orderBy: 'created_at ASC',
          );
    return rows.map(Word.fromMap).toList();
  }

  /// 当前范围（整个词库 / 某单元）的单词 + 学习状态。
  Future<List<WordEntry>> listEntries({required String wordbookId, String? unitId}) async {
    final database = await db;
    final rows = await database.rawQuery(
      '''
      SELECT w.*, s.word_id, s.wrong_count, s.correct_streak, s.correct_count, s.wrong_total,
             s.last_wrong_at, s.last_studied_at, s.last_known, s.in_wrong_book, s.weight
      FROM words w
      LEFT JOIN word_stats s ON s.word_id = w.id
      WHERE w.wordbook_id = ? AND (? IS NULL OR w.unit_id = ?)
      ORDER BY w.created_at ASC, w.term ASC
      ''',
      [wordbookId, unitId, unitId],
    );
    return rows.map((row) {
      final word = Word.fromMap(row);
      final stat = row['word_id'] == null ? WordStat.empty(word.id) : WordStat.fromMap(row);
      return WordEntry(word: word, stat: stat);
    }).toList();
  }

  Future<Word> insertWord({
    required String languageId,
    required String wordbookId,
    String? unitId,
    required String term,
    String phonetic = '',
    String partOfSpeech = '',
    String meaning = '',
    List<String> answers = const <String>[],
  }) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    final word = Word(
      id: newId('w'),
      languageId: languageId,
      wordbookId: wordbookId,
      unitId: unitId,
      term: term.trim(),
      phonetic: phonetic.trim(),
      partOfSpeech: partOfSpeech.trim(),
      meaning: meaning.trim(),
      answers: answers,
      createdAt: now,
      updatedAt: now,
    );
    await (await db).insert('words', word.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);
    return word;
  }

  Future<void> updateWord(Word word) async {
    await (await db).update(
      'words',
      word.copyWith(updatedAt: DateTime.now().millisecondsSinceEpoch).toMap(),
      where: 'id = ?',
      whereArgs: [word.id],
    );
  }

  Future<void> deleteWord(String id) async {
    final database = await db;
    await database.transaction((txn) async {
      await txn.delete('word_stats', where: 'word_id = ?', whereArgs: [id]);
      await txn.delete('study_records', where: 'word_id = ?', whereArgs: [id]);
      await txn.delete('test_records', where: 'word_id = ?', whereArgs: [id]);
      await txn.delete('wrong_records', where: 'word_id = ?', whereArgs: [id]);
      await txn.delete('words', where: 'id = ?', whereArgs: [id]);
    });
  }

  /// 把单词移动到其他单元；[unitId] 为 null 表示移到未分类。
  Future<void> moveWord(String wordId, String? unitId) async {
    await (await db).update(
      'words',
      {'unit_id': unitId, 'updated_at': DateTime.now().millisecondsSinceEpoch},
      where: 'id = ?',
      whereArgs: [wordId],
    );
  }

  /// 批量移动单元内单词。
  Future<void> moveAllWords({required String fromUnitId, String? toUnitId}) async {
    await (await db).update(
      'words',
      {'unit_id': toUnitId, 'updated_at': DateTime.now().millisecondsSinceEpoch},
      where: 'unit_id = ?',
      whereArgs: [fromUnitId],
    );
  }

  // ---------------------------------------------------------------------------
  // 学习状态 / 记录
  // ---------------------------------------------------------------------------

  Future<WordStat> statFor(String wordId) async {
    final rows = await (await db).query('word_stats', where: 'word_id = ?', whereArgs: [wordId], limit: 1);
    if (rows.isEmpty) return WordStat.empty(wordId);
    return WordStat.fromMap(rows.first);
  }

  Future<void> saveStat(WordStat stat) async {
    await (await db).insert('word_stats', stat.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);
  }

  WordStat _nextStat(
    WordStat current, {
    bool? known,
    bool? testCorrect,
    required int now,
  }) {
    var wrongCount = current.wrongCount;
    var streak = current.correctStreak;
    var correctCount = current.correctCount;
    var wrongTotal = current.wrongTotal;
    int? lastWrongAt = current.lastWrongAt;
    var inWrongBook = current.inWrongBook;

    if (known == false) {
      wrongCount += 1;
      streak = 0;
      lastWrongAt = now;
      inWrongBook = true;
    } else if (known == true) {
      streak += 1;
      correctCount += 1;
      if (streak >= Recommender.streakMasteryThreshold) inWrongBook = false;
    }

    if (testCorrect == true) {
      streak += 1;
      correctCount += 1;
      if (streak >= Recommender.streakMasteryThreshold) inWrongBook = false;
    } else if (testCorrect == false) {
      wrongCount += 1;
      wrongTotal += 1;
      streak = 0;
      lastWrongAt = now;
      inWrongBook = true;
    }

    final weight = Recommender.computeWeight(
      wrongCount: wrongCount,
      correctStreak: streak,
      lastWrongAt: lastWrongAt,
      inWrongBook: inWrongBook,
      now: DateTime.fromMillisecondsSinceEpoch(now),
    );

    return WordStat(
      wordId: current.wordId,
      wrongCount: wrongCount,
      correctStreak: streak,
      correctCount: correctCount,
      wrongTotal: wrongTotal,
      lastWrongAt: lastWrongAt,
      lastStudiedAt: now,
      lastKnown: known ?? current.lastKnown,
      inWrongBook: inWrongBook,
      weight: weight,
    );
  }

  /// 记忆模式：记录认识 / 不认识。
  Future<WordStat> recordMemory({required Word word, required bool known}) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    final current = await statFor(word.id);
    final next = _nextStat(current, known: known, now: now);
    final database = await db;
    await database.transaction((txn) async {
      await txn.insert('word_stats', next.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);
      await txn.insert('study_records', {
        'id': newId('st'),
        'word_id': word.id,
        'known': known ? 1 : 0,
        'created_at': now,
      });
      if (!known) {
        await txn.insert('wrong_records', {
          'id': newId('wr'),
          'word_id': word.id,
          'wordbook_id': word.wordbookId,
          'unit_id': word.unitId,
          'input': '',
          'created_at': now,
        });
      }
    });
    return next;
  }

  /// 测试模式：记录一次作答并更新权重 / 错题本。
  Future<TestOutcome> recordTest({
    required Word word,
    required String input,
    required bool correct,
  }) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    final current = await statFor(word.id);
    final next = _nextStat(current, testCorrect: correct, now: now);
    final database = await db;
    await database.transaction((txn) async {
      await txn.insert('word_stats', next.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);
      await txn.insert('test_records', {
        'id': newId('tr'),
        'word_id': word.id,
        'wordbook_id': word.wordbookId,
        'unit_id': word.unitId,
        'correct': correct ? 1 : 0,
        'input': input,
        'created_at': now,
      });
      if (!correct) {
        await txn.insert('wrong_records', {
          'id': newId('wr'),
          'word_id': word.id,
          'wordbook_id': word.wordbookId,
          'unit_id': word.unitId,
          'input': input,
          'created_at': now,
        });
      }
    });
    return TestOutcome(
      correct: correct,
      correctAnswer: word.term,
      wordId: word.id,
      enteredWrongBook: next.inWrongBook,
    );
  }

  /// 手动把单词移出错题本。
  Future<void> removeFromWrongBook(String wordId) async {
    final stat = await statFor(wordId);
    if (stat.wrongCount == 0 && !stat.inWrongBook) return;
    await saveStat(
      WordStat(
        wordId: stat.wordId,
        wrongCount: stat.wrongCount,
        correctStreak: stat.correctStreak,
        correctCount: stat.correctCount,
        wrongTotal: stat.wrongTotal,
        lastWrongAt: stat.lastWrongAt,
        lastStudiedAt: stat.lastStudiedAt,
        lastKnown: stat.lastKnown,
        inWrongBook: false,
        weight: Recommender.computeWeight(
          wrongCount: stat.wrongCount,
          correctStreak: stat.correctStreak,
          lastWrongAt: stat.lastWrongAt,
          inWrongBook: false,
        ),
      ),
    );
  }

  Future<ScopeStats> scopeStats({required String wordbookId, String? unitId}) async {
    final database = await db;
    final wordRow = await database.rawQuery(
      '''
      SELECT COUNT(*) AS total,
             SUM(CASE WHEN s.last_studied_at IS NOT NULL THEN 1 ELSE 0 END) AS studied,
             SUM(CASE WHEN s.in_wrong_book = 1 THEN 1 ELSE 0 END) AS wrong_book
      FROM words w LEFT JOIN word_stats s ON s.word_id = w.id
      WHERE w.wordbook_id = ? AND (? IS NULL OR w.unit_id = ?)
      ''',
      [wordbookId, unitId, unitId],
    );
    final testRow = await database.rawQuery(
      '''
      SELECT SUM(CASE WHEN correct = 1 THEN 1 ELSE 0 END) AS c,
             SUM(CASE WHEN correct = 0 THEN 1 ELSE 0 END) AS w
      FROM test_records
      WHERE wordbook_id = ? AND (? IS NULL OR unit_id = ?)
      ''',
      [wordbookId, unitId, unitId],
    );
    int pick(List<Map<String, Object?>> rows, String key) {
      if (rows.isEmpty) return 0;
      final v = rows.first[key];
      if (v == null) return 0;
      return (v as num).toInt();
    }

    return ScopeStats(
      total: pick(wordRow, 'total'),
      studied: pick(wordRow, 'studied'),
      wrongBook: pick(wordRow, 'wrong_book'),
      testCorrect: pick(testRow, 'c'),
      testWrong: pick(testRow, 'w'),
    );
  }

  /// 错题本：按词库/单元过滤。
  Future<List<WrongEntry>> listWrongEntries({required String wordbookId, String? unitId}) async {
    final database = await db;
    final rows = await database.rawQuery(
      '''
      SELECT w.*, s.word_id, s.wrong_count, s.correct_streak, s.correct_count, s.wrong_total,
             s.last_wrong_at, s.last_studied_at, s.last_known, s.in_wrong_book, s.weight,
             (SELECT r.input FROM wrong_records r WHERE r.word_id = w.id ORDER BY r.created_at DESC LIMIT 1) AS last_input
      FROM words w JOIN word_stats s ON s.word_id = w.id
      WHERE s.in_wrong_book = 1 AND w.wordbook_id = ? AND (? IS NULL OR w.unit_id = ?)
      ORDER BY s.last_wrong_at DESC
      ''',
      [wordbookId, unitId, unitId],
    );
    return rows.map((row) {
      final word = Word.fromMap(row);
      final stat = WordStat.fromMap(row);
      return WrongEntry(
        entry: WordEntry(word: word, stat: stat),
        lastWrongInput: '${row['last_input'] ?? ''}',
        lastWrongAt: (row['last_wrong_at'] as num?)?.toInt() ?? 0,
      );
    }).toList();
  }

  /// 全部词库的错题（错题本「全部」视图）。
  Future<List<WrongEntry>> listAllWrongEntries() async {
    final rows = await (await db).rawQuery('''
      SELECT w.*, s.word_id, s.wrong_count, s.correct_streak, s.correct_count, s.wrong_total,
             s.last_wrong_at, s.last_studied_at, s.last_known, s.in_wrong_book, s.weight,
             (SELECT r.input FROM wrong_records r WHERE r.word_id = w.id ORDER BY r.created_at DESC LIMIT 1) AS last_input
      FROM words w JOIN word_stats s ON s.word_id = w.id
      WHERE s.in_wrong_book = 1
      ORDER BY s.last_wrong_at DESC
    ''');
    return rows.map((row) {
      final word = Word.fromMap(row);
      final stat = WordStat.fromMap(row);
      return WrongEntry(
        entry: WordEntry(word: word, stat: stat),
        lastWrongInput: '${row['last_input'] ?? ''}',
        lastWrongAt: (row['last_wrong_at'] as num?)?.toInt() ?? 0,
      );
    }).toList();
  }

  // ---------------------------------------------------------------------------
  // 设置（当前范围、会话快照）
  // ---------------------------------------------------------------------------

  Future<String?> getSetting(String key) async {
    final rows = await (await db).query('app_settings', where: 'key = ?', whereArgs: [key], limit: 1);
    if (rows.isEmpty) return null;
    return '${rows.first['value']}';
  }

  Future<void> setSetting(String key, String value) async {
    await (await db).insert(
      'app_settings',
      {'key': key, 'value': value},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> setSettings(Map<String, String> values) async {
    final database = await db;
    final batch = database.batch();
    values.forEach((k, v) {
      batch.insert('app_settings', {'key': k, 'value': v}, conflictAlgorithm: ConflictAlgorithm.replace);
    });
    await batch.commit(noResult: true);
  }

  Future<void> clearSetting(String key) async {
    await (await db).delete('app_settings', where: 'key = ?', whereArgs: [key]);
  }

  // ---------------------------------------------------------------------------
  // 整库快照（导入 / 导出 / 自动备份）
  // ---------------------------------------------------------------------------

  /// 导出所有业务表 + 设置，返回 {table: rows}。
  Future<Map<String, List<Map<String, Object?>>>> exportRaw() async {
    final database = await db;
    final result = <String, List<Map<String, Object?>>>{};
    for (final table in kDataTables) {
      result[table] = await database.query(table);
    }
    result['app_settings'] = await database.query('app_settings');
    return result;
  }

  /// 导入整库快照。
  /// - [ImportMode.replace]：清空后恢复；
  /// - [ImportMode.merge]：按稳定 ID 去重合并。
  /// 整个导入在一个事务里完成：任何异常都会回滚，原数据不受影响。
  Future<void> importRaw(
    Map<String, List<Map<String, Object?>>> tables, {
    required ImportMode mode,
    ConflictStrategy strategy = ConflictStrategy.newer,
  }) async {
    final database = await db;
    await database.transaction((txn) async {
      if (mode == ImportMode.replace) {
        for (final table in kDataTables) {
          await txn.delete(table);
        }
        await txn.delete('app_settings');
        for (final table in kDataTables) {
          for (final row in tables[table] ?? const <Map<String, Object?>>[]) {
            await txn.insert(table, _clean(row), conflictAlgorithm: ConflictAlgorithm.replace);
          }
        }
        for (final row in tables['app_settings'] ?? const <Map<String, Object?>>[]) {
          await txn.insert('app_settings', _clean(row), conflictAlgorithm: ConflictAlgorithm.replace);
        }
        return;
      }

      // 合并：按主键去重
      await _mergeTable(txn, 'languages', tables['languages'], timeKey: 'created_at', strategy: strategy);
      await _mergeTable(txn, 'wordbooks', tables['wordbooks'], timeKey: 'updated_at', strategy: strategy);
      await _mergeTable(txn, 'units', tables['units'], timeKey: 'updated_at', strategy: strategy);
      await _mergeTable(txn, 'words', tables['words'], timeKey: 'updated_at', strategy: strategy);
      await _mergeTable(
        txn,
        'word_stats',
        tables['word_stats'],
        timeKey: 'last_studied_at',
        fallbackTimeKey: 'last_wrong_at',
        strategy: strategy,
      );
      // 记录类：只补缺，不覆盖
      for (final table in <String>['study_records', 'test_records', 'wrong_records']) {
        for (final row in tables[table] ?? const <Map<String, Object?>>[]) {
          await txn.insert(table, _clean(row), conflictAlgorithm: ConflictAlgorithm.ignore);
        }
      }
      // 设置：保留本地当前范围
    });
  }

  Future<void> _mergeTable(
    Transaction txn,
    String table,
    List<Map<String, Object?>>? rows, {
    required String timeKey,
    required ConflictStrategy strategy,
    String? fallbackTimeKey,
  }) async {
    if (rows == null || rows.isEmpty) return;
    final pk = table == 'word_stats' ? 'word_id' : 'id';
    for (final row in rows) {
      final clean = _clean(row);
      final id = clean[pk];
      if (id == null) continue;
      final existing = await txn.query(table, where: '$pk = ?', whereArgs: [id], limit: 1);
      if (existing.isEmpty) {
        await txn.insert(table, clean, conflictAlgorithm: ConflictAlgorithm.replace);
        continue;
      }
      final local = existing.first;
      final bool takeRemote;
      switch (strategy) {
        case ConflictStrategy.remote:
          takeRemote = true;
          break;
        case ConflictStrategy.local:
          takeRemote = false;
          break;
        case ConflictStrategy.newer:
          final localTime = _timeOf(local, timeKey, fallbackTimeKey);
          final remoteTime = _timeOf(clean, timeKey, fallbackTimeKey);
          takeRemote = remoteTime >= localTime;
          break;
      }
      if (takeRemote) {
        await txn.insert(table, clean, conflictAlgorithm: ConflictAlgorithm.replace);
      }
    }
  }

  int _timeOf(Map<String, Object?> row, String key, String? fallback) {
    final a = (row[key] as num?)?.toInt() ?? 0;
    final b = fallback == null ? 0 : ((row[fallback] as num?)?.toInt() ?? 0);
    return a > b ? a : b;
  }

  Map<String, Object?> _clean(Map<String, Object?> row) {
    final map = <String, Object?>{};
    row.forEach((key, value) {
      if (value is Map || value is List) {
        map[key] = value.toString();
      } else {
        map[key] = value;
      }
    });
    return map;
  }
}
