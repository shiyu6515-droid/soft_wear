import 'package:flutter/material.dart';

import '../data/app_database.dart';
import '../data/models.dart';
import '../logic/plan_pack.dart';

/// 通用二次确认。
Future<bool> showConfirm(
  BuildContext context, {
  required String title,
  required String message,
  String confirmText = '确定',
  String cancelText = '取消',
  bool destructive = false,
}) async {
  final scheme = Theme.of(context).colorScheme;
  final result = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: Text(cancelText)),
        FilledButton(
          style: destructive
              ? FilledButton.styleFrom(backgroundColor: scheme.error, foregroundColor: scheme.onError)
              : null,
          onPressed: () => Navigator.of(ctx).pop(true),
          child: Text(confirmText),
        ),
      ],
    ),
  );
  return result ?? false;
}

/// 单行 / 多行文本输入对话框。
Future<String?> showTextPrompt(
  BuildContext context, {
  required String title,
  String label = '',
  String initial = '',
  String? hint,
  int maxLines = 1,
  String confirmText = '保存',
  bool allowEmpty = false,
}) {
  return showDialog<String>(
    context: context,
    builder: (_) => _TextPromptDialog(
      title: title,
      label: label,
      initial: initial,
      hint: hint,
      maxLines: maxLines,
      confirmText: confirmText,
      allowEmpty: allowEmpty,
    ),
  );
}

/// 输入对话框。
///
/// TextEditingController 必须由 State 持有：`showDialog` 的 Future 在调用
/// `Navigator.pop` 时就完成了，但对话框的退场动画还在跑（键盘收起还会触发
/// MediaQuery 变化并重建对话框）。如果在 await 之后立刻 dispose，动画期间
/// 的 TextField 会用到已释放的 controller，抛
/// "A TextEditingController was used after being disposed"，
/// 并连带触发 framework 的 `_dependents.isEmpty` 断言。
class _TextPromptDialog extends StatefulWidget {
  const _TextPromptDialog({
    required this.title,
    required this.label,
    required this.initial,
    required this.hint,
    required this.maxLines,
    required this.confirmText,
    required this.allowEmpty,
  });

  final String title;
  final String label;
  final String initial;
  final String? hint;
  final int maxLines;
  final String confirmText;
  final bool allowEmpty;

  @override
  State<_TextPromptDialog> createState() => _TextPromptDialogState();
}

class _TextPromptDialogState extends State<_TextPromptDialog> {
  late final TextEditingController _controller = TextEditingController(text: widget.initial);
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    if (_formKey.currentState?.validate() ?? false) {
      Navigator.of(context).pop(_controller.text.trim());
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: Form(
        key: _formKey,
        child: TextFormField(
          controller: _controller,
          autofocus: true,
          maxLines: widget.maxLines,
          textInputAction: widget.maxLines > 1 ? TextInputAction.newline : TextInputAction.done,
          decoration: InputDecoration(labelText: widget.label, hintText: widget.hint),
          validator: (value) {
            if (widget.allowEmpty) return null;
            if (value == null || value.trim().isEmpty) return '不能为空';
            return null;
          },
          onFieldSubmitted: widget.maxLines > 1 ? null : (_) => _submit(),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('取消')),
        FilledButton(onPressed: _submit, child: Text(widget.confirmText)),
      ],
    );
  }
}

/// 单元删除的处理方式。
class UnitDeleteChoice {
  const UnitDeleteChoice({required this.mode, this.targetUnitId});

  final UnitDeleteMode mode;
  final String? targetUnitId;
}

