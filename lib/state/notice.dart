import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';



/// 提示类型：决定颜色（见 SemanticColors）。
enum NoticeKind {
  /// 一般信息（灰）。
  info,

  /// 成功（绿）：导入成功、已记录认识、保存成功……
  success,

  /// 失败 / 负反馈（橙红）：导入失败、答案错误、标记不认识……
  error,
}

class NoticeMessage {
  const NoticeMessage({required this.text, required this.kind, required this.seq});

  final String text;
  final NoticeKind kind;
  final int seq;
}

/// 全局提示：显示在屏幕顶部，2.4 秒后自动消失。
///
/// 用浮层而不是底部 SnackBar，是为了不遮挡记忆模式底部的
/// 「认识 / 不认识 / 翻转」等操作按钮。
final NotifierProvider<NoticeController, NoticeMessage?> noticeProvider =
    NotifierProvider<NoticeController, NoticeMessage?>(NoticeController.new);

class NoticeController extends Notifier<NoticeMessage?> {
  Timer? _timer;

  @override
  NoticeMessage? build() {
    ref.onDispose(() => _timer?.cancel());
    return null;
  }

  void show(String text, {NoticeKind kind = NoticeKind.info}) {
    if (text.trim().isEmpty) return;
    _timer?.cancel();
    final seq = (state?.seq ?? 0) + 1;
    state = NoticeMessage(text: text, kind: kind, seq: seq);
    _timer = Timer(const Duration(milliseconds: 2400), () {
      if (state?.seq == seq) state = null;
    });
  }

  void clear() {
    _timer?.cancel();
    state = null;
  }
}

