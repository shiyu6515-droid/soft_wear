import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/app_database.dart';
import '../data/models.dart';
import '../logic/file_gateway.dart';
import '../logic/plan_pack.dart';
import '../logic/recommender.dart';
import '../logic/word_import.dart';
import 'app_state.dart';
import 'notice.dart';

final Provider<AppDatabase> databaseProvider = Provider<AppDatabase>((ref) => AppDatabase.instance);

final NotifierProvider<AppController, AppState> appControllerProvider =
    NotifierProvider<AppController, AppState>(AppController.new);

/// 设置键（持久化当前范围与会话快照）。
class SettingsKeys {
  static const String language = 'active.languageId';
  static const String wordbook = 'active.wordbookId';
  static const String unit = 'active.unitId';
  static const String mode = 'active.mode';
  static const String word = 'session.wordId';
  static const String index = 'session.index';
  static const String flipped = 'session.flipped';
  static const String testInput = 'session.testInput';
  static const String verdict = 'session.verdict';
  static const String verdictAnswer = 'session.verdictAnswer';
  static const String hint = 'test.hint';
}

/// 唯一的状态容器：范围选择、记忆/测试会话、词库管理、方案打包还原都走这里。
class AppController extends Notifier<AppState> {
  final Random _rng = Random();
  bool _bootstrapping = false;
  bool _started = false;

  AppDatabase get _db => ref.read(databaseProvider);

  @override
  AppState build() {
    if (!_started) {
      _started = true;
      Future.microtask(bootstrap);
    }
    return const AppState();
  }

  // ---------------------------------------------------------------------------
  // 启动与范围加载
  // ---------------------------------------------------------------------------

  Future<void> bootstrap() async {
    if (_bootstrapping) return;
    _bootstrapping = true;
    try {
      await _db.init();
      await _seedIfEmpty();
      await _reloadFromStoredSelection();
    } finally {
      _bootstrapping = false;
    }
  }

  /// 首次启动写入一份示例数据，保证装完就能用。
  Future<void> _seedIfEmpty() async {
    final languages = await _db.listLanguages();
    if (languages.isNotEmpty) return;
    final lang = await _db.insertLanguage('英语', code: 'en');
    final book = await _db.insertWordBook(lang.id, '示例词库');
    final unit = await _db.insertUnit(book.id, '单元 1');
    final samples = <List<String>>[
      ['apple', '/ˈæpl/', 'n.', '苹果'],
      ['banana', '/bəˈnɑːnə/', 'n.', '香蕉'],
      ['computer', '/kəmˈpjuːtə/', 'n.', '计算机；电脑'],
      ['dictionary', '/ˈdɪkʃənri/', 'n.', '词典；字典'],
      ['effort', '/ˈefət/', 'n.', '努力；尝试'],
      ['fluent', '/ˈfluːənt/', 'adj.', '流利的；流畅的'],
      ['grammar', '/ˈɡræmə/', 'n.', '语法'],
      ['harvest', '/ˈhɑːvɪst/', 'n./v.', '收获；收割'],
    ];
    for (final s in samples) {
      await _db.insertWord(
        languageId: lang.id,
        wordbookId: book.id,
        unitId: unit.id,
        term: s[0],
        phonetic: s[1],
        partOfSpeech: s[2],
        meaning: s[3],
      );
    }
  }