/// 删除单元时的二次确认 + 单词去向选择。
Future<UnitDeleteChoice?> showUnitDeleteDialog(
  BuildContext context, {
  required UnitFolder unit,
  required List<UnitFolder> siblings,
  required int wordCount,
}) async {
  var mode = wordCount == 0 ? UnitDeleteMode.moveToUncategorized : UnitDeleteMode.moveToUncategorized;
  String? targetUnitId = siblings.isEmpty ? null : siblings.first.id;

  return showDialog<UnitDeleteChoice>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) {
        final others = siblings.where((u) => u.id != unit.id).toList();
        return AlertDialog(
          title: const Text('删除单元'),
          content: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('确定删除「${unit.name}」？该单元共有 $wordCount 个单词。'),
                const SizedBox(height: 12),
                if (wordCount > 0) ...[
                  const Text('单元里的单词怎么处理：'),
                  const SizedBox(height: 4),
                  RadioListTile<UnitDeleteMode>(
                    value: UnitDeleteMode.moveToUncategorized,
                    // ignore: deprecated_member_use
                    groupValue: mode,
                    // ignore: deprecated_member_use
                    onChanged: (v) => setState(() => mode = v ?? mode),
                    contentPadding: EdgeInsets.zero,
                    title: const Text('移动到「未分类」'),
                  ),
                  RadioListTile<UnitDeleteMode>(
                    value: UnitDeleteMode.moveToUnit,
                    // ignore: deprecated_member_use
                    groupValue: mode,
                    // ignore: deprecated_member_use
                    onChanged: others.isEmpty ? null : (v) => setState(() => mode = v ?? mode),
                    contentPadding: EdgeInsets.zero,
                    title: const Text('移动到其他单元'),
                    subtitle: others.isEmpty ? const Text('没有其他单元可选') : null,
                  ),
                  if (mode == UnitDeleteMode.moveToUnit && others.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(left: 16, bottom: 8),
                      child: DropdownButtonFormField<String>(
                        value: targetUnitId ?? others.first.id,
                        items: others
                            .map((u) => DropdownMenuItem<String>(value: u.id, child: Text(u.name)))
                            .toList(),
                        onChanged: (v) => setState(() => targetUnitId = v),
                        decoration: const InputDecoration(labelText: '目标单元'),
                      ),
                    ),
                  RadioListTile<UnitDeleteMode>(
                    value: UnitDeleteMode.deleteWords,
                    // ignore: deprecated_member_use
                    groupValue: mode,
                    // ignore: deprecated_member_use
                    onChanged: (v) => setState(() => mode = v ?? mode),
                    contentPadding: EdgeInsets.zero,
                    title: const Text('连同单词一起删除'),
                    subtitle: const Text('删除后无法恢复'),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('取消')),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: Theme.of(ctx).colorScheme.error,
                foregroundColor: Theme.of(ctx).colorScheme.onError,
              ),
              onPressed: () => Navigator.of(ctx).pop(
                UnitDeleteChoice(
                  mode: wordCount == 0 ? UnitDeleteMode.moveToUncategorized : mode,
                  targetUnitId: mode == UnitDeleteMode.moveToUnit ? (targetUnitId ?? others.first.id) : null,
                ),
              ),
              child: const Text('删除'),
            ),
          ],
        );
      },
    ),
  );
}

/// 导出范围选择。
class PlanExportChoice {
  const PlanExportChoice({required this.scope, required this.share});

  final PlanScopeType scope;
  final bool share;
}

Future<PlanExportChoice?> showExportDialog(BuildContext context, {required bool hasUnit}) async {
  var scope = PlanScopeType.full;
  var share = false;
  return showDialog<PlanExportChoice>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) => AlertDialog(
        title: const Text('打包单词方案'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('包含语种、词库、单元、单词、学习进度、测试记录、错题本与推荐权重。'),
            const SizedBox(height: 12),
            RadioListTile<PlanScopeType>(
              value: PlanScopeType.full,
              // ignore: deprecated_member_use
              groupValue: scope,
              // ignore: deprecated_member_use
              onChanged: (v) => setState(() => scope = v ?? scope),
              contentPadding: EdgeInsets.zero,
              title: const Text('完整方案（推荐）'),
            ),
            RadioListTile<PlanScopeType>(
              value: PlanScopeType.wordbook,
              // ignore: deprecated_member_use
              groupValue: scope,
              // ignore: deprecated_member_use
              onChanged: (v) => setState(() => scope = v ?? scope),
              contentPadding: EdgeInsets.zero,
              title: const Text('仅当前词库'),
            ),
            RadioListTile<PlanScopeType>(
              value: PlanScopeType.unit,
              // ignore: deprecated_member_use
              groupValue: scope,
              // ignore: deprecated_member_use
              onChanged: hasUnit ? (v) => setState(() => scope = v ?? scope) : null,
              contentPadding: EdgeInsets.zero,
              title: const Text('仅当前单元'),
              subtitle: hasUnit ? null : const Text('当前范围是「整个词库」'),
            ),
            const Divider(),
            SwitchListTile(
              value: share,
              onChanged: (v) => setState(() => share = v),
              contentPadding: EdgeInsets.zero,
              title: const Text('保存后分享'),
              subtitle: const Text('关闭时使用系统「另存为」，默认保存到下载目录'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('取消')),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(PlanExportChoice(scope: scope, share: share)),
            child: const Text('开始打包'),
          ),
        ],
      ),
    ),
  );
}

