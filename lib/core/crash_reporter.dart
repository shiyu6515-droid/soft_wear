import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// 全局错误兜底：把真正的异常和堆栈显示出来，并自动复制到剪贴板。
///
/// 调试期特别有用——Flutter 默认红屏只显示一句断言，
/// 真正的第一个异常往往被后续断言掩盖。
class CrashReporter {
  const CrashReporter._();

  static FlutterErrorDetails? lastError;

  static void install() {
    FlutterError.onError = (details) {
      lastError ??= details;
      FlutterError.presentError(details);
      _persist(details);
    };

    ErrorWidget.builder = (details) {
      lastError ??= details;
      _persist(details);
      _copyToClipboard(_describe(details));
      return _CrashView(details: details);
    };
  }

  /// 未捕获的异步异常也走同一套展示。
  static void handleZoneError(Object error, StackTrace stack) {
    final details = FlutterErrorDetails(
      exception: error,
      stack: stack,
      library: 'wordcards',
      context: ErrorDescription('异步任务'),
    );
    lastError ??= details;
    _persist(details);
    debugPrint(_describe(details));
  }

  static String _describe(FlutterErrorDetails details) {
    final buffer = StringBuffer()
      ..writeln('=== wordcards crash ===')
      ..writeln(DateTime.now().toIso8601String())
      ..writeln(details.exceptionAsString());
    final stack = details.stack;
    if (stack != null) buffer.writeln(stack.toString());
    return buffer.toString();
  }

  static Future<void> _copyToClipboard(String text) async {
    try {
      await Clipboard.setData(ClipboardData(text: text));
    } catch (_) {
      // 剪贴板不可用时忽略
    }
  }

  static Future<void> _persist(FlutterErrorDetails details) async {
    try {
      final dir = await getApplicationDocumentsDirectory();
      final file = File(p.join(dir.path, 'crash.log'));
      await file.writeAsString(_describe(details), mode: FileMode.append, flush: true);
    } catch (_) {
      // 写日志失败不影响展示
    }
  }
}

class _CrashView extends StatefulWidget {
  const _CrashView({required this.details});

  final FlutterErrorDetails details;

  @override
  State<_CrashView> createState() => _CrashViewState();
}

class _CrashViewState extends State<_CrashView> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      CrashReporter._copyToClipboard(CrashReporter._describe(widget.details));
    });
  }

  @override
  Widget build(BuildContext context) {
    final text = CrashReporter._describe(widget.details);
    return Material(
      color: const Color(0xFF7F0000),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Row(
                children: [
                  Icon(Icons.bug_report, color: Colors.white),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '应用启动出错了（详细堆栈已复制到剪贴板）',
                      style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.black.withOpacity(0.35),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: SingleChildScrollView(
                    child: SelectableText(
                      text,
                      style: const TextStyle(color: Colors.white, fontSize: 12, height: 1.4),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => CrashReporter._copyToClipboard(text),
                      icon: const Icon(Icons.copy),
                      label: const Text('复制堆栈'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
