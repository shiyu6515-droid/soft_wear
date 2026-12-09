import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/app_info.dart';
import '../../core/responsive.dart';
import '../../state/app_controller.dart';
import '../../state/app_state.dart';
import '../widgets/memory_panel.dart';
import '../widgets/pickers.dart';
import '../widgets/side_panel.dart';
import '../widgets/test_panel.dart';
import 'library_screen.dart';
import 'plan_screen.dart';
import 'wrong_book_screen.dart';

/// 主界面：范围选择 + 模式切换 + 卡片 / 测试区 + 操作区。
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(appControllerProvider);
    final layout = LayoutSpec.of(context);

    // 一次性提示
    ref.listen<int>(
      appControllerProvider.select((s) => s.noticeSeq),
      (previous, next) {
        final message = ref.read(appControllerProvider).notice;
        if (message == null || message.isEmpty) return;
        // 放到帧后执行：避免 provider 更新恰好发生在构建期间
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!context.mounted) return;
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(SnackBar(content: Text(message), duration: const Duration(seconds: 2)));
        });
      },
    );

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;
        final leave = await _confirmExit(context);
        if (leave) {
          await SystemNavigator.pop();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          titleSpacing: layout.isPhone ? 16 : 24,
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(AppInfo.appName, style: const TextStyle(fontWeight: FontWeight.w700)),
              Text(
                state.rangeLabel,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
              ),
            ],
          ),
          actions: [
            IconButton(
              tooltip: '错题本',
              icon: const Icon(Icons.error_outline),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const WrongBookScreen()),
              ),
            ),
            IconButton(
              tooltip: '方案管理',
              icon: const Icon(Icons.inventory_2_outlined),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const PlanScreen()),
              ),
            ),
            IconButton(
              tooltip: '词库管理',
              icon: const Icon(Icons.library_books_outlined),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const LibraryScreen()),
              ),
            ),
            const SizedBox(width: 4),
          ],
        ),
        body: state.ready ? _buildBody(context, state, layout) : const _Loading(),
      ),
    );
  }

  Widget _buildBody(BuildContext context, AppState state, LayoutSpec layout) {
    if (layout.useTwoPane) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SidePanel(layout: layout),
          Expanded(child: _MainArea(state: state, layout: layout, showHeader: false)),
        ],
      );
    }

    final main = _MainArea(state: state, layout: layout, showHeader: true);
    return Column(
      children: [
        ScopeBar(compact: layout.isPhone),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: layout.isPhone ? 12 : 20),
          child: StatsRow(stats: state.scopeStats, dense: layout.isPhone),
        ),
        const SizedBox(height: 8),
        Expanded(child: main),
      ],
    );
  }

  Future<bool> _confirmExit(BuildContext context) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('退出应用？'),
        content: const Text('学习进度已自动保存，下次打开会回到当前单词。'),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('继续学习')),
          FilledButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('退出')),
        ],
      ),
    );
    return result ?? false;
  }
}

class _MainArea extends ConsumerWidget {
  const _MainArea({required this.state, required this.layout, required this.showHeader});

  final AppState state;
  final LayoutSpec layout;
  final bool showHeader;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final controller = ref.read(appControllerProvider.notifier);
    final panel = state.mode == StudyMode.memory
        ? MemoryPanel(layout: layout)
        : TestPanel(layout: layout);

    return Column(
      children: [
        if (showHeader)
          Padding(
            padding: EdgeInsets.fromLTRB(layout.isPhone ? 12 : 20, 4, layout.isPhone ? 12 : 20, 8),
            child: Row(
              children: [
                Expanded(
                  child: SegmentedButton<StudyMode>(
                    segments: const [
                      ButtonSegment(value: StudyMode.memory, label: Text('记忆模式'), icon: Icon(Icons.style_outlined)),
                      ButtonSegment(value: StudyMode.test, label: Text('测试模式'), icon: Icon(Icons.edit_outlined)),
                    ],
                    selected: {state.mode},
                    onSelectionChanged: (v) => controller.setMode(v.first),
                    showSelectedIcon: false,
                    style: ButtonStyle(
                      visualDensity: VisualDensity.compact,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                  ),
                ),
              ],
            ),
          ),
        Expanded(child: panel),
      ],
    );
  }
}

class _Loading extends StatelessWidget {
  const _Loading();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CircularProgressIndicator(),
          SizedBox(height: 12),
          Text('正在读取本地词库…'),
        ],
      ),
    );
  }
}