  /// 依据数据库里的设置恢复「当前范围 + 会话」。
  Future<void> _reloadFromStoredSelection() async {
    final languages = await _db.listLanguages();

    var languageId = await _db.getSetting(SettingsKeys.language);
    if (languageId == null || !languages.any((l) => l.id == languageId)) {
      languageId = languages.isEmpty ? null : languages.first.id;
    }

    final books = languageId == null ? const <WordBook>[] : await _db.listWordBooks(languageId);
    var wordbookId = await _db.getSetting(SettingsKeys.wordbook);
    if (wordbookId == null || !books.any((b) => b.id == wordbookId)) {
      wordbookId = books.isEmpty ? null : books.first.id;
    }

    final units = wordbookId == null ? const <UnitFolder>[] : await _db.listUnits(wordbookId);
    var unitId = await _db.getSetting(SettingsKeys.unit);
    if (unitId != null && !units.any((u) => u.id == unitId)) {
      unitId = null;
    }

    final entries = wordbookId == null
        ? const <WordEntry>[]
        : await _db.listEntries(wordbookId: wordbookId, unitId: unitId);
    final stats = wordbookId == null
        ? const ScopeStats()
        : await _db.scopeStats(wordbookId: wordbookId, unitId: unitId);

    final modeName = await _db.getSetting(SettingsKeys.mode);
    final mode = StudyMode.values.firstWhere((m) => m.name == modeName, orElse: () => StudyMode.memory);

    final savedWordId = await _db.getSetting(SettingsKeys.word);
    var index = 0;
    if (savedWordId != null) {
      final found = entries.indexWhere((e) => e.word.id == savedWordId);
      if (found >= 0) index = found;
    }
    if (entries.isNotEmpty) index = index.clamp(0, entries.length - 1);

    final flipped = (await _db.getSetting(SettingsKeys.flipped)) == '1';
    final testInput = await _db.getSetting(SettingsKeys.testInput) ?? '';
    final verdictName = await _db.getSetting(SettingsKeys.verdict);
    final verdict = switch (verdictName) {
      'correct' => Verdict.correct,
      'wrong' => Verdict.wrong,
      _ => null,
    };
    final verdictAnswer = await _db.getSetting(SettingsKeys.verdictAnswer) ?? '';
    final hintEnabled = (await _db.getSetting(SettingsKeys.hint)) != '0';

    state = AppState(
      ready: true,
      languages: languages,
      wordbooks: books,
      units: units,
      entries: entries,
      scopeStats: stats,
      languageId: languageId,
      wordbookId: wordbookId,
      unitId: unitId,
      mode: mode,
      index: index,
      flipped: flipped,
      testInput: testInput,
      verdict: verdict,
      verdictAnswer: verdictAnswer,
      hintEnabled: hintEnabled,
    );
    await _persist();
  }

  /// 重新读取当前范围的数据（单词、单元、统计）。
  Future<void> refresh({bool resetPosition = false}) async {
    final books = state.languageId == null
        ? const <WordBook>[]
        : await _db.listWordBooks(state.languageId!);
    final units = state.wordbookId == null ? const <UnitFolder>[] : await _db.listUnits(state.wordbookId!);
    final entries = state.wordbookId == null
        ? const <WordEntry>[]
        : await _db.listEntries(wordbookId: state.wordbookId!, unitId: state.unitId);
    final stats = state.wordbookId == null
        ? const ScopeStats()
        : await _db.scopeStats(wordbookId: state.wordbookId!, unitId: state.unitId);
    final index = resetPosition || entries.isEmpty ? 0 : state.index.clamp(0, entries.length - 1);
    state = state.copyWith(
      languages: await _db.listLanguages(),
      wordbooks: books,
      units: units,
      entries: entries,
      scopeStats: stats,
      index: index,
    );
    await _persist();
  }

  Future<void> selectLanguage(String languageId) async {
    final languages = await _db.listLanguages();
    final books = await _db.listWordBooks(languageId);
    final wordbookId = books.isEmpty ? null : books.first.id;
    final units = wordbookId == null ? const <UnitFolder>[] : await _db.listUnits(wordbookId);
    final entries =
        wordbookId == null ? const <WordEntry>[] : await _db.listEntries(wordbookId: wordbookId, unitId: null);
    final stats = wordbookId == null
        ? const ScopeStats()
        : await _db.scopeStats(wordbookId: wordbookId, unitId: null);
    state = state.copyWith(
      languages: languages,
      languageId: languageId,
      wordbooks: books,
      wordbookId: wordbookId,
      units: units,
      unitId: null,
      entries: entries,
      scopeStats: stats,
      index: 0,
      flipped: false,
      testInput: '',
      verdict: null,
      verdictAnswer: '',
    );
    await _persist();
  }

  Future<void> selectWordBook(String wordbookId) async {
    final languageId = state.languageId;
    final wordbooks =
        languageId == null ? state.wordbooks : await _db.listWordBooks(languageId);
    final units = await _db.listUnits(wordbookId);
    final entries = await _db.listEntries(wordbookId: wordbookId, unitId: null);
    final stats = await _db.scopeStats(wordbookId: wordbookId, unitId: null);
    state = state.copyWith(
      wordbooks: wordbooks,
      wordbookId: wordbookId,
      units: units,
      unitId: null,
      entries: entries,
      scopeStats: stats,
      index: 0,
      flipped: false,
      testInput: '',
      verdict: null,
      verdictAnswer: '',
    );
    await _persist();
  }

  Future<void> selectUnit(String? unitId) async {
    final wordbookId = state.wordbookId;
    if (wordbookId == null) return;
    final entries = await _db.listEntries(wordbookId: wordbookId, unitId: unitId);
    final stats = await _db.scopeStats(wordbookId: wordbookId, unitId: unitId);
    state = state.copyWith(
      unitId: unitId,
      entries: entries,
      scopeStats: stats,
      index: 0,
      flipped: false,
      testInput: '',
      verdict: null,
      verdictAnswer: '',
    );
    await _persist();
  }

