import 'package:flutter/material.dart';

import '../../data/app_database.dart';
import '../../data/models.dart';
import '../../core/text_utils.dart';

/// 新增 / 编辑单词。
class WordEditorScreen extends StatefulWidget {
  const WordEditorScreen({
    super.key,
    required this.languageId,
    required this.wordbookId,
    required this.units,
    this.word,
    this.initialUnitId,
  });

  final String languageId;
  final String wordbookId;
  final List<UnitFolder> units;
  final Word? word;
  final String? initialUnitId;

  @override
  State<WordEditorScreen> createState() => _WordEditorScreenState();
}

const String _kNoUnit = '__no_unit__';

class _WordEditorScreenState extends State<WordEditorScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _term;
  late final TextEditingController _phonetic;
  late final TextEditingController _pos;
  late final TextEditingController _meaning;
  late final TextEditingController _answers;
  String? _unitId;
  bool _saving = false;

  bool get isEditing => widget.word != null;

  @override
  void initState() {
    super.initState();
    final w = widget.word;
    _term = TextEditingController(text: w?.term ?? '');
    _phonetic = TextEditingController(text: w?.phonetic ?? '');
    _pos = TextEditingController(text: w?.partOfSpeech ?? '');
    _meaning = TextEditingController(text: w?.meaning ?? '');
    _answers = TextEditingController(text: w?.answers.join(', ') ?? '');
    _unitId = w?.unitId ?? widget.initialUnitId;
  }

  @override
  void dispose() {
    _term.dispose();
    _phonetic.dispose();
    _pos.dispose();
    _meaning.dispose();
    _answers.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _saving = true);
    final db = AppDatabase.instance;
    final answers = parseAnswers(_answers.text);
    try {
      if (isEditing) {
        final updated = widget.word!.copyWith(
          term: _term.text.trim(),
          phonetic: _phonetic.text.trim(),
          partOfSpeech: _pos.text.trim(),
          meaning: _meaning.text.trim(),
          answers: answers,
          unitId: _unitId,
          clearUnit: _unitId == null,
        );
        await db.updateWord(updated);
        if (mounted) Navigator.of(context).pop(true);
      } else {
        await db.insertWord(
          languageId: widget.languageId,
          wordbookId: widget.wordbookId,
          unitId: _unitId,
          term: _term.text,
          phonetic: _phonetic.text,
          partOfSpeech: _pos.text,
          meaning: _meaning.text,
          answers: answers,
        );
        if (mounted) Navigator.of(context).pop(true);
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(isEditing ? '编辑单词' : '添加单词'),
        actions: [
          TextButton.icon(
            onPressed: _saving ? null : _save,
            icon: const Icon(Icons.check),
            label: const Text('保存'),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  TextFormField(
                    controller: _term,
                    autofocus: !isEditing,
                    decoration: const InputDecoration(labelText: '单词 *', hintText: 'apple'),
                    textInputAction: TextInputAction.next,
                    validator: (v) => (v == null || v.trim().isEmpty) ? '单词不能为空' : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _phonetic,
                    decoration: const InputDecoration(
                      labelText: '音标 / 英文全称（可留空）',
                      hintText: '/ˈæpl/ 或 Communication Control Processor',
                    ),
                    textInputAction: TextInputAction.next,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _pos,
                    decoration: const InputDecoration(
                      labelText: '词性 / 分类',
                      hintText: 'n. / v. / adj. 或 设备 / 协议 / 网络',
                    ),
                    textInputAction: TextInputAction.next,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _meaning,
                    minLines: 1,
                    maxLines: 3,
                    decoration: const InputDecoration(labelText: '释义', hintText: '苹果'),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _answers,
                    decoration: const InputDecoration(
                      labelText: '可接受答案（可选）',
                      hintText: '多个答案用逗号分隔，例如：apples, apple tree',
                      helperText: '测试时忽略大小写与首尾空格',
                    ),
                    maxLines: 2,
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    value: _unitId ?? _kNoUnit,
                    decoration: const InputDecoration(labelText: '所属单元'),
                    items: [
                      const DropdownMenuItem<String>(value: _kNoUnit, child: Text('未分类')),
                      ...widget.units.map(
                        (u) => DropdownMenuItem<String>(value: u.id, child: Text(u.name)),
                      ),
                    ],
                    onChanged: (v) => setState(() => _unitId = (v == null || v == _kNoUnit) ? null : v),
                  ),
                  const SizedBox(height: 24),
                  FilledButton.icon(
                    onPressed: _saving ? null : _save,
                    icon: const Icon(Icons.save_outlined),
                    label: Text(_saving ? '保存中…' : '保存'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
