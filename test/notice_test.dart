import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wordcards/core/app_theme.dart';
import 'package:wordcards/state/notice.dart';
import 'package:wordcards/ui/widgets/notice_host.dart';

/// 验证提示浮层：位置在底部操作区上方、颜色承载语义、自动消失。
void main() {
  Future<ProviderContainer> pumpHost(WidgetTester tester) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: AppTheme.light(),
          home: Scaffold(
            body: Stack(
              fit: StackFit.expand,
              children: [
                const Center(child: Text('页面内容')),
                const Positioned(
                  top: 8,
                  left: 12,
                  right: 12,
                  child: NoticeHost(),
                ),
              ],
            ),
            // 模拟记忆模式底部按钮：
            bottomNavigationBar: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              child: Row(
                children: [
                  Expanded(
                    child: FilledButton(onPressed: () {}, child: const Text('认识')),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    return container;
  }

  testWidgets('提示显示在「认识」按钮上方，且自动消失', (tester) async {
    final container = await pumpHost(tester);

    container.read(noticeProvider.notifier).show('已记录：认识', kind: NoticeKind.success);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('已记录：认识'), findsOneWidget);

    final bannerBottom = tester.getBottomLeft(find.text('已记录：认识')).dy;
    final buttonTop = tester.getTopLeft(find.text('认识')).dy;
    expect(bannerBottom, lessThan(buttonTop), reason: '提示不能压住底部按钮');

    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    expect(find.text('已记录：认识'), findsNothing);
  });

  testWidgets('成功用绿色，失败用橙红色', (tester) async {
    final container = await pumpHost(tester);
    final context = tester.element(find.text('页面内容'));

    container.read(noticeProvider.notifier).show('导入成功', kind: NoticeKind.success);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    Color bannerColor() => tester
        .widget<Material>(
          find.ancestor(of: find.text('导入成功'), matching: find.byType(Material)).first,
        )
        .color!;
    expect(bannerColor(), SemanticColors.successBg(context));

    container.read(noticeProvider.notifier).show('导入失败', kind: NoticeKind.error);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('导入失败'), findsOneWidget);
    expect(
      tester
          .widget<Material>(
            find.ancestor(of: find.text('导入失败'), matching: find.byType(Material)).first,
          )
          .color,
      SemanticColors.warningBg(context),
    );

    // 让自动消失的定时器跑完，否则测试结束时会报 timersPending
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
  });

  testWidgets('空提示不显示', (tester) async {
    final container = await pumpHost(tester);
    container.read(noticeProvider.notifier).show('   ');
    await tester.pump();
    expect(find.byType(Material), findsWidgets);
    expect(find.text('   '), findsNothing);
  });
}