  Future<void> setMode(StudyMode mode) async {
    state = state.copyWith(
      mode: mode,
      flipped: false,
      verdict: null,
      testInput: '',
      verdictAnswer: '',
      showAnswerOnly: false,
    );
    await _persist();
  }

  // ---------------------------------------------------------------------------
  // 记忆 / 测试会话
  // ---------------------------------------------------------------------------

  void flip() {
    state = state.copyWith(flipped: !state.flipped);
    _persist();
  }

  void setTestInput(String text) {
    state = state.copyWith(testInput: text, verdict: null, verdictAnswer: '');
    _persist();
  }

  void next() => _moveBy(1);

  void previous() => _moveBy(-1);

  void randomNext() {
    final index = Recommender.pick(state.entries, excludeId: state.currentWord?.id, random: _rng);
    if (index < 0) return;
    _jumpTo(index);
  }

  void _moveBy(int delta) {
    final entries = state.entries;
    if (entries.isEmpty) return;
    final next = (state.index + delta) % entries.length;
    _jumpTo(next < 0 ? next + entries.length : next);
  }

  void _jumpTo(int index) {
    state = state.copyWith(
      index: index.clamp(0, max(0, state.entries.length - 1)),
      flipped: false,
      testInput: '',
      verdict: null,
      verdictAnswer: '',
      showAnswerOnly: false,
    );
    _persist();
  }

  void toggleRevealAnswer() {
    state = state.copyWith(showAnswerOnly: !state.showAnswerOnly);
  }

  /// 记忆模式：认识 / 不认识。
  Future<void> markKnown(bool known) async {
    final entry = state.currentEntry;
    if (entry == null) return;
    await _db.recordMemory(word: entry.word, known: known);
    await refresh();
    if (state.entries.isNotEmpty) {
      _jumpTo((state.index + 1) % state.entries.length);
    }
    _notify(
      known ? '已记录：认识' : '已记录：不认识，已加入错题本',
      kind: known ? NoticeKind.success : NoticeKind.error,
    );
  }

  /// 测试模式：提交答案。
  Future<void> submitTest() async {
    final entry = state.currentEntry;
    if (entry == null) return;
    final input = state.testInput;
    if (input.trim().isEmpty) {
      _notify('先输入答案再提交', kind: NoticeKind.error);
      return;
    }
    final correct = entry.word.accepts(input);
    await _db.recordTest(word: entry.word, input: input, correct: correct);
    final keepId = entry.word.id;
    await refresh();
    final found = state.entries.indexWhere((e) => e.word.id == keepId);
    if (found >= 0) {
      state = state.copyWith(index: found);
    }
    state = state.copyWith(
      verdict: correct ? Verdict.correct : Verdict.wrong,
      verdictAnswer: entry.word.term,
      testInput: input,
    );
    await _persist();
  }

  /// 四选一：选中某个选项后立即判定（与输入判定共用同一套统计 / 错题 / 权重逻辑）。
  Future<void> submitChoice(String selected) async {
    final entry = state.currentEntry;
    if (entry == null) return;
    if (state.verdict != null) return;
    final correct = entry.word.accepts(selected);
    await _db.recordTest(word: entry.word, input: selected, correct: correct);
    final keepId = entry.word.id;
    await refresh();
    final found = state.entries.indexWhere((e) => e.word.id == keepId);
    if (found >= 0) {
      state = state.copyWith(index: found);
    }
    state = state.copyWith(
      verdict: correct ? Verdict.correct : Verdict.wrong,
      verdictAnswer: entry.word.term,
      testInput: selected,
    );
    await _persist();
  }

  void toggleHint() {
    state = state.copyWith(hintEnabled: !state.hintEnabled);
    _persist();
  }

  void clearVerdict() {
    state = state.copyWith(verdict: null, verdictAnswer: '', testInput: '');
    _persist();
  }

  void toggleAnswer() {
    state = state.copyWith(flipped: !state.flipped);
  }

  // ---------------------------------------------------------------------------
  // 语种 / 词库 / 单元 / 单词管理
  // ---------------------------------------------------------------------------

  Future<Language> createLanguage(String name) async {
    final lang = await _db.insertLanguage(name);
    await selectLanguage(lang.id);
    return lang;
  }

  Future<void> renameLanguage(String id, String name) async {
    await _db.renameLanguage(id, name);
    await refresh();
  }

