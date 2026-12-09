import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/app_theme.dart';
import '../../core/responsive.dart';
import '../../state/app_controller.dart';
import '../../state/app_state.dart';
import 'memory_panel.dart';

/// 测试模式：显示词性 + 释义，输入单词后判定。
class TestPanel extends ConsumerStatefulWidget {
  const TestPanel({super.key, required this.layout});

  final LayoutSpec layout;

  @override
  ConsumerState<TestPanel> createState() => _TestPanelState();
}

class _TestPanelState extends ConsumerState<TestPanel> {
  late final TextEditingController _input;
  final FocusNode _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _input = TextEditingController(text: ref.read(appControllerProvider).testInput);
  }

  @override
  void dispose() {
    _input.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(appControllerProvider);
    final controller = ref.read(appControllerProvider.notifier);

    // 切题时清空输入框；旋转 / 切后台不会触发（index 不变）。
    ref.listen<AppState>(appControllerProvider, (previous, next) {
      if (previous == null) return;
      if (next.index != previous.index) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          _input.text = next.testInput;
          _focus.unfocus();
        });
      }
    });

    final entry = state.currentEntry;
    if (entry == null) {
      return const EmptyScopeHint();
    }

    final judged = state.verdict != null;
    final wideInput = widget.layout.isTablet;

    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              widget.layout.isPhone ? 16 : 24,
              12,
              widget.layout.isPhone ? 16 : 24,
              16,
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: widget.layout.isWide ? 900 : 720),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _QuestionCard(state: state),
                    const SizedBox(height: 16),
                    if (judged) ...[
                      _VerdictCard(state: state),
                      const SizedBox(height: 16),
                    ],
                    TextField(
                      controller: _input,
                      focusNode: _focus,
                      enabled: !judged,
                      textInputAction: TextInputAction.done,
                      autocorrect: false,
                      enableSuggestions: false,
                      inputFormatters: [FilteringTextInputFormatter.singleLineFormatter],
                      style: TextStyle(fontSize: wideInput ? 22 : 20, letterSpacing: 0.5),
                      decoration: const InputDecoration(
                        labelText: '输入单词',
                        hintText: '忽略大小写与首尾空格',
                        prefixIcon: Icon(Icons.keyboard_outlined),
                      ),
                      onChanged: controller.setTestInput,
                      onSubmitted: (_) {
                        if (!judged) controller.submitTest();
                      },
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        TextButton.icon(
                          onPressed: controller.toggleRevealAnswer,
                          icon: const Icon(Icons.visibility_outlined, size: 18),
                          label: Text(state.showAnswerOnly ? '隐藏答案' : '看答案'),
                        ),
                        const Spacer(),
                        Flexible(
                          child: Text(
                            '可接受答案 ${entry.word.acceptedAnswers.length} 个',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                                ),
                          ),
                        ),
                      ],
                    ),
                    if (state.showAnswerOnly) ...[
                      const SizedBox(height: 8),
                      _AnswerPeek(state: state),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
        _SubmitBar(
          judged: judged,
          busy: state.busy,
          onSubmit: () {
            if (judged) {
              controller.next();
            } else {
              controller.submitTest();
            }
          },
        ),
      ],
    );
  }
}

class _QuestionCard extends StatelessWidget {
  const _QuestionCard({required this.state});

  final AppState state;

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
                  child: Text(
                    word.partOfSpeech,
                    style: TextStyle(color: scheme.onSecondaryContainer, fontWeight: FontWeight.w600),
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
            '根据释义写出单词',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

class _AnswerPeek extends StatelessWidget {
  const _AnswerPeek({required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    final word = state.currentWord!;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest.withOpacity(0.5),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('答案：${word.term}', style: Theme.of(context).textTheme.titleMedium),
          if (word.phonetic.isNotEmpty)
            Text(word.phonetic, style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: 4),
          Text(
            '只是偷看，不计入统计',
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
          ),
        ],
      ),
    );
  }
}

class _VerdictCard extends StatelessWidget {
  const _VerdictCard({required this.state});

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

class _SubmitBar extends StatelessWidget {
  const _SubmitBar({
    required this.judged,
    required this.busy,
    required this.onSubmit,
  });

  final bool judged;
  final bool busy;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      decoration: BoxDecoration(
        color: scheme.surface,
        border: Border(top: BorderSide(color: scheme.outlineVariant.withOpacity(0.4))),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
          child: Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: busy ? null : onSubmit,
                  icon: Icon(judged ? Icons.arrow_forward : Icons.check),
                  label: Text(judged ? '下一题' : '提交答案'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
