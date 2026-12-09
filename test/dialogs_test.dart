import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wordcards/core/app_theme.dart';
import 'package:wordcards/ui/dialogs.dart';

/// 回归测试：输入对话框关闭时，controller 不能在退场动画期间被释放。
///
/// 旧实现 `await showDialog(...); controller.dispose();` 会在 `Navigator.pop`
/// 后立刻释放 controller，但对话框此时还在播退场动画、键盘收起又会改变
/// MediaQuery 触发重建，于是 TextField 用到已释放的 controller 抛异常，
/// 并连带触发 framework 的 `_dependents.isEmpty` 断言。
void main() {
  late String? result;

  Future<void> pumpHost(WidgetTester tester) async {
    result = null;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: FilledButton(
                onPressed: () async {
                  result = await showTextPrompt(
                    context,
                    title: '新建语种',
                    label: '语种名称',
                  );
                },
                child: const Text('打开对话框'),
              ),
            ),
          ),
        ),
      ),
    );
  }

  testWidgets('保存后关闭，动画期间重建不抛异常', (tester) async {
    await pumpHost(tester);

    await tester.tap(find.text('打开对话框'));
    await tester.pumpAndSettle();
    expect(find.text('新建语种'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField), '日语');
    await tester.tap(find.text('保存'));
    await tester.pump(); // 开始退场动画

    // 模拟键盘收起 / 旋转引起的 MediaQuery 变化，迫使对话框子树重建
    await tester.binding.setSurfaceSize(const Size(360, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull, reason: '关闭对话框不应抛异常');
    expect(result, '日语');
    expect(find.text('新建语种'), findsNothing);
  });

  testWidgets('取消返回 null，同样不抛异常', (tester) async {
    await pumpHost(tester);

    await tester.tap(find.text('打开对话框'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('取消'));
    await tester.pump();
    await tester.binding.setSurfaceSize(const Size(360, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(result, isNull);
  });

  testWidgets('空输入被拦下，不会关闭对话框', (tester) async {
    await pumpHost(tester);

    await tester.tap(find.text('打开对话框'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('不能为空'), findsOneWidget);
    expect(find.text('新建语种'), findsOneWidget);
  });
}
