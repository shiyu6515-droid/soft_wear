import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/app_database.dart';
import '../../data/models.dart';
import '../../state/app_controller.dart';
import '../dialogs.dart';
import 'book_screen.dart';

/// 词库管理入口：语种 + 词库。
class LibraryScreen extends ConsumerStatefulWidget {
  const LibraryScreen({super.key});

  @override
  ConsumerState<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends ConsumerState<LibraryScreen> {
  List<WordBook> _books = const <WordBook>[];
  Map<String, int> _wordCounts = const <String, int>{};
  Map<String, int> _unitCounts = const <String, int>{};
  bool _loading = true;

  AppDatabase get _db => AppDatabase.instance;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final state = ref.read(appControllerProvider);
    final languageId = state.languageId;
    setState(() => _loading = true);
    final books = languageId == null ? const <WordBook>[] : await _db.listWordBooks(languageId);
    final words = await _db.wordCountByBook();
    final units = await _db.unitCountByBook();
    if (!mounted) return;
    setState(() {
      _books = books;
      _wordCounts = words;
      _unitCounts = units;
      _loading = false;
    });
  }

  Future<void> _refresh() async {
    await ref.read(appControllerProvider.notifier).refresh();
    await _load();
  }

  Future<void> _addLanguage() async {
    final name = await showTextPrompt(context, title: '新建语种', label: '语种名称', hint: '例如：英语 / 日语 / 法语');
    if (name == null) return;
    await ref.read(appControllerProvider.notifier).createLanguage(name);
    await _load();
  }

  Future<void> _renameLanguage(Language language) async {
    final name = await showTextPrompt(context, title: '重命名语种', label: '名称', initial: language.name);
    if (name == null) return;
    await ref.read(appControllerProvider.notifier).renameLanguage(language.id, name);
    await _refresh();
  }

  Future<void> _deleteLanguage(Language language) async {
    final ok = await showConfirm(
      context,
      title: '删除语种',
      message: '确定删除「${language.name}」？它下面的所有词库、单词和学习记录都会被删除。',
      confirmText: '删除',
      destructive: true,
    );
    if (!ok) return;
    await ref.read(appControllerProvider.notifier).deleteLanguage(language.id);
    await _load();
  }

  Future<void> _addBook() async {
    final name = await showTextPrompt(context, title: '新建词库', label: '词库名称', hint: '例如：四级词汇');
    if (name == null) return;
    await ref.read(appControllerProvider.notifier).createWordBook(name);
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(appControllerProvider);
    final scheme = Theme.of(context).colorScheme;

    // 数据库首次加载完成（或切换语种）后自动刷新列表
    ref.listen<bool>(appControllerProvider.select((s) => s.ready), (previous, next) {
      if (previous != true && next) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _load());
      }
    });
    ref.listen<String?>(appControllerProvider.select((s) => s.languageId), (previous, next) {
      if (previous != null && previous != next) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _load());
      }
    });

    return Scaffold(
      appBar: AppBar(
        title: const Text('词库管理'),
        actions: [
          IconButton(
            tooltip: '新建语种',
            icon: const Icon(Icons.add),
            onPressed: _addLanguage,
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _addBook,
        icon: const Icon(Icons.library_add_outlined),
        label: const Text('新建词库'),
      ),
      body: Column(
        children: [
          SizedBox(
            height: 62,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              children: [
                ...state.languages.map((l) {
                  final selected = l.id == state.languageId;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: FilterChip(
                      selected: selected,
                      label: Text(l.name),
                      onSelected: (_) async {
                        if (selected) return;
                        await ref.read(appControllerProvider.notifier).selectLanguage(l.id);
                        await _load();
                      },
                      onDeleted: () => _deleteLanguage(l),
                      deleteIcon: const Icon(Icons.close, size: 16),
                    ),
                  );
                }),
                ActionChip(
                  avatar: const Icon(Icons.add, size: 18),
                  label: const Text('新语种'),
                  onPressed: _addLanguage,
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          if (_loading)
            const Expanded(child: Center(child: CircularProgressIndicator()))
          else if (_books.isEmpty)
            Expanded(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.menu_book_outlined, size: 56, color: scheme.outline),
                      const SizedBox(height: 12),
                      const Text('还没有词库'),
                      const SizedBox(height: 8),
                      FilledButton.icon(
                        onPressed: _addBook,
                        icon: const Icon(Icons.add),
                        label: const Text('新建词库'),
                      ),
                    ],
                  ),
                ),
              ),
            )
          else
            Expanded(
              child: ListView.separated(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
                itemCount: _books.length,
                separatorBuilder: (_, __) => const SizedBox(height: 8),
                itemBuilder: (context, i) {
                  final book = _books[i];
                  final language = state.languages.firstWhere(
                    (l) => l.id == book.languageId,
                    orElse: () => Language(id: book.languageId, name: '', createdAt: 0),
                  );
                  final active = book.id == state.wordbookId;
                  return Card(
                    elevation: 0,
                    margin: EdgeInsets.zero,
                    color: active ? scheme.primaryContainer.withOpacity(0.45) : scheme.surfaceContainerLow,
                    child: ListTile(
                      leading: Icon(
                        active ? Icons.book : Icons.book_outlined,
                        color: active ? scheme.primary : null,
                      ),
                      title: Text(
                        book.name,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: Text(
                        '${_unitCounts[book.id] ?? 0} 个单元 · ${_wordCounts[book.id] ?? 0} 个单词'
                        '${active ? ' · 当前学习' : ''}',
                      ),
                      onTap: () async {
                        await ref.read(appControllerProvider.notifier).selectWordBook(book.id);
                        if (!mounted) return;
                        await Navigator.of(context).push(
                          MaterialPageRoute<bool>(
                            builder: (_) => BookScreen(book: book, language: language),
                          ),
                        );
                        await _load();
                      },
                      trailing: PopupMenuButton<String>(
                        onSelected: (value) async {
                          if (value == 'rename') {
                            final name = await showTextPrompt(
                              context,
                              title: '重命名词库',
                              label: '名称',
                              initial: book.name,
                            );
                            if (name == null) return;
                            await _db.renameWordBook(book.id, name);
                            await _refresh();
                          } else if (value == 'delete') {
                            final ok = await showConfirm(
                              context,
                              title: '删除词库',
                              message: '确定删除「${book.name}」？单元、单词、学习进度和错题记录都会一起删除。',
                              confirmText: '删除',
                              destructive: true,
                            );
                            if (!ok) return;
                            await _db.deleteWordBook(book.id);
                            await _refresh();
                          }
                        },
                        itemBuilder: (context) => const [
                          PopupMenuItem(value: 'rename', child: Text('重命名')),
                          PopupMenuItem(value: 'delete', child: Text('删除词库')),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}
