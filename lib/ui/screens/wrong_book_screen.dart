import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/app_database.dart';
import '../../data/models.dart';
import '../../state/app_controller.dart';
import '../../state/notice.dart';
import 'wrong_practice_screen.dart';

enum WrongFilter { current, book, all }

/// 错题本：按当前单元 / 当前词库 / 全部查看，可移出或重新测试。
class WrongBookScreen extends ConsumerStatefulWidget {
  const WrongBookScreen({super.key});

  @override
  ConsumerState<WrongBookScreen> createState() => _WrongBookScreenState();
}

class _WrongBookScreenState extends ConsumerState<WrongBookScreen> {
  WrongFilter _filter = WrongFilter.current;
  List<WrongEntry> _entries = const <WrongEntry>[];
  bool _loading = true;

  /// 手写时间格式化（不引入 intl，避免和 flutter_localizations 的版本锁定冲突）。
  static String _formatTime(int millis) {
    final t = DateTime.fromMillisecondsSinceEpoch(millis);
    String two(int v) => v.toString().padLeft(2, '0');
    return '${two(t.month)}-${two(t.day)} ${two(t.hour)}:${two(t.minute)}';
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final state = ref.read(appControllerProvider);
    final db = AppDatabase.instance;
    setState(() => _loading = true);
    List<WrongEntry> entries;
    switch (_filter) {
      case WrongFilter.current:
        final wordbookId = state.wordbookId;
        entries = wordbookId == null
            ? const <WrongEntry>[]
            : await db.listWrongEntries(wordbookId: wordbookId, unitId: state.unitId);
        break;
      case WrongFilter.book:
        final wordbookId = state.wordbookId;
        entries =
            wordbookId == null ? const <WrongEntry>[] : await db.listWrongEntries(wordbookId: wordbookId);
        break;
      case WrongFilter.all:
        entries = await db.listAllWrongEntries();
        break;
    }
    if (!mounted) return;
    setState(() {
      _entries = entries;
      _loading = false;
    });
  }

  Future<void> _remove(WrongEntry entry) async {
    await ref.read(appControllerProvider.notifier).removeFromWrongBook(entry.word.id);
    await _load();
    if (!mounted) return;
    ref.read(noticeProvider.notifier).show(
          '已把「${entry.word.term}」移出错题本',
          kind: NoticeKind.success,
        );
  }

  void _practice() {
    if (_entries.isEmpty) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => WrongPracticeScreen(entries: List<WrongEntry>.of(_entries)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(appControllerProvider);
    final scheme = Theme.of(context).colorScheme;
    final hasUnit = state.unitId != null;

    ref.listen<bool>(appControllerProvider.select((s) => s.ready), (previous, next) {
      if (previous != true && next) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _load());
      }
    });

    return Scaffold(
      appBar: AppBar(
        title: const Text('错题本'),
        actions: [
          IconButton(
            tooltip: '重新测试这些错题',
            icon: const Icon(Icons.playlist_play),
            onPressed: _entries.isEmpty ? null : _practice,
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Row(
              children: [
                Expanded(
                  child: SegmentedButton<WrongFilter>(
                    segments: [
                      ButtonSegment(
                        value: WrongFilter.current,
                        label: Text(hasUnit ? '当前单元' : '当前范围'),
                      ),
                      const ButtonSegment(value: WrongFilter.book, label: Text('当前词库')),
                      const ButtonSegment(value: WrongFilter.all, label: Text('全部')),
                    ],
                    selected: {_filter},
                    showSelectedIcon: false,
                    onSelectionChanged: (v) {
                      setState(() => _filter = v.first);
                      _load();
                    },
                    style: ButtonStyle(
                      visualDensity: VisualDensity.compact,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
            child: Row(
              children: [
                Text(
                  '共 ${_entries.length} 个待加强单词',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                ),
                const Spacer(),
                if (_entries.isNotEmpty)
                  TextButton.icon(
                    onPressed: _practice,
                    icon: const Icon(Icons.edit_outlined, size: 18),
                    label: const Text('重新测试'),
                  ),
              ],
            ),
          ),
          if (_loading)
            const Expanded(child: Center(child: CircularProgressIndicator()))
          else if (_entries.isEmpty)
            Expanded(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.emoji_events_outlined, size: 56, color: scheme.outline),
                      const SizedBox(height: 12),
                      const Text('这个范围还没有错题'),
                      const SizedBox(height: 6),
                      Text(
                        '测试答错或标记不认识的单词会出现在这里',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
              ),
            )
          else
            Expanded(
              child: RefreshIndicator(
                onRefresh: _load,
                child: ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                  itemCount: _entries.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (context, i) {
                    final e = _entries[i];
                    return Card(
                      elevation: 0,
                      margin: EdgeInsets.zero,
                      color: scheme.surfaceContainerLow,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Flexible(
                                        child: Text(
                                          e.word.term,
                                          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      if (e.word.phonetic.isNotEmpty)
                                        Text(
                                          e.word.phonetic,
                                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                                color: scheme.onSurfaceVariant,
                                              ),
                                        ),
                                    ],
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '${e.word.partOfSpeech.isEmpty ? '' : '${e.word.partOfSpeech} '}${e.word.meaning}',
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: Theme.of(context).textTheme.bodyMedium,
                                  ),
                                  const SizedBox(height: 6),
                                  Wrap(
                                    spacing: 10,
                                    runSpacing: 4,
                                    children: [
                                      _tag(context, '错误 ${e.stat.wrongCount} 次'),
                                      _tag(context, '连对 ${e.stat.correctStreak} 次'),
                                      if (e.lastWrongAt > 0)
                                        _tag(context, '最近 ${_formatTime(e.lastWrongAt)}'),
                                      if (e.lastWrongInput.trim().isNotEmpty)
                                        _tag(context, '错答 ${e.lastWrongInput}'),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            PopupMenuButton<String>(
                              onSelected: (value) {
                                if (value == 'remove') _remove(e);
                                if (value == 'practice') {
                                  Navigator.of(context).push(
                                    MaterialPageRoute<void>(
                                      builder: (_) => WrongPracticeScreen(entries: [e]),
                                    ),
                                  );
                                }
                              },
                              itemBuilder: (context) => const [
                                PopupMenuItem(value: 'practice', child: Text('单独测试')),
                                PopupMenuItem(value: 'remove', child: Text('移出错题本')),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _tag(BuildContext context, String text) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withOpacity(0.6),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(text, style: Theme.of(context).textTheme.labelSmall),
    );
  }
}
