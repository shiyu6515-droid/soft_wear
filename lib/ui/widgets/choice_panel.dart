import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/app_theme.dart';
import '../../core/responsive.dart';
import '../../logic/choice_options.dart';
import '../../state/app_controller.dart';
import '../../state/app_state.dart';
import 'memory_panel.dart';
import 'question_widgets.dart';

/// 四选一：给出释义，从当前范围的 4 个选项里选单词（术语 / 缩写友好）。
class ChoicePanel extends ConsumerWidget {
  const ChoicePanel({super.key, required this.layout});

  final LayoutSpec layout;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(appControllerProvider);
    final controller = ref.read(appControllerProvider.notifier);
    final entry = state.currentEntry;
    if (entry == null) {
      return const EmptyScopeHint();
    }
    final judged = state.verdict != null;
    final options = ChoiceOptions.build(state.entries, entry.word);
    final selected = state.testInput;

    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(layout.isPhone ? 16 : 24, 12, layout.isPhone ? 16 : 24, 16),
            child: Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: layout.isWide ? 900 : 720),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    QuestionCard(state: state, prompt: '选择正确的单词'),
                    const SizedBox(height: 14),
                    if (judged) ...[
                      VerdictCard(state: state),
                      const SizedBox(height: 14),
                    ],
                    for (final option in options)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: _ChoiceTile(
                          text: option,
                          judged: judged,
                          isCorrect: option == entry.word.term,
                          isSelected: option == selected,
                          onTap: () => controller.submitChoice(option),
                        ),
                      ),
                    if (options.length == 1)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(
                          '当前范围只有 1 个词，选项不够 4 个；扩大范围后会出现更多选项。',
                          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                color: Theme.of(context).colorScheme.onSurfaceVariant,
                              ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
        Container(
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface,
            border: Border(
              top: BorderSide(color: Theme.of(context).colorScheme.outlineVariant.withOpacity(0.4)),
            ),
          ),
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
              child: Row(
                children: [
                  Expanded(
                    child: judged
                        ? FilledButton.icon(
                            onPressed: state.busy ? null : controller.next,
                            icon: const Icon(Icons.arrow_forward),
                            label: const Text('下一题'),
                          )
                        : Text(
                            '点选项作答（只从当前范围的词里出选项）',
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.labelMedium?.copyWith(
                                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                                ),
                          ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _ChoiceTile extends StatelessWidget {
  const _ChoiceTile({
    required this.text,
    required this.judged,
    required this.isCorrect,
    required this.isSelected,
    required this.onTap,
  });

  final String text;
  final bool judged;
  final bool isCorrect;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    Color bg;
    Color fg;
    if (judged && isCorrect) {
      bg = SemanticColors.successBg(context);
      fg = SemanticColors.successFg(context);
    } else if (judged && isSelected) {
      bg = SemanticColors.warningBg(context);
      fg = SemanticColors.warningFg(context);
    } else {
      bg = scheme.surfaceContainerLow;
      fg = scheme.onSurface;
    }

    final IconData icon;
    if (judged && isCorrect) {
      icon = Icons.check_circle;
    } else if (judged && isSelected) {
      icon = Icons.cancel;
    } else {
      icon = Icons.radio_button_unchecked;
    }

    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: judged ? null : onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: kMinTouchTarget + 12),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: judged && (isCorrect || isSelected) ? fg.withOpacity(0.45) : Colors.transparent),
          ),
          child: Row(
            children: [
              Icon(icon, color: judged ? fg : scheme.outline, size: 22),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  text,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: fg),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
