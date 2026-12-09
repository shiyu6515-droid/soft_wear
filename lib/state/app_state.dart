import '../data/models.dart';

/// 学习模式。
enum StudyMode {
  memory,
  test;

  String get label => this == StudyMode.memory ? '记忆模式' : '测试模式';
}

/// 测试判定结果。
enum Verdict { correct, wrong }

const Object _unset = Object();

/// 全局不可变 UI 状态。
///
/// 所有界面都读它；切换横竖屏 / 切后台不会重建 Provider 容器，
/// 因此当前词库、当前单词、卡片正反面、测试输入与判定结果都不会丢。
class AppState {
  const AppState({
    this.ready = false,
    this.busy = false,
    this.languages = const <Language>[],
    this.wordbooks = const <WordBook>[],
    this.units = const <UnitFolder>[],
    this.entries = const <WordEntry>[],
    this.scopeStats = const ScopeStats(),
    this.languageId,
    this.wordbookId,
    this.unitId,
    this.mode = StudyMode.memory,
    this.index = 0,
    this.flipped = false,
    this.testInput = '',
    this.verdict,
    this.verdictAnswer = '',
    this.notice,
    this.noticeSeq = 0,
    this.showAnswerOnly = false,
  });

  final bool ready;
  final bool busy;

  final List<Language> languages;
  final List<WordBook> wordbooks;
  final List<UnitFolder> units;
  final List<WordEntry> entries;
  final ScopeStats scopeStats;

  final String? languageId;
  final String? wordbookId;

  /// null = 整个词库。
  final String? unitId;

  final StudyMode mode;
  final int index;
  final bool flipped;
  final String testInput;
  final Verdict? verdict;
  final String verdictAnswer;

  /// 一次性提示（SnackBar 用），变化时靠 noticeSeq 触发。
  final String? notice;
  final int noticeSeq;

  /// 当前词是否已经翻到背面（测试模式问「看答案」用）。
  final bool showAnswerOnly;

  AppState initial() => const AppState();

  // ---------------------------------------------------------------------------
  // 派生属性
  // ---------------------------------------------------------------------------

  Language? get language {
    for (final l in languages) {
      if (l.id == languageId) return l;
    }
    return languages.isEmpty ? null : languages.first;
  }

  WordBook? get wordbook {
    for (final b in wordbooks) {
      if (b.id == wordbookId) return b;
    }
    return wordbooks.isEmpty ? null : wordbooks.first;
  }

  UnitFolder? get unit {
    if (unitId == null) return null;
    for (final u in units) {
      if (u.id == unitId) return u;
    }
    return null;
  }

  bool get hasScope => wordbook != null;

  bool get isEmptyScope => entries.isEmpty;

  WordEntry? get currentEntry {
    if (entries.isEmpty) return null;
    final i = index.clamp(0, entries.length - 1);
    return entries[i];
  }

  Word? get currentWord => currentEntry?.word;

  /// 「英语 / 四级词汇 / 单元1」或「英语 / 四级词汇 / 整个词库」。
  String get rangeLabel {
    final parts = <String>[];
    if (language != null) parts.add(language!.name);
    if (wordbook != null) parts.add(wordbook!.name);
    if (wordbook != null) parts.add(unit?.name ?? '整个词库');
    if (parts.isEmpty) return '未选择范围';
    return parts.join(' / ');
  }

  String get scopeShortLabel {
    if (wordbook == null) return '未选择';
    return unit?.name ?? '整个词库';
  }

  String get progressLabel {
    if (entries.isEmpty) return '0 / 0';
    return '${index.clamp(0, entries.length - 1) + 1} / ${entries.length}';
  }

  double get progressValue {
    if (entries.isEmpty) return 0;
    return (index.clamp(0, entries.length - 1) + 1) / entries.length;
  }

  Scope get scope => Scope(languageId: languageId, wordbookId: wordbookId, unitId: unitId);

  AppState copyWith({
    bool? ready,
    bool? busy,
    List<Language>? languages,
    List<WordBook>? wordbooks,
    List<UnitFolder>? units,
    List<WordEntry>? entries,
    ScopeStats? scopeStats,
    Object? languageId = _unset,
    Object? wordbookId = _unset,
    Object? unitId = _unset,
    StudyMode? mode,
    int? index,
    bool? flipped,
    String? testInput,
    Object? verdict = _unset,
    String? verdictAnswer,
    Object? notice = _unset,
    int? noticeSeq,
    bool? showAnswerOnly,
  }) {
    return AppState(
      ready: ready ?? this.ready,
      busy: busy ?? this.busy,
      languages: languages ?? this.languages,
      wordbooks: wordbooks ?? this.wordbooks,
      units: units ?? this.units,
      entries: entries ?? this.entries,
      scopeStats: scopeStats ?? this.scopeStats,
      languageId: languageId == _unset ? this.languageId : languageId as String?,
      wordbookId: wordbookId == _unset ? this.wordbookId : wordbookId as String?,
      unitId: unitId == _unset ? this.unitId : unitId as String?,
      mode: mode ?? this.mode,
      index: index ?? this.index,
      flipped: flipped ?? this.flipped,
      testInput: testInput ?? this.testInput,
      verdict: verdict == _unset ? this.verdict : verdict as Verdict?,
      verdictAnswer: verdictAnswer ?? this.verdictAnswer,
      notice: notice == _unset ? this.notice : notice as String?,
      noticeSeq: noticeSeq ?? this.noticeSeq,
      showAnswerOnly: showAnswerOnly ?? this.showAnswerOnly,
    );
  }
}
