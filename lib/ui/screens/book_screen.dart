import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/responsive.dart';
import '../../core/text_utils.dart';
import '../../data/app_database.dart';
import '../../data/models.dart';
import '../../logic/file_gateway.dart';
import '../../logic/word_export.dart';
import '../../logic/word_import.dart';
import '../../state/app_controller.dart';
import '../../state/notice.dart';
import '../dialogs.dart';
import 'word_editor_screen.dart';

const String _kAllUnits = '__all_units__';
const String _kNoUnit = '__no_unit__';

/// 词库管理：单元 / 文件夹 + 单词列表 + 导入导出。
class BookScreen extends ConsumerStatefulWidget {
  const BookScreen({super.key, required this.book, required this.language});

  final WordBook book;
  final Language language;

  @override
  ConsumerState<BookScreen> createState() => _BookScreenState();
}

class _BookScreenState extends ConsumerState<BookScreen> {
  late String _filter = _kAllUnits;
  List<UnitFolder> _units = const <UnitFolder>[];
  Map<String, int> _counts = const <String, int>{};
  int _uncategorized = 0;
  List<Word> _words = const <Word>[];
  bool _loading = true;

  AppDatabase get _db => AppDatabase.instance;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final units = await _db.listUnits(widget.book.id);
    final counts = await _db.unitWordCounts(widget.book.id);
    final uncategorized = await _db.uncategorizedWordCount(widget.book.id);
    final String? unitId = switch (_filter) {
      _kAllUnits => null,
      _kNoUnit => null,
      _ => _filter,
    };
    List<Word> words;
    if (_filter == _kAllUnits) {
      words = await _db.listWords(wordbookId: widget.book.id);
    } else if (_filter == _kNoUnit) {
      final all = await _db.listWords(wordbookId: widget.book.id);
      words = all.where((w) => w.isUncategorized).toList();
    } else {
      words = await _db.listWords(wordbookId: widget.book.id, unitId: unitId);
    }
    if (!mounted) return;
    setState(() {
      _units = units;
      _counts = counts;
      _uncategorized = uncategorized;
      _words = words;
      _loading = false;
    });
  }

  Future<void> _refreshAll() async {
    await _load();
    await ref.read(appControllerProvider.notifier).refresh();
  }

  // ---------------------------------------------------------------------------
  // 单元操作
  // ---------------------------------------------------------------------------

  Future<void> _addUnit() async {
    final name = await showTextPrompt(context, title: '新建单元 / 文件夹', label: '名称', hint: '例如：单元 2');
    if (name == null) return;
    await _db.insertUnit(widget.book.id, name);
    await _refreshAll();
  }

  Future<void> _renameUnit(UnitFolder unit) async {
    final name = await showTextPrompt(context, title: '重命名单元', label: '名称', initial: unit.name);
    if (name == null) return;
    await _db.renameUnit(unit.id, name);
    await _refreshAll();
  }

  Future<void> _deleteUnit(UnitFolder unit) async {
    final count = _counts[unit.id] ?? 0;
    final choice = await showUnitDeleteDialog(
      context,
      unit: unit,
      siblings: _units,
      wordCount: count,
    );
    if (choice == null) return;
    await _db.deleteUnit(unit.id, mode: choice.mode, targetUnitId: choice.targetUnitId);
    if (_filter == unit.id) _filter = _kAllUnits;
    await _refreshAll();
  }

  // ---------------------------------------------------------------------------
  // 单词操作
  // ---------------------------------------------------------------------------

  Future<void> _addWord() async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => WordEditorScreen(
          languageId: widget.language.id,
          wordbookId: widget.book.id,
          units: _units,
          initialUnitId: (_filter != _kAllUnits && _filter != _kNoUnit) ? _filter : null,
        ),
      ),
    );
    if (changed == true) await _refreshAll();
  }

  Future<void> _editWord(Word word) async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => WordEditorScreen(
          languageId: widget.language.id,
          wordbookId: widget.book.id,
          units: _units,
          word: word,
        ),
      ),
    );
    if (changed == true) await _refreshAll();
  }

  Future<void> _deleteWord(Word word) async {
    final ok = await showConfirm(
      context,
      title: '删除单词',
      message: '确定删除「${word.term}」？学习记录也会一起删除。',
      confirmText: '删除',
      destructive: true,
    );
    if (!ok) return;
    await _db.deleteWord(word.id);
    await _refreshAll();
  }

  Future<void> _moveWord(Word word) async {
    final target = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text('把「${word.term}」移动到', style: Theme.of(ctx).textTheme.titleMedium),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.inbox_outlined),
              title: const Text('未分类'),
              selected: word.isUncategorized,
              onTap: () => Navigator.of(ctx).pop(_kNoUnit),
            ),
            ..._units.map(
              (u) => ListTile(
                leading: const Icon(Icons.folder_outlined),
                title: Text(u.name),
                selected: word.unitId == u.id,
                onTap: () => Navigator.of(ctx).pop(u.id),
              ),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (target == null) return;
    await _db.moveWord(word.id, target == _kNoUnit ? null : target);
    await _refreshAll();
  }

  // ---------------------------------------------------------------------------
  // 导入 / 导出
  // ---------------------------------------------------------------------------

  Future<void> _importWords() async {
    PickedFileData? picked;
    try {
      picked = await FileGateway.pick(extensions: const ['json', 'csv', 'txt'], allowAny: true);
    } catch (e) {
      _toast('打开文件选择器失败：$e', kind: NoticeKind.error);
      return;
    }
    if (picked == null) {
      _toast('没有选择文件', kind: NoticeKind.info);
      return;
    }
    final content = utf8.decode(picked.bytes, allowMalformed: true);
    final looksJson = picked.extension == 'json' ||
        content.trimLeft().startsWith('[') ||
        content.trimLeft().startsWith('{');
    List<DraftWord> drafts;
    try {
      drafts = WordFileParser.parse(content, isJson: looksJson);
    } catch (e) {
      _toast('解析失败：$e', kind: NoticeKind.error);
      return;
    }
    if (drafts.isEmpty) {
      _toast('文件里没有可导入的单词', kind: NoticeKind.error);
      return;
    }
    if (!mounted) return;

    final target = await _chooseImportTarget(drafts);
    if (target == null) return;
    final count = await ref.read(appControllerProvider.notifier).importWords(
          drafts,
          unitId: target.unitId,
          useFileUnit: target.useFileUnit,
          wordbookId: widget.book.id,
          languageId: widget.language.id,
          refreshAfter: false,
        );
    await _refreshAll();
    _toast('已导入 $count 个单词', kind: NoticeKind.success);
  }

  Future<({String? unitId, bool useFileUnit})?> _chooseImportTarget(List<DraftWord> drafts) async {
    var useFileUnit = drafts.any((d) => (d.unitName ?? '').isNotEmpty);
    String? unitId;
    return showDialog<({String? unitId, bool useFileUnit})>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: const Text('导入到哪个单元'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('共解析到 ${drafts.length} 个单词'),
                const SizedBox(height: 8),
                SwitchListTile(
                  value: useFileUnit,
                  onChanged: (v) => setState(() {
                    useFileUnit = v;
                  }),
                  contentPadding: EdgeInsets.zero,
                  title: const Text('按文件里的单元字段归入'),
                  subtitle: const Text('没有单元字段的单词进入下面选择的单元'),
                ),
                if (!useFileUnit)
                  DropdownButtonFormField<String>(
                    value: unitId ?? _kNoUnit,
                    decoration: const InputDecoration(labelText: '导入到'),
                    items: [
                      const DropdownMenuItem<String>(value: _kNoUnit, child: Text('未分类')),
                      ..._units.map((u) => DropdownMenuItem<String>(value: u.id, child: Text(u.name))),
                    ],
                    onChanged: (v) => setState(() => unitId = (v == null || v == _kNoUnit) ? null : v),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('取消')),
            FilledButton(
              onPressed: () {
                if (!useFileUnit) {
                  Navigator.of(ctx).pop((unitId: unitId, useFileUnit: false));
                  return;
                }
                Navigator.of(ctx).pop((unitId: unitId, useFileUnit: true));
              },
              child: const Text('开始导入'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _exportWords({required bool asCsv}) async {
    final words = await _db.listWords(wordbookId: widget.book.id);
    if (words.isEmpty) {
      _toast('词库还是空的', kind: NoticeKind.error);
      return;
    }
    final unitNames = {for (final u in _units) u.id: u.name};
    final content = asCsv
        ? '\uFEFF${WordExporter.toCsv(words, unitNames: unitNames)}'
        : WordExporter.toJson(words, unitNames: unitNames);
    final stamp = DateTime.now();
    String two(int v) => v.toString().padLeft(2, '0');
    final fileName =
        '${widget.book.name}_${stamp.year}${two(stamp.month)}${two(stamp.day)}.${asCsv ? 'csv' : 'json'}';
    final outcome = await FileGateway.save(
      fileName: fileName,
      bytes: Uint8List.fromList(utf8.encode(content)),
      dialogTitle: '导出词库',
    );
    switch (outcome) {
      case SaveOutcome.saved:
        _toast('已保存 $fileName', kind: NoticeKind.success);
        break;
      case SaveOutcome.shared:
        _toast('已打开分享面板', kind: NoticeKind.success);
        break;
      case SaveOutcome.cancelled:
        _toast('已取消', kind: NoticeKind.info);
        break;
    }
  }

  // ---------------------------------------------------------------------------
  // 词库操作
  // ---------------------------------------------------------------------------

  Future<void> _renameBook() async {
    final name = await showTextPrompt(context, title: '重命名词库', label: '名称', initial: widget.book.name);
    if (name == null) return;
    await _db.renameWordBook(widget.book.id, name);
    await ref.read(appControllerProvider.notifier).refresh();
    if (!mounted) return;
    setState(() {});
    _toast('已重命名', kind: NoticeKind.success);
  }

  Future<void> _deleteBook() async {
    final ok = await showConfirm(
      context,
      title: '删除词库',
      message: '确定删除「${widget.book.name}」？该词库下的单元、单词、学习进度和错题记录都会一起删除，且无法恢复。',
      confirmText: '删除词库',
      destructive: true,
    );
    if (!ok) return;
    await _db.deleteWordBook(widget.book.id);
    await ref.read(appControllerProvider.notifier).refresh(resetPosition: true);
    if (!mounted) return;
    Navigator.of(context).pop(true);
  }

  void _toast(String message, {NoticeKind kind = NoticeKind.info}) {
    if (!mounted) return;
    ref.read(noticeProvider.notifier).show(message, kind: kind);
  }

  // ---------------------------------------------------------------------------
  // UI
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final layout = LayoutSpec.of(context);
    final wide = layout.isTablet || MediaQuery.of(context).size.width >= 720;

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(widget.book.name, style: const TextStyle(fontWeight: FontWeight.w600)),
            Text('${widget.language.name} · ${_words.length} 词', style: Theme.of(context).textTheme.labelSmall),
          ],
        ),
        actions: [
          IconButton(
            tooltip: '导入单词',
            icon: const Icon(Icons.file_download_outlined),
            onPressed: _importWords,
          ),
          PopupMenuButton<String>(
            tooltip: '导出',
            icon: const Icon(Icons.file_upload_outlined),
            onSelected: (value) => _exportWords(asCsv: value == 'csv'),
            itemBuilder: (context) => const [
              PopupMenuItem(value: 'csv', child: Text('导出 CSV')),
              PopupMenuItem(value: 'json', child: Text('导出 JSON')),
            ],
          ),
          PopupMenuButton<String>(
            onSelected: (value) {
              if (value == 'rename') _renameBook();
              if (value == 'delete') _deleteBook();
            },
            itemBuilder: (context) => const [
              PopupMenuItem(value: 'rename', child: Text('重命名词库')),
              PopupMenuItem(value: 'delete', child: Text('删除词库')),
            ],
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _addWord,
        icon: const Icon(Icons.add),
        label: const Text('添加单词'),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : wide
              ? Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(width: 300, child: _unitPanel(context)),
                    const VerticalDivider(width: 1),
                    Expanded(child: _wordList(context)),
                  ],
                )
              : Column(
                  children: [
                    SizedBox(height: 110, child: _unitPanel(context, horizontal: true)),
                    Expanded(child: _wordList(context)),
                  ],
                ),
    );
  }

  Widget _unitPanel(BuildContext context, {bool horizontal = false}) {
    final scheme = Theme.of(context).colorScheme;
    final items = <Widget>[
      ListTile(
        leading: const Icon(Icons.select_all),
        title: const Text('全部单词'),
        trailing: Text('${_counts.values.fold<int>(0, (a, b) => a + b) + _uncategorized}'),
        selected: _filter == _kAllUnits,
        onTap: () {
          setState(() => _filter = _kAllUnits);
          _load();
        },
      ),
      ..._units.map(
        (u) => ListTile(
          leading: const Icon(Icons.folder_outlined),
          title: Text(u.name, maxLines: 1, overflow: TextOverflow.ellipsis),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('${_counts[u.id] ?? 0}'),
              PopupMenuButton<String>(
                icon: const Icon(Icons.more_vert, size: 18),
                onSelected: (value) {
                  if (value == 'rename') _renameUnit(u);
                  if (value == 'delete') _deleteUnit(u);
                },
                itemBuilder: (context) => const [
                  PopupMenuItem(value: 'rename', child: Text('重命名')),
                  PopupMenuItem(value: 'delete', child: Text('删除单元')),
                ],
              ),
            ],
          ),
          selected: _filter == u.id,
          onTap: () {
            setState(() => _filter = u.id);
            _load();
          },
        ),
      ),
      ListTile(
        leading: const Icon(Icons.inbox_outlined),
        title: const Text('未分类'),
        trailing: Text('$_uncategorized'),
        selected: _filter == _kNoUnit,
        onTap: () {
          setState(() => _filter = _kNoUnit);
          _load();
        },
      ),
    ];

    if (horizontal) {
      return ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        children: [
          ...items.map(
            (tile) => SizedBox(
              width: 200,
              child: Card(
                elevation: 0,
                color: scheme.surfaceContainerLow,
                margin: const EdgeInsets.only(right: 8),
                child: tile,
              ),
            ),
          ),
          OutlinedButton.icon(
            onPressed: _addUnit,
            icon: const Icon(Icons.create_new_folder_outlined),
            label: const Text('新建单元'),
          ),
        ],
      );
    }

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 8, 4),
          child: Row(
            children: [
              Text('单元 / 文件夹', style: Theme.of(context).textTheme.titleSmall),
              const Spacer(),
              IconButton(
                tooltip: '新建单元',
                onPressed: _addUnit,
                icon: const Icon(Icons.create_new_folder_outlined),
              ),
            ],
          ),
        ),
        Expanded(child: ListView(children: items)),
      ],
    );
  }

  Widget _wordList(BuildContext context) {
    if (_words.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.inbox_outlined, size: 52),
              const SizedBox(height: 12),
              const Text('这里还没有单词'),
              const SizedBox(height: 8),
              FilledButton.icon(
                onPressed: _addWord,
                icon: const Icon(Icons.add),
                label: const Text('添加单词'),
              ),
            ],
          ),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 96),
      itemCount: _words.length,
      separatorBuilder: (_, __) => const SizedBox(height: 6),
      itemBuilder: (context, i) {
        final word = _words[i];
        final unitName = word.unitId == null
            ? '未分类'
            : _units.where((u) => u.id == word.unitId).map((u) => u.name).join();
        return Card(
          elevation: 0,
          margin: EdgeInsets.zero,
          color: Theme.of(context).colorScheme.surfaceContainerLow,
          child: ListTile(
            // 术语单独占一行；音标 / 英文全称另起一行并省略，
            // 长全称不会再和术语挤在同一行导致溢出。
            title: Text(
              word.term,
              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (word.phonetic.isNotEmpty)
                  Text(
                    word.phonetic,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                  ),
                Text(
                  '${word.partOfSpeech.isEmpty ? '' : '${word.partOfSpeech} '}${ellipsis(word.meaning, 60)}'
                  '  ·  $unitName',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
            trailing: PopupMenuButton<String>(
              onSelected: (value) {
                if (value == 'edit') _editWord(word);
                if (value == 'move') _moveWord(word);
                if (value == 'delete') _deleteWord(word);
              },
              itemBuilder: (context) => const [
                PopupMenuItem(value: 'edit', child: Text('编辑')),
                PopupMenuItem(value: 'move', child: Text('移动到单元')),
                PopupMenuItem(value: 'delete', child: Text('删除')),
              ],
            ),
            onTap: () => _editWord(word),
          ),
        );
      },
    );
  }
}
