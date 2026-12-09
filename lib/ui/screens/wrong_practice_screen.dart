import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/app_theme.dart';
import '../../data/app_database.dart';
import '../../data/models.dart';
import '../../state/notice.dart';

/// 只测错题：按顺序过一遍选中的错题，答对 3 次会自动移出错题本。
class WrongPracticeScreen extends ConsumerStatefulWidget {
  const WrongPracticeScreen({super.key, required this.entries});

  final List<WrongEntry> entries;

  @override
  ConsumerState<WrongPracticeScreen> createState() => _WrongPracticeScreenState();
}

class _WrongPracticeScreenState extends ConsumerState<WrongPracticeScreen> {
  late final TextEditingController _input = TextEditingController();
  final FocusNode _focus = FocusNode();
  int _index = 0;
  bool? _correct;
  String _answer = '';
  bool _saving = false;

  @override
  void dispose() {
    _input.dispose();
    _focus.dispose();
    super.dispose();
  }

  WrongEntry get _current => widget.entries[_index];

  Future<void> _submit() async {
    if (_saving) return;
    final text = _input.text;
    if (text.trim().isEmpty) {
      ref.read(noticeProvider.notifier).show('先输入答案', kind: NoticeKind.error);
      return;
    }
    setState(() => _saving = true);
    final correct = _current.word.accepts(text);
    await AppDatabase.instance.recordTest(word: _current.word, input: text, correct: correct);
    if (!mounted) return;
    setState(() {
      _correct = correct;
      _answer = _current.word.term;
      _saving = false;
    });
    _focus.unfocus();
  }

  void _next() {
    if (_index + 1 >= widget.entries.length) {
      Navigator.of(context).pop();
      return;
    }
    setState(() {
      _index += 1;
      _correct = null;
      _answer = '';
      _input.clear();
    });
    _focus.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final word = _current.word;
    final judged = _correct != null;

    return Scaffold(
      appBar: AppBar(
        title: Text('错题重测 ${_index + 1}/${widget.entries.length}'),
      ),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 720),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: scheme.surfaceContainerLow,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (word.partOfSpeech.isNotEmpty)
                              Text(
                                word.partOfSpeech,
                                style: TextStyle(color: scheme.primary, fontWeight: FontWeight.w600),
                              ),
                            const SizedBox(height: 8),
                            Text(
                              word.meaning,
                              style: Theme.of(context).textTheme.headlineSmall?.copyWith(height: 1.4),
                            ),
                            const SizedBox(height: 10),
                            Text(
                              '错误 ${_current.stat.wrongCount} 次 · 连对 ${_current.stat.correctStreak} 次',
                              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                                    color: scheme.onSurfaceVariant,
                                  ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      TextField(
                        controller: _input,
                        focusNode: _focus,
                        enabled: !judged,
                        autocorrect: false,
                        enableSuggestions: false,
                        inputFormatters: [FilteringTextInputFormatter.singleLineFormatter],
                        decoration: const InputDecoration(labelText: '输入单词', prefixIcon: Icon(Icons.keyboard_outlined)),
                        onSubmitted: (_) => judged ? _next() : _submit(),
                      ),
                      if (judged) ...[
                        const SizedBox(height: 16),
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: _correct!
                                ? SemanticColors.successBg(context)
                                : SemanticColors.warningBg(context),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _correct! ? '正确' : '错误',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: _correct!
                                      ? SemanticColors.successFg(context)
                                      : SemanticColors.warningFg(context),
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '正确答案：$_answer',
                                style: TextStyle(
                                  color: _correct!
                                      ? SemanticColors.successFg(context)
                                      : SemanticColors.warningFg(context),
                                ),
                              ),
                              if (_correct! && _current.stat.correctStreak + 1 >= 3)
                                const Padding(
                                  padding: EdgeInsets.only(top: 4),
                                  child: Text('连对达标，这个单词会移出错题本', style: TextStyle(fontSize: 12)),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: _saving ? null : (judged ? _next : _submit),
                      icon: Icon(judged ? Icons.arrow_forward : Icons.check),
                      label: Text(judged ? (_index + 1 >= widget.entries.length ? '完成' : '下一个') : '提交答案'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
