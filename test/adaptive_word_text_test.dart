import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wordcards/ui/widgets/adaptive_word_text.dart';

/// 单词：单行自适应；短语：整词换行，词内不裂。
void main() {
  const style = TextStyle(fontWeight: FontWeight.w700, height: 1.15);

  group('短语识别', () {
    test('单个单词不是短语', () {
      expect(AdaptiveWordText.isPhrase('apple'), isFalse);
      expect(AdaptiveWordText.isPhrase('   dictionary  '), isFalse);
    });

    test('含空格即短语，多个空格也算一个分隔', () {
      expect(AdaptiveWordText.isPhrase('give up'), isTrue);
      expect(AdaptiveWordText.isPhrase('  give    up  '), isTrue);
      expect(AdaptiveWordText.words('  give    up  '), ['give', 'up']);
    });
  });

  group('字号自适应', () {
    test('长单词在窄宽度里会缩小，且确实放得下', () {
      // 注意：flutter_test 默认字体是 Ahem，每字符宽度 == 字号，
      // 20 个字符至少需要 20 × 字号 的宽度。
      const word = 'internationalization';
      const limit = 320.0;
      final size = AdaptiveWordText.fitFontSize(
        value: word,
        maxWidth: limit,
        maxHeight: 120,
        maxFontSize: 72,
        minFontSize: 12,
        baseStyle: style,
        maxLines: 1,
      );
      expect(size, lessThan(72));
      final width = AdaptiveWordText.measure(word, style.copyWith(fontSize: size), TextScaler.noScaling);
      expect(width, lessThanOrEqualTo(limit));
    });

    test('短单词保持大字号', () {
      final size = AdaptiveWordText.fitFontSize(
        value: 'cat',
        maxWidth: 260,
        maxHeight: 160,
        maxFontSize: 60,
        minFontSize: 12,
        baseStyle: style,
        maxLines: 1,
      );
      expect(size, 60);
    });

    test('短语高度不足时会缩小以减少行数', () {
      const phrase = 'take it easy and enjoy the moment';
      final tall = AdaptiveWordText.fitFontSize(
        value: phrase,
        maxWidth: 260,
        maxHeight: 400,
        maxFontSize: 44,
        minFontSize: 10,
        baseStyle: style,
      );
      final short = AdaptiveWordText.fitFontSize(
        value: phrase,
        maxWidth: 260,
        maxHeight: 90,
        maxFontSize: 44,
        minFontSize: 10,
        baseStyle: style,
      );
      expect(short, lessThanOrEqualTo(tall));
    });
  });

  group('整词换行', () {
    test('分行后单词完整、顺序不变、每行不超宽', () {
      const phrase = 'take it easy and enjoy the moment';
      final words = AdaptiveWordText.words(phrase);
      final size = AdaptiveWordText.fitFontSize(
        value: phrase,
        maxWidth: 150,
        maxHeight: 200,
        maxFontSize: 36,
        minFontSize: 10,
        baseStyle: style,
      );
      final lines = AdaptiveWordText.groupIntoLines(
        words: words,
        maxWidth: 150,
        fontSize: size,
        baseStyle: style,
      );

      // 所有单词都出现且只出现一次，顺序一致
      expect(lines.expand((l) => l).toList(), words);
      expect(lines.length, greaterThan(1), reason: '窄宽度下应当换行');

      // 每行（含词间距）都不超过可用宽度
      for (final line in lines) {
        var width = 0.0;
        for (var i = 0; i < line.length; i++) {
          width += AdaptiveWordText.measure(line[i], style.copyWith(fontSize: size), TextScaler.noScaling);
          if (i != line.length - 1) width += size * 0.28;
        }
        expect(width, lessThanOrEqualTo(150 + 0.5));
      }
    });

    test('单个词不会因为整行放不下而被拆开', () {
      const phrase = 'extraordinarily good';
      final lines = AdaptiveWordText.groupIntoLines(
        words: AdaptiveWordText.words(phrase),
        maxWidth: 120,
        fontSize: 28,
        baseStyle: style,
      );
      // 词粒度分组：每行要么是一个完整单词，要么是若干完整单词
      for (final line in lines) {
        for (final word in line) {
          expect(AdaptiveWordText.words(phrase).contains(word), isTrue);
        }
      }
      expect(lines.expand((l) => l).toList(), ['extraordinarily', 'good']);
    });
  });

  group('渲染', () {
    testWidgets('长单词单行显示且不溢出', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 200,
                height: 120,
                child: AdaptiveWordText(
                  text: 'characteristically',
                  maxWidth: 200,
                  maxHeight: 120,
                  maxFontSize: 72,
                  minFontSize: 10,
                ),
              ),
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      final textWidget = tester.widget<Text>(find.text('characteristically'));
      expect(textWidget.maxLines, 1);
      expect(textWidget.softWrap, isFalse);
      final fitted = find.descendant(
        of: find.byType(AdaptiveWordText),
        matching: find.byType(FittedBox),
      );
      expect(tester.getSize(fitted).width, lessThanOrEqualTo(200));
    });

    testWidgets('短语按词渲染，词内不裂', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 150,
                height: 200,
                child: AdaptiveWordText(
                  text: 'give up on yourself',
                  maxWidth: 150,
                  maxHeight: 200,
                  maxFontSize: 36,
                  minFontSize: 10,
                ),
              ),
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      for (final word in ['give', 'up', 'on', 'yourself']) {
        expect(find.text(word), findsOneWidget, reason: '每个词应作为整体渲染');
      }
      // 不存在被拆开的半截词
      expect(find.text('giv'), findsNothing);
      expect(find.text('your'), findsNothing);
    });

    testWidgets('中文没有空格，按单词单行处理', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 160,
                height: 90,
                child: AdaptiveWordText(
                  text: '背单词',
                  maxWidth: 160,
                  maxHeight: 90,
                  maxFontSize: 48,
                ),
              ),
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      final textWidget = tester.widget<Text>(find.text('背单词'));
      expect(textWidget.maxLines, 1);
    });
  });
}