/// 导入方式选择。
class PlanImportChoice {
  const PlanImportChoice({required this.mode, required this.strategy});

  final ImportMode mode;
  final ConflictStrategy strategy;
}

Future<PlanImportChoice?> showImportDialog(
  BuildContext context, {
  required ParsedPlan plan,
}) async {
  var replace = plan.scope == PlanScopeType.full;
  var strategy = ConflictStrategy.newer;

  return showDialog<PlanImportChoice>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) => AlertDialog(
        title: const Text('导入方案'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('文件范围：${plan.scopeLabel}'),
              Text('词库 ${plan.bookCount} 个 · 单元 ${plan.unitCount} 个 · 单词 ${plan.wordCount} 个'),
              Text('含学习状态 ${plan.statCount} 条 · 错题记录 ${plan.wrongCount} 条'),
              Text('导出于 ${plan.exportedAt}（应用 ${plan.appVersion}）'),
              const Divider(height: 24),
              RadioListTile<bool>(
                value: true,
                // ignore: deprecated_member_use
                groupValue: replace,
                // ignore: deprecated_member_use
                onChanged: (v) => setState(() => replace = v ?? true),
                contentPadding: EdgeInsets.zero,
                title: const Text('覆盖还原'),
                subtitle: const Text('清空当前方案后恢复导入数据，会先自动备份'),
              ),
              RadioListTile<bool>(
                value: false,
                // ignore: deprecated_member_use
                groupValue: replace,
                // ignore: deprecated_member_use
                onChanged: (v) => setState(() => replace = v ?? false),
                contentPadding: EdgeInsets.zero,
                title: const Text('合并导入'),
                subtitle: const Text('按稳定 ID 去重合并，已有词条按规则保留一条'),
              ),
              if (!replace) ...[
                const SizedBox(height: 8),
                const Text('冲突时保留：'),
                RadioListTile<ConflictStrategy>(
                  value: ConflictStrategy.newer,
                  // ignore: deprecated_member_use
                  groupValue: strategy,
                  // ignore: deprecated_member_use
                  onChanged: (v) => setState(() => strategy = v ?? strategy),
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  title: const Text('学习状态较新的一条（推荐）'),
                ),
                RadioListTile<ConflictStrategy>(
                  value: ConflictStrategy.local,
                  // ignore: deprecated_member_use
                  groupValue: strategy,
                  // ignore: deprecated_member_use
                  onChanged: (v) => setState(() => strategy = v ?? strategy),
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  title: const Text('保留本地'),
                ),
                RadioListTile<ConflictStrategy>(
                  value: ConflictStrategy.remote,
                  // ignore: deprecated_member_use
                  groupValue: strategy,
                  // ignore: deprecated_member_use
                  onChanged: (v) => setState(() => strategy = v ?? strategy),
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  title: const Text('使用导入'),
                ),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('取消')),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(
              PlanImportChoice(
                mode: replace ? ImportMode.replace : ImportMode.merge,
                strategy: strategy,
              ),
            ),
            child: Text(replace ? '覆盖还原' : '合并导入'),
          ),
        ],
      ),
    ),
  );
}