  Future<void> deleteLanguage(String id) async {
    await _db.deleteLanguage(id);
    final languages = await _db.listLanguages();
    if (languages.isEmpty) {
      await _seedIfEmpty();
    }
    await _reloadFromStoredSelection();
  }

  Future<WordBook> createWordBook(String name) async {
    final languageId = state.languageId;
    if (languageId == null) {
      throw StateError('请先创建语种');
    }
    final book = await _db.insertWordBook(languageId, name);
    await selectWordBook(book.id);
    return book;
  }

  Future<void> renameWordBook(String id, String name) async {
    await _db.renameWordBook(id, name);
    await refresh();
  }

  Future<void> deleteWordBook(String id) async {
    await _db.deleteWordBook(id);
    final languageId = state.languageId;
    final books = languageId == null ? const <WordBook>[] : await _db.listWordBooks(languageId);
    if (books.isEmpty) {
      state = state.copyWith(
        wordbooks: books,
        wordbookId: null,
        unitId: null,
        units: const <UnitFolder>[],
        entries: const <WordEntry>[],
        scopeStats: const ScopeStats(),
        index: 0,
        flipped: false,
        testInput: '',
        verdict: null,
        verdictAnswer: '',
      );
      await _persist();
      return;
    }
    if (state.wordbookId == id) {
      await selectWordBook(books.first.id);
    } else {
      await refresh();
    }
  }

  Future<UnitFolder> createUnit(String name) async {
    final wordbookId = state.wordbookId;
    if (wordbookId == null) {
      throw StateError('请先创建词库');
    }
    final unit = await _db.insertUnit(wordbookId, name);
    await refresh();
    return unit;
  }

  Future<void> renameUnit(String id, String name) async {
    await _db.renameUnit(id, name);
    await refresh();
  }

  Future<void> deleteUnit(
    String id, {
    required UnitDeleteMode mode,
    String? targetUnitId,
  }) async {
    await _db.deleteUnit(id, mode: mode, targetUnitId: targetUnitId);
    if (state.unitId == id) {
      await selectUnit(null);
    } else {
      await refresh();
    }
  }

  Future<Word?> addWord({
    required String term,
    String phonetic = '',
    String partOfSpeech = '',
    String meaning = '',
    List<String> answers = const <String>[],
    String? unitId,
  }) async {
    final wordbookId = state.wordbookId;
    final languageId = state.languageId;
    if (wordbookId == null || languageId == null) return null;
    if (term.trim().isEmpty) return null;
    final word = await _db.insertWord(
      languageId: languageId,
      wordbookId: wordbookId,
      unitId: unitId,
      term: term,
      phonetic: phonetic,
      partOfSpeech: partOfSpeech,
      meaning: meaning,
      answers: answers,
    );
    await refresh();
    return word;
  }

  Future<void> updateWord(Word word) async {
    await _db.updateWord(word);
    if (state.wordbookId == word.wordbookId) {
      await refresh();
    }
  }

  Future<void> deleteWord(String id) async {
    await _db.deleteWord(id);
    await refresh();
  }

  Future<void> moveWord(String wordId, String? unitId) async {
    await _db.moveWord(wordId, unitId);
    await refresh();
  }

  /// 批量导入单词。文件里带单元名时自动建单元，否则进入指定单元 / 未分类。
  ///
  /// [unitId] 为 null 表示导入到「未分类」；[useFileUnit] 为 true 时优先使用文件里的单元名。
  Future<int> importWords(
    List<DraftWord> drafts, {
    String? unitId,
    bool useFileUnit = true,
    String? wordbookId,
    String? languageId,
    bool refreshAfter = true,
  }) async {
    final bookId = wordbookId ?? state.wordbookId;
    final langId = languageId ?? state.languageId;
    if (bookId == null || langId == null) return 0;

    var units = await _db.listUnits(bookId);
    Future<String> unitByName(String name) async {
      for (final u in units) {
        if (u.name.trim().toLowerCase() == name.trim().toLowerCase()) return u.id;
      }
      final created = await _db.insertUnit(bookId, name);
      units = await _db.listUnits(bookId);
      return created.id;
    }

    var count = 0;
    for (final draft in drafts) {
      if (!draft.isValid) continue;
      String? target = unitId;
      final draftUnit = draft.unitName?.trim();
      if (useFileUnit && draftUnit != null && draftUnit.isNotEmpty) {
        target = await unitByName(draftUnit);
      }
      await _db.insertWord(
        languageId: langId,
        wordbookId: bookId,
        unitId: target,
        term: draft.term,
        phonetic: draft.phonetic,
        partOfSpeech: draft.partOfSpeech,
        meaning: draft.meaning,
        answers: draft.answers,
      );
      count++;
    }
    if (refreshAfter) {
      await refresh();
    }
    return count;
  }

