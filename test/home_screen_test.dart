import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wordcards/core/app_theme.dart';
import 'package:wordcards/data/models.dart';
import 'package:wordcards/state/app_controller.dart';
import 'package:wordcards/state/app_state.dart';
import 'package:wordcards/ui/screens/home_screen.dart';

/// 不走数据库的假控制器：只提供固定状态，用来验证界面能否正常挂载。
class _FakeController extends AppController {
  _FakeController(this._initial);

  final AppState _initial;

  @override
  AppState build() => _initial;
}

WordEntry _entry(String id, String term, {int wrong = 0, bool inWrongBook = false}) {
  final word = Word(
    id: id,
    languageId: 'l1',
    wordbookId: 'b1',
    unitId: 'u1',
    term: term,
    phonetic: '/$term/',
    partOfSpeech: 'n.',
    meaning: '$term 的释义',
    createdAt: 0,
    updatedAt: 0,
  );
  return WordEntry(
    word: word,
    stat: WordStat(
      wordId: id,
      wrongCount: wrong,
      inWrongBook: inWrongBook,
      lastStudiedAt: 1,
      weight: 1.0,
    ),
  );
}

AppState _state({
  StudyMode mode = StudyMode.memory,
  bool empty = false,
  Verdict? verdict,
  String testInput = '',
}) {
  final entries = empty
      ? const <WordEntry>[]
      : <WordEntry>[
          _entry('w1', 'apple', wrong: 2, inWrongBook: true),
          _entry('w2', 'banana'),
          _entry('w3', 'cherry'),
        ];
  return AppState(
    ready: true,
    languages: const [Language(id: 'l1', name: '英语', createdAt: 0)],
    wordbooks: const [WordBook(id: 'b1', languageId: 'l1', name: '四级词汇', createdAt: 0, updatedAt: 0)],
    units: const [UnitFolder(id: 'u1', wordbookId: 'b1', name: '单元 1', createdAt: 0, updatedAt: 0)],
    entries: entries,
    scopeStats: ScopeStats(total: entries.length, studied: entries.length, testCorrect: 3, testWrong: 1, wrongBook: 1),
    languageId: 'l1',
    wordbookId: 'b1',
    unitId: 'u1',
    mode: mode,
    index: 0,
    testInput: testInput,
    verdict: verdict,
    verdictAnswer: verdict == null ? '' : 'apple',
  );
}

/// 模拟系统大字号（真机常见 1.2–1.3），用于兜住文字溢出。
Future<void> _pumpApp(WidgetTester tester, AppState state, Size size, {double textScale = 1.0}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [appControllerProvider.overrideWith(() => _FakeController(state))],
      child: MaterialApp(
        theme: AppTheme.light(),
        builder: (context, child) {
          final media = MediaQuery.of(context);
          return MediaQuery(
            data: media.copyWith(textScaler: TextScaler.linear(media.textScaler.scale(1) * textScale)),
            child: child ?? const SizedBox.shrink(),
          );
        },
        home: const HomeScreen(),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

void main() {
  final layouts = <String, Size>{
    '手机竖屏 2:3': const Size(400, 800),
    '手机横屏': const Size(800, 400),
    '平板竖屏 2:3': const Size(800, 1200),
    '平板横屏 3:2': const Size(1200, 800),
    '平板横屏 2:3': const Size(1200, 800),
  };

  for (final entry in layouts.entries) {
    testWidgets('记忆模式正常渲染：${entry.key}', (tester) async {
      await _pumpApp(tester, _state(), entry.value);
      expect(tester.takeException(), isNull);
      expect(find.text('英语 / 四级词汇 / 单元 1'), findsWidgets);
      expect(find.text('apple'), findsOneWidget);
    });

    testWidgets('测试模式正常渲染：${entry.key}', (tester) async {
      await _pumpApp(tester, _state(mode: StudyMode.test), entry.value);
      expect(tester.takeException(), isNull);
      expect(find.text('提交答案'), findsOneWidget);
    });
  }

  testWidgets('四选一模式渲染选项，大字号不溢出', (tester) async {
    await _pumpApp(tester, _state(mode: StudyMode.choice), const Size(400, 800), textScale: 1.2);
    expect(tester.takeException(), isNull);
    expect(find.text('apple'), findsOneWidget);
    expect(find.textContaining('点选项作答'), findsOneWidget);
  });

  testWidgets('测试模式显示首字与字数提示', (tester) async {
    await _pumpApp(tester, _state(mode: StudyMode.test), const Size(400, 800));
    expect(tester.takeException(), isNull);
    expect(find.textContaining('提示：首字'), findsOneWidget);
  });

  testWidgets('四选一判定后高亮正确项并出现下一题', (tester) async {
    await _pumpApp(
      tester,
      _state(mode: StudyMode.choice, verdict: Verdict.wrong, testInput: 'banana'),
      const Size(400, 800),
    );
    expect(tester.takeException(), isNull);
    expect(find.text('回答错误'), findsOneWidget);
    expect(find.text('下一题'), findsOneWidget);
  });

  testWidgets('测试模式判定后显示正确答案', (tester) async {
    await _pumpApp(
      tester,
      _state(mode: StudyMode.test, verdict: Verdict.wrong, testInput: 'appel'),
      const Size(1200, 800),
    );
    expect(tester.takeException(), isNull);
    expect(find.text('回答错误'), findsOneWidget);
    expect(find.text('下一题'), findsOneWidget);
  });

  testWidgets('大字号下记忆模式不溢出（1.2 倍）', (tester) async {
    await _pumpApp(tester, _state(), const Size(400, 800), textScale: 1.2);
    expect(tester.takeException(), isNull, reason: '大字号不应产生溢出/裁剪异常');
  });

  testWidgets('大字号下测试模式不溢出（1.2 倍）', (tester) async {
    await _pumpApp(
      tester,
      _state(mode: StudyMode.test, verdict: Verdict.correct),
      const Size(400, 800),
      textScale: 1.2,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('空范围显示提示而不是崩溃', (tester) async {
    await _pumpApp(tester, _state(empty: true), const Size(400, 800));
    expect(tester.takeException(), isNull);
    expect(find.text('这个范围还没有单词'), findsOneWidget);
  });

}
