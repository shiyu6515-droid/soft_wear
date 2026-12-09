import 'dart:math' as math;

import 'package:flutter/material.dart';

/// 卡片文字排版：单词单行自适应，短语整词换行。
///
/// 规则：
/// - 不含空格的「单词」：始终单行，字号自动缩小到宽度内；
/// - 含空格的「短语」：允许换行，但**只在空格处换行**，同一个词的字符不会被拆到两行；
/// - 字号在 [minFontSize] 与 [maxFontSize] 之间按 1pt 步进搜索，同时受可用宽高约束。
class AdaptiveWordText extends StatelessWidget {
  const AdaptiveWordText({
    super.key,
    required this.text,
    required this.maxWidth,
    required this.maxHeight,
    required this.maxFontSize,
    this.minFontSize = 14,
    this.style,
    this.maxLines = 3,
    this.textAlign = TextAlign.center,
  });

  final String text;
  final double maxWidth;
  final double maxHeight;
  final double maxFontSize;
  final double minFontSize;
  final TextStyle? style;

  /// 短语最多占几行（单词恒为 1 行）。
  final int maxLines;
  final TextAlign textAlign;

  static bool isPhrase(String value) => words(value).length > 1;

  static List<String> words(String value) =>
      value.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();

  /// 贪心按词分组：每行只放完整单词，返回每行包含哪些词。
  /// 单独暴露出来便于单测（保证「同词同行」）。
  static List<List<String>> groupIntoLines({
    required List<String> words,
    required double maxWidth,
    required double fontSize,
    required TextStyle baseStyle,
    TextScaler textScaler = TextScaler.noScaling,
    double spacingRatio = 0.28,
  }) {
    final spacing = fontSize * spacingRatio;
    final lines = <List<String>>[];
    var current = <String>[];
    var currentWidth = 0.0;

    for (final word in words) {
      final width = measure(word, baseStyle.copyWith(fontSize: fontSize), textScaler);
      final extra = current.isEmpty ? width : width + spacing;
      if (current.isNotEmpty && currentWidth + extra > maxWidth) {
        lines.add(current);
        current = <String>[word];
        currentWidth = width;
      } else {
        current.add(word);
        currentWidth += extra;
      }
    }
    if (current.isNotEmpty) lines.add(current);
    return lines;
  }

  static double measure(String text, TextStyle style, TextScaler scaler) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
      textScaler: scaler,
      maxLines: 1,
    )..layout();
    final width = painter.width;
    painter.dispose();
    return width;
  }

  /// 选一个能放下的最大字号。
  static double fitFontSize({
    required String value,
    required double maxWidth,
    required double maxHeight,
    required double maxFontSize,
    required double minFontSize,
    required TextStyle baseStyle,
    int maxLines = 3,
    TextScaler textScaler = TextScaler.noScaling,
  }) {
    final phrase = isPhrase(value);
    final parts = words(value);
    if (parts.isEmpty) return maxFontSize;

    final boundedWidth = math.max(24.0, maxWidth);
    final boundedHeight = math.max(24.0, maxHeight);
    final upper = math.max(minFontSize, maxFontSize);

    for (var size = upper; size >= minFontSize; size -= 1) {
      final lineHeight = size * (baseStyle.height ?? 1.2) * textScaler.scale(1);
      final allowedLines = phrase
          ? math.max(1, math.min(maxLines, (boundedHeight / lineHeight).floor())).toInt()
          : 1;

      // 任何一个词都必须能单独放进一行
      var widest = 0.0;
      for (final w in parts) {
        widest = math.max(widest, measure(w, baseStyle.copyWith(fontSize: size), textScaler));
      }
      if (widest > boundedWidth) continue;

      if (!phrase) {
        final whole = measure(value.trim(), baseStyle.copyWith(fontSize: size), textScaler);
        if (whole <= boundedWidth && lineHeight <= boundedHeight) return size;
        continue;
      }

      final lines = groupIntoLines(
        words: parts,
        maxWidth: boundedWidth,
        fontSize: size,
        baseStyle: baseStyle,
        textScaler: textScaler,
      );
      if (lines.length <= allowedLines) return size;
    }
    return minFontSize;
  }

  @override
  Widget build(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    final baseStyle = (style ?? DefaultTextStyle.of(context).style).copyWith(
      fontWeight: style?.fontWeight ?? FontWeight.w700,
      height: style?.height ?? 1.15,
    );
    final phrase = isPhrase(text);
    final size = fitFontSize(
      value: text,
      maxWidth: maxWidth,
      maxHeight: maxHeight,
      maxFontSize: maxFontSize,
      minFontSize: minFontSize,
      baseStyle: baseStyle,
      maxLines: phrase ? maxLines : 1,
      textScaler: scaler,
    );
    final textStyle = baseStyle.copyWith(fontSize: size);

    if (!phrase) {
      return SizedBox(
        width: maxWidth,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            text.trim(),
            maxLines: 1,
            softWrap: false,
            textAlign: textAlign,
            style: textStyle,
          ),
        ),
      );
    }

    final parts = words(text);
    final lines = groupIntoLines(
      words: parts,
      maxWidth: maxWidth,
      fontSize: size,
      baseStyle: baseStyle,
      textScaler: scaler,
    );

    return SizedBox(
      width: maxWidth,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final line in lines)
            Padding(
              padding: EdgeInsets.only(top: size * 0.06),
              child: Wrap(
                alignment: WrapAlignment.center,
                spacing: size * 0.28,
                children: [
                  // 每个词一个 Text：词内永远不换行
                  for (final word in line)
                    Text(
                      word,
                      maxLines: 1,
                      softWrap: false,
                      style: textStyle,
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
