import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

import '../../core/app_info.dart';
import '../../data/app_database.dart';
import '../../logic/file_gateway.dart';
import '../../logic/plan_pack.dart';
import '../../state/app_controller.dart';
import '../../state/notice.dart';
import '../dialogs.dart';

/// 方案管理：一键打包、一键导入还原、自动备份恢复。
class PlanScreen extends ConsumerStatefulWidget {
  const PlanScreen({super.key});

  @override
  ConsumerState<PlanScreen> createState() => _PlanScreenState();
}

class _PlanScreenState extends ConsumerState<PlanScreen> {
  bool _busy = false;
  List<File> _backups = const <File>[];

  @override
  void initState() {
    super.initState();
    _loadBackups();
  }

  Future<void> _loadBackups() async {
    final dir = await FileGateway.documentsDir();
    final files = await BackupStore.listBackups(dir);
    if (!mounted) return;
    setState(() => _backups = files);
  }

  void _toast(String message, {NoticeKind kind = NoticeKind.success}) {
    if (!mounted) return;
    ref.read(noticeProvider.notifier).show(message, kind: kind);
  }

  // ---------------------------------------------------------------------------
  // 导出
  // ---------------------------------------------------------------------------

  Future<void> _export() async {
    final state = ref.read(appControllerProvider);
    if (state.wordbookId == null) {
      _toast('还没有可打包的词库', kind: NoticeKind.error);
      return;
    }
    final choice = await showExportDialog(context, hasUnit: state.unitId != null);
    if (choice == null) return;

    setState(() => _busy = true);
    try {
      final package = await ref.read(appControllerProvider.notifier).exportPlan(choice.scope);
      if (choice.share) {
        await FileGateway.share(
          fileName: package.fileName,
          bytes: package.bytes,
          text: '${AppInfo.appName} 单词方案',
        );
        _toast('已打开分享面板（${package.wordCount} 词）');
      } else {
        final outcome = await FileGateway.save(
          fileName: package.fileName,
          bytes: package.bytes,
          dialogTitle: '保存单词方案',
        );
        switch (outcome) {
          case SaveOutcome.saved:
            _toast('已保存 ${package.fileName}（${package.wordCount} 词）');
            break;
          case SaveOutcome.shared:
            _toast('已打开分享面板');
            break;
          case SaveOutcome.cancelled:
            _toast('已取消', kind: NoticeKind.info);
            break;
        }
      }
    } catch (e) {
      _toast('打包失败：$e', kind: NoticeKind.error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  // ---------------------------------------------------------------------------
  // 导入
  // ---------------------------------------------------------------------------

  Future<void> _import() async {
    PickedFileData? picked;
    try {
      picked = await FileGateway.pick(allowAny: true);
    } catch (e) {
      _toast('打开文件选择器失败：$e', kind: NoticeKind.error);
      return;
    }
    if (picked == null) {
      _toast('没有选择文件', kind: NoticeKind.info);
      return;
    }

    ParsedPlan plan;
    try {
      plan = PlanPacker.parse(picked.bytes);
    } on FormatException catch (e) {
      _toast('文件校验不通过：${e.message}', kind: NoticeKind.error);
      return;
    } catch (e) {
      _toast('无法读取该文件：$e', kind: NoticeKind.error);
      return;
    }
    if (!mounted) return;

    final choice = await showImportDialog(context, plan: plan);
    if (choice == null) return;

    if (choice.mode == ImportMode.replace) {
      final ok = await showConfirm(
        context,
        title: '覆盖还原？',
        message: '当前所有语种、词库、单词、学习进度、错题本与推荐权重都会被文件内容替换。\n'
            '导入前会自动备份当前数据，可以在本页「自动备份」里恢复。',
        confirmText: '确认覆盖',
        destructive: true,
      );
      if (!ok) return;
    }

    setState(() => _busy = true);
    try {
      final backupPath = await ref.read(appControllerProvider.notifier).importPlan(
            plan,
            mode: choice.mode,
            strategy: choice.strategy,
          );
      await _loadBackups();
      _toast('导入完成，错题本与推荐权重已恢复。原数据已备份：${p.basename(backupPath)}');
    } catch (e) {
      _toast('导入失败，已回滚原数据：$e', kind: NoticeKind.error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _restoreBackup(File file) async {
    final ok = await showConfirm(
      context,
      title: '恢复这个备份？',
      message: '将用「${p.basename(file.path)}」覆盖当前数据，恢复前会再自动备份一次当前状态。',
      confirmText: '恢复',
    );
    if (!ok) return;
    setState(() => _busy = true);
    try {
      await ref.read(appControllerProvider.notifier).restoreBackupFile(file.path);
      await _loadBackups();
      _toast('已恢复备份', kind: NoticeKind.success);
    } catch (e) {
      _toast('恢复失败：$e', kind: NoticeKind.error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(appControllerProvider);
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('方案管理')),
      body: Stack(
        children: [
          ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
            children: [
              _sectionTitle(context, '一键打包'),
              _panel(
                context,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '当前范围：${state.rangeLabel}',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '打包文件包含语种、词库、单元、单词、可接受答案、学习进度、测试记录、'
                      '错题本、错误次数、连续答对、最近错误 / 学习时间、推荐权重和当前范围设置。',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: _busy ? null : _export,
                            icon: const Icon(Icons.archive_outlined),
                            label: const Text('打包为 .wcard'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              _sectionTitle(context, '一键导入还原'),
              _panel(
                context,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '通过系统文件选择器选择 .wcard 或方案 JSON，校验格式、版本与校验和后导入。'
                      '支持覆盖还原与合并导入，导入前自动备份，失败自动回滚。',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: FilledButton.tonalIcon(
                            onPressed: _busy ? null : _import,
                            icon: const Icon(Icons.unarchive_outlined),
                            label: const Text('选择文件导入'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              _sectionTitle(context, '自动备份（导入前自动生成，保留最近 ${AppInfo.maxAutoBackups} 份）'),
              if (_backups.isEmpty)
                _panel(
                  context,
                  child: Text(
                    '还没有备份。导入方案时会自动备份当前数据。',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                  ),
                )
              else
                ..._backups.map(
                  (file) => Card(
                    elevation: 0,
                    margin: const EdgeInsets.only(bottom: 8),
                    color: scheme.surfaceContainerLow,
                    child: ListTile(
                      leading: const Icon(Icons.backup_outlined),
                      title: Text(p.basename(file.path), maxLines: 1, overflow: TextOverflow.ellipsis),
                      subtitle: Text(_fileSummary(file)),
                      trailing: TextButton(
                        onPressed: _busy ? null : () => _restoreBackup(file),
                        child: const Text('恢复'),
                      ),
                      onTap: _busy ? null : () => _restoreBackup(file),
                    ),
                  ),
                ),
              const SizedBox(height: 24),
              _sectionTitle(context, '文件格式'),
              _panel(
                context,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '.${AppInfo.wcardExtension} 本质是一个 ZIP：\n'
                      '• manifest.json：format、schemaVersion、appVersion、exportedAt、范围、计数、sha256 校验值\n'
                      '• data.json：languages / wordbooks / units / words / word_stats / '
                      'study_records / test_records / wrong_records\n\n'
                      '也支持单个 JSON 方案文件（包含 schemaVersion、appVersion、exportedAt、tables）。\n'
                      'schemaVersion 高于本应用时会拒绝导入，避免破坏数据。',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(height: 1.6),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (_busy)
            Positioned.fill(
              child: Container(
                color: scheme.surface.withOpacity(0.6),
                child: const Center(child: CircularProgressIndicator()),
              ),
            ),
        ],
      ),
    );
  }

  String _fileSummary(File file) {
    try {
      final stat = file.statSync();
      final size = stat.size;
      final dt = stat.modified;
      String two(int v) => v.toString().padLeft(2, '0');
      return '${dt.year}-${two(dt.month)}-${two(dt.day)} ${two(dt.hour)}:${two(dt.minute)} · ${(size / 1024).toStringAsFixed(1)} KB';
    } catch (_) {
      return '';
    }
  }

  Widget _sectionTitle(BuildContext context, String text) => Padding(
        padding: const EdgeInsets.only(left: 4, bottom: 8),
        child: Text(
          text,
          style: Theme.of(context).textTheme.labelLarge?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
        ),
      );

  Widget _panel(BuildContext context, {required Widget child}) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surfaceContainerLow,
          borderRadius: BorderRadius.circular(18),
        ),
        child: child,
      );
}
