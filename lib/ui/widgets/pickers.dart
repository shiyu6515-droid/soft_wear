import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models.dart';
import '../../state/app_controller.dart';
import '../dialogs.dart';

/// 选择语种。
Future<void> pickLanguage(BuildContext context, WidgetRef ref) async {
  final state = ref.read(appControllerProvider);
  final controller = ref.read(appControllerProvider.notifier);
  final selected = await showModalBottomSheet<String>(
    context: context,
    showDragHandle: true,
    builder: (ctx) => _PickerSheet(
      title: '切换语种',
      items: state.languages
          .map((l) => _PickerItem(id: l.id, title: l.name, selected: l.id == state.languageId))
          .toList(),
      createLabel: '新建语种',
      onCreate: () async {
        final name = await showTextPrompt(ctx, title: '新建语种', label: '语种名称', hint: '例如：英语 / 日语');
        if (name == null) return;
        final lang = await controller.createLanguage(name);
        if (ctx.mounted) Navigator.of(ctx).pop(lang.id);
      },
    ),
  );
  if (selected != null && selected != state.languageId) {
    await controller.selectLanguage(selected);
  }
}

/// 选择词库。
Future<void> pickWordBook(BuildContext context, WidgetRef ref) async {
  final state = ref.read(appControllerProvider);
  final controller = ref.read(appControllerProvider.notifier);
  final selected = await showModalBottomSheet<String>(
    context: context,
    showDragHandle: true,
    builder: (ctx) => _PickerSheet(
      title: '切换词库',
      items: state.wordbooks
          .map((b) => _PickerItem(id: b.id, title: b.name, selected: b.id == state.wordbookId))
          .toList(),
      createLabel: '新建词库',
      onCreate: () async {
        final name = await showTextPrompt(ctx, title: '新建词库', label: '词库名称', hint: '例如：四级词汇');
        if (name == null) return;
        final book = await controller.createWordBook(name);
        if (ctx.mounted) Navigator.of(ctx).pop(book.id);
      },
    ),
  );
  if (selected != null && selected != state.wordbookId) {
    await controller.selectWordBook(selected);
  }
}

/// 选择范围：整个词库 / 某个单元。
Future<void> pickUnit(BuildContext context, WidgetRef ref) async {
  final state = ref.read(appControllerProvider);
  final controller = ref.read(appControllerProvider.notifier);
  final counts = <String, int>{};
  if (state.wordbookId != null) {
    final db = ref.read(databaseProvider);
    final map = await db.unitWordCounts(state.wordbookId!);
    counts.addAll(map);
  }
  if (!context.mounted) return;

  final selected = await showModalBottomSheet<String?>(
    context: context,
    showDragHandle: true,
    builder: (ctx) => _PickerSheet(
      title: '学习范围',
      items: <_PickerItem>[
        _PickerItem(
          id: '__whole__',
          title: '整个词库',
          subtitle: '共 ${state.entries.length} 词（全词库 ${state.scopeStats.total} 词）',
          selected: state.unitId == null,
          leading: const Icon(Icons.library_books_outlined),
        ),
        ...state.units.map(
          (u) => _PickerItem(
            id: u.id,
            title: u.name,
            subtitle: '${counts[u.id] ?? 0} 词',
            selected: u.id == state.unitId,
          ),
        ),
      ],
      createLabel: '新建单元 / 文件夹',
      onCreate: () async {
        final name = await showTextPrompt(ctx, title: '新建单元 / 文件夹', label: '名称', hint: '例如：单元 1');
        if (name == null) return;
        final unit = await controller.createUnit(name);
        if (ctx.mounted) Navigator.of(ctx).pop(unit.id);
      },
    ),
  );
  if (selected == null) return;
  await controller.selectUnit(selected == '__whole__' ? null : selected);
}

class _PickerItem {
  const _PickerItem({
    required this.id,
    required this.title,
    this.subtitle,
    this.selected = false,
    this.leading,
  });

  final String id;
  final String title;
  final String? subtitle;
  final bool selected;
  final Widget? leading;
}

class _PickerSheet extends StatelessWidget {
  const _PickerSheet({
    required this.title,
    required this.items,
    this.createLabel,
    this.onCreate,
  });

