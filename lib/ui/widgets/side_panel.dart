import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/responsive.dart';
import '../../state/app_controller.dart';
import '../../state/app_state.dart';
import '../screens/library_screen.dart';
import '../screens/plan_screen.dart';
import '../screens/wrong_book_screen.dart';
import 'pickers.dart';

/// 平板横屏左侧控制区：范围选择 + 统计 + 操作入口。
class SidePanel extends ConsumerWidget {
  const SidePanel({super.key, required this.layout});

  final LayoutSpec layout;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(appControllerProvider);
    final scheme = Theme.of(context).colorScheme;

    return Container(
      width: layout.sidePanelWidth,
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        border: Border(right: BorderSide(color: scheme.outlineVariant.withOpacity(0.4))),
      ),
      child: SafeArea(
        right: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('当前范围', style: Theme.of(context).textTheme.labelLarge?.copyWith(color: scheme.onSurfaceVariant)),
              const SizedBox(height: 8),
              Text(
                state.rangeLabel,
                style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700, height: 1.3),
              ),
              const SizedBox(height: 16),
              _PanelTile(
                icon: Icons.translate,
                label: '语种',
                value: state.language?.name ?? '未选择',
                onTap: () => pickLanguage(context, ref),
              ),
              const SizedBox(height: 8),
              _PanelTile(
                icon: Icons.menu_book_outlined,
                label: '词库',
                value: state.wordbook?.name ?? '未选择',
                onTap: () => pickWordBook(context, ref),
              ),
              const SizedBox(height: 8),
              _PanelTile(
                icon: Icons.folder_outlined,
                label: '单元 / 范围',
                value: state.unit?.name ?? '整个词库',
                onTap: () => pickUnit(context, ref),
              ),
              const SizedBox(height: 16),
              StatsRow(stats: state.scopeStats),
              const SizedBox(height: 16),
              SegmentedButton<StudyMode>(
                segments: const [
                  ButtonSegment(value: StudyMode.memory, label: Text('记忆')),
                  ButtonSegment(value: StudyMode.test, label: Text('测试')),
                  ButtonSegment(value: StudyMode.choice, label: Text('四选一')),
                ],
                selected: {state.mode},
                onSelectionChanged: (v) => ref.read(appControllerProvider.notifier).setMode(v.first),
                showSelectedIcon: false,
              ),
              const SizedBox(height: 20),
              const Divider(),
              const SizedBox(height: 8),
              _ActionTile(
                icon: Icons.error_outline,
                title: '错题本',
                subtitle: '${state.scopeStats.wrongBook} 个待加强',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(builder: (_) => const WrongBookScreen()),
                ),
              ),
              _ActionTile(
                icon: Icons.inventory_2_outlined,
                title: '方案管理',
                subtitle: '打包、导入还原、自动备份',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(builder: (_) => const PlanScreen()),
                ),
              ),
              _ActionTile(
                icon: Icons.library_books_outlined,
                title: '词库管理',
                subtitle: '语种 / 词库 / 单元 / 单词',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(builder: (_) => const LibraryScreen()),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PanelTile extends StatelessWidget {
  const _PanelTile({
    required this.icon,
    required this.label,
    required this.value,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.surface,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Icon(icon, size: 20, color: scheme.primary),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label, style: Theme.of(context).textTheme.labelSmall?.copyWith(color: scheme.onSurfaceVariant)),
                    Text(
                      value,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right, color: scheme.onSurfaceVariant),
            ],
          ),
        ),
      ),
    );
  }
}

class _ActionTile extends StatelessWidget {
  const _ActionTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(icon),
      title: Text(title),
      subtitle: Text(subtitle),
      trailing: const Icon(Icons.chevron_right),
      onTap: onTap,
    );
  }
}
