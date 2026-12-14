import 'package:flutter/material.dart';

import '../../core/app_theme.dart';
import '../../state/app_state.dart';

/// 测试 / 选择题共用的题干卡：分类 + 进度 + 释义。
class QuestionCard extends StatelessWidget {
  const QuestionCard({
    super.key,
    required this.state,
    this.prompt = '根据释义写出单词',
  });

  final AppState state;
  final String prompt;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final word = state.currentWord!;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [scheme.primaryContainer, scheme.surfaceContainerHigh],
        ),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (word.partOfSpeech.isNotEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: scheme.secondaryContainer,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 140),
                    child: Text(
                      word.partOfSpeech,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: scheme.onSecondaryContainer, fontWeight: FontWeight.w600),
                    ),
                  ),
                ),
              const Spacer(),
              Flexible(
                child: Text(
                  '${state.progressLabel} · ${state.scopeShortLabel}',
                  textAlign: TextAlign.right,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(color: scheme.onSurfaceVariant),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          SelectableText(
            word.meaning.isEmpty ? '（这条单词没有释义）' : word.meaning,
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  height: 1.4,
                  fontWeight: FontWeight.w600,
                  color: scheme.onPrimaryContainer,
                ),
          ),
          const SizedBox(height: 10),
          Text(
            prompt,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

/// 测试 / 重测共用的判定结果卡。
class VerdictCard extends StatelessWidget {
  const VerdictCard({super.key, required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    final correct = state.verdict == Verdict.correct;
    // 正确=绿，错误=橙红（固定语义色，不随主题种子色漂移）
    final bg = correct ? SemanticColors.successBg(context) : SemanticColors.warningBg(context);
    final fg = correct ? SemanticColors.successFg(context) : SemanticColors.warningFg(context);
    final word = state.currentWord!;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(16)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(correct ? Icons.check_circle : Icons.cancel, color: fg),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  correct ? '回答正确' : '回答错误',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(color: fg, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 4),
                Text(
                  '正确答案：${state.verdictAnswer.isEmpty ? word.term : state.verdictAnswer}',
                  style: TextStyle(color: fg),
                ),
                if (!correct) ...[
                  const SizedBox(height: 2),
                  Text(
                    '你的答案：${state.testInput.trim().isEmpty ? '（空）' : state.testInput.trim()}',
                    style: TextStyle(color: fg, fontSize: 13),
                  ),
                  const SizedBox(height: 2),
                  Text('已记入错题本，连续答对 3 次会自动移出', style: TextStyle(color: fg, fontSize: 12)),
                ],
                if (correct && word.answers.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      '其他可接受答案：${word.answers.join(' / ')}',
                      style: TextStyle(color: fg, fontSize: 12),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