  final String title;
  final List<_PickerItem> items;
  final String? createLabel;
  final Future<void> Function()? onCreate;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.7),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
              child: Text(title, style: Theme.of(context).textTheme.titleLarge),
            ),
            Flexible(
              child: items.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        '还没有内容，先新建一个吧',
                        style: TextStyle(color: scheme.onSurfaceVariant),
                      ),
                    )
                  : ListView.builder(
                      shrinkWrap: true,
                      itemCount: items.length,
                      itemBuilder: (context, i) {
                        final item = items[i];
                        return ListTile(
                          leading: item.leading ??
                              Icon(
                                item.selected ? Icons.radio_button_checked : Icons.radio_button_unchecked,
                                color: item.selected ? scheme.primary : scheme.outline,
                              ),
                          title: Text(item.title),
                          subtitle: item.subtitle == null ? null : Text(item.subtitle!),
                          trailing: item.selected
                              ? Icon(Icons.check, color: scheme.primary)
                              : null,
                          onTap: () => Navigator.of(context).pop(item.id),
                        );
                      },
                    ),
            ),
            const Divider(height: 1),
            if (createLabel != null && onCreate != null)
              ListTile(
                leading: const Icon(Icons.add),
                title: Text(createLabel!),
                onTap: onCreate,
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }
}

/// 顶部范围条（手机 / 平板竖屏用）。
class ScopeBar extends ConsumerWidget {
  const ScopeBar({super.key, this.compact = false});

  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(appControllerProvider);
    final scheme = Theme.of(context).colorScheme;
    final padding = compact ? const EdgeInsets.symmetric(horizontal: 12, vertical: 8) : const EdgeInsets.fromLTRB(16, 8, 16, 8);

    return Padding(
      padding: padding,
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          _Chip(
            icon: Icons.translate,
            label: state.language?.name ?? '语种',
            onTap: () => pickLanguage(context, ref),
          ),
          _Chip(
            icon: Icons.menu_book_outlined,
            label: state.wordbook?.name ?? '词库',
            onTap: () => pickWordBook(context, ref),
          ),
          _Chip(
            icon: Icons.folder_outlined,
            label: state.unit?.name ?? '整个词库',
            highlighted: state.unitId != null,
            onTap: () => pickUnit(context, ref),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: scheme.surfaceContainerHighest.withOpacity(0.5),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              '${state.entries.length} 词',
              style: Theme.of(context).textTheme.labelLarge,
            ),
          ),
        ],
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({
    required this.icon,
    required this.label,
    required this.onTap,
    this.highlighted = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: highlighted ? scheme.primaryContainer : scheme.surfaceContainerHighest.withOpacity(0.5),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 18, color: scheme.onSurfaceVariant),
              const SizedBox(width: 6),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 160),
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelLarge,
                ),
              ),
              const SizedBox(width: 4),
              Icon(Icons.arrow_drop_down, size: 18, color: scheme.onSurfaceVariant),
            ],
          ),
        ),
      ),
    );
  }
}

/// 统计卡片（总词数 / 已学 / 正确率 / 错题）。
class StatsRow extends StatelessWidget {
  const StatsRow({super.key, required this.stats, this.dense = false});

  final ScopeStats stats;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: EdgeInsets.symmetric(horizontal: dense ? 8 : 12, vertical: dense ? 8 : 12),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          _cell(context, '总词数', '${stats.total}'),
          _divider(scheme),
          _cell(context, '已学', '${stats.studied}'),
          _divider(scheme),
          _cell(context, '正确率', stats.accuracyText),
          _divider(scheme),
          _cell(context, '错题', '${stats.wrongBook}', danger: stats.wrongBook > 0),
        ],
      ),
    );
  }

  Widget _divider(ColorScheme scheme) => Container(
        width: 1,
        height: 26,
        color: scheme.outlineVariant.withOpacity(0.5),
      );

  Widget _cell(BuildContext context, String label, String value, {bool danger = false}) {
    final scheme = Theme.of(context).colorScheme;
    return Expanded(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              maxLines: 1,
              softWrap: false,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: danger ? scheme.error : null,
                  ),
            ),
          ),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              label,
              maxLines: 1,
              softWrap: false,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(color: scheme.onSurfaceVariant),
            ),
          ),
        ],
      ),
    );
  }
}