  /// 当前词库的全部单词（导出用）。
  Future<List<Word>> currentBookWords() async {
    final wordbookId = state.wordbookId;
    if (wordbookId == null) return const <Word>[];
    return _db.listWords(wordbookId: wordbookId);
  }

  Future<List<WrongEntry>> loadWrongEntries({String? unitId, bool useCurrentScope = true}) async {
    final wordbookId = state.wordbookId;
    if (wordbookId == null) return const <WrongEntry>[];
    return _db.listWrongEntries(
      wordbookId: wordbookId,
      unitId: useCurrentScope ? (unitId ?? state.unitId) : unitId,
    );
  }

  Future<void> removeFromWrongBook(String wordId) async {
    await _db.removeFromWrongBook(wordId);
    await refresh();
  }

  // ---------------------------------------------------------------------------
  // 方案打包 / 导入还原
  // ---------------------------------------------------------------------------

  Map<String, String> _scopeSettings() => <String, String>{
        SettingsKeys.language: state.languageId ?? '',
        SettingsKeys.wordbook: state.wordbookId ?? '',
        SettingsKeys.unit: state.unitId ?? '',
        SettingsKeys.mode: state.mode.name,
      };

  /// 打包当前方案。[scopeType] 决定完整 / 词库 / 单元。
  Future<PlanPackage> exportPlan(PlanScopeType scopeType) async {
    final raw = await _db.exportRaw();
    final unitId = scopeType == PlanScopeType.unit ? state.unitId : null;
    return PlanPacker.build(
      raw: raw,
      scopeType: scopeType,
      languageId: state.languageId,
      wordbookId: state.wordbookId,
      unitId: unitId,
      languageName: state.language?.name,
      wordbookName: state.wordbook?.name,
      unitName: scopeType == PlanScopeType.unit ? state.unit?.name : null,
      scopeSettings: _scopeSettings(),
    );
  }

  /// 导入前自动备份当前数据，返回备份文件路径。
  Future<String> autoBackup(String tag) async {
    final raw = await _db.exportRaw();
    final package = PlanPacker.build(raw: raw, scopeType: PlanScopeType.full);
    final dir = await FileGateway.documentsDir();
    final file = await BackupStore.writeBackup(root: dir, bytes: package.bytes, tag: tag);
    return file.path;
  }

  /// 导入方案。失败会抛异常，数据由事务回滚，调用方只需提示。
  Future<String> importPlan(
    ParsedPlan plan, {
    required ImportMode mode,
    ConflictStrategy strategy = ConflictStrategy.newer,
  }) async {
    state = state.copyWith(busy: true);
    try {
      // 导入前先自动备份当前数据（失败也保留备份路径给调用方提示）
      final backupPath = await autoBackup('before_import');
      await _db.importRaw(plan.tables, mode: mode, strategy: strategy);
      await _reloadFromStoredSelection();
      return backupPath;
    } finally {
      state = state.copyWith(busy: false);
    }
  }

  /// 从自动备份恢复（覆盖模式）。
  Future<void> restoreBackupFile(String path) async {
    final bytes = await FileGateway.readBytes(path);
    final plan = PlanPacker.parse(bytes);
    await importPlan(plan, mode: ImportMode.replace);
  }

  // ---------------------------------------------------------------------------
  // 内部工具
  // ---------------------------------------------------------------------------

  void _notify(String message, {NoticeKind kind = NoticeKind.info}) {
    ref.read(noticeProvider.notifier).show(message, kind: kind);
  }

  Future<void> _persist() async {
    if (!state.ready) return;
    final values = <String, String>{
      SettingsKeys.language: state.languageId ?? '',
      SettingsKeys.wordbook: state.wordbookId ?? '',
      SettingsKeys.unit: state.unitId ?? '',
      SettingsKeys.mode: state.mode.name,
      SettingsKeys.word: state.currentWord?.id ?? '',
      SettingsKeys.index: '${state.index}',
      SettingsKeys.flipped: state.flipped ? '1' : '0',
      SettingsKeys.testInput: state.testInput,
      SettingsKeys.verdict: state.verdict?.name ?? '',
      SettingsKeys.verdictAnswer: state.verdictAnswer,
      SettingsKeys.hint: state.hintEnabled ? '1' : '0',
    };
    try {
      await _db.setSettings(values);
    } catch (_) {
      // 持久化失败不阻塞 UI
    }
  }
}
