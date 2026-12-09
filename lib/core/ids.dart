import 'dart:math';

final Random _rng = Random.secure();

/// 生成稳定、可跨设备合并的 ID（时间前缀 + 随机后缀）。
/// 导入合并时按 ID 去重，因此 ID 必须全局唯一且不会随导出变化。
String newId([String prefix = '']) {
  final ts = DateTime.now().millisecondsSinceEpoch.toRadixString(36);
  final rand = List.generate(8, (_) => _rng.nextInt(36).toRadixString(36)).join();
  return prefix.isEmpty ? '$ts$rand' : '${prefix}_$ts$rand';
}
