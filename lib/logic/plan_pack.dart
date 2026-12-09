import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;

import '../core/app_info.dart';
import '../data/app_database.dart';

/// 打包范围。
enum PlanScopeType { full, wordbook, unit }

extension PlanScopeTypeX on PlanScopeType {
  String get label => switch (this) {
        PlanScopeType.full => '完整方案',
        PlanScopeType.wordbook => '当前词库',
        PlanScopeType.unit => '当前单元',
      };
}

/// 方案文件格式 / 版本 / 校验错误。
///
/// 继承 [FormatException]，调用方（UI、测试）继续按 FormatException 处理；
/// 同时能和 `archive` 包内部抛出的 FormatException 区分开，
/// 这样「不是 ZIP」才能正确回退到单 JSON 方案。
class PlanFormatException extends FormatException {
  const PlanFormatException(String message) : super(message);
}

/// 待保存 / 分享的方案文件。
class PlanPackage {
  const PlanPackage({
    required this.bytes,
    required this.fileName,
    required this.scope,
    required this.wordCount,
    required this.exportedAt,
  });

  final Uint8List bytes;
  final String fileName;
  final PlanScopeType scope;
  final int wordCount;
  final DateTime exportedAt;
}

/// 解析后的方案文件。
class ParsedPlan {
  const ParsedPlan({
    required this.manifest,
    required this.tables,
    required this.scope,
  });

  final Map<String, Object?> manifest;
  final Map<String, List<Map<String, Object?>>> tables;
  final PlanScopeType scope;

  int get schemaVersion => (manifest['schemaVersion'] as num?)?.toInt() ?? 0;
  String get appVersion => '${manifest['appVersion'] ?? ''}';
  String get exportedAt => '${manifest['exportedAt'] ?? ''}';

  int get wordCount => (tables['words'] ?? const <Map<String, Object?>>[]).length;
  int get bookCount => (tables['wordbooks'] ?? const <Map<String, Object?>>[]).length;
  int get unitCount => (tables['units'] ?? const <Map<String, Object?>>[]).length;
  int get languageCount => (tables['languages'] ?? const <Map<String, Object?>>[]).length;
  int get wrongCount => (tables['wrong_records'] ?? const <Map<String, Object?>>[]).length;
  int get statCount => (tables['word_stats'] ?? const <Map<String, Object?>>[]).length;

  String get scopeLabel {
    final scope = manifest['scope'];
    if (scope is Map) {
      final parts = <String>[];
      for (final key in <String>['languageName', 'wordbookName', 'unitName']) {
        final v = scope[key];
        if (v != null && '$v'.isNotEmpty) parts.add('$v');
      }
      if (parts.isNotEmpty) return parts.join(' / ');
    }
    return this.scope.label;
  }
}

/// `.wcard` = ZIP(manifest.json + data.json)。也支持单 JSON 方案文件。
class PlanPacker {
  const PlanPacker._();

  static const String formatName = 'wcard';

  /// 按范围裁剪导出数据。
  static Map<String, List<Map<String, Object?>>> filterRaw(
    Map<String, List<Map<String, Object?>>> raw, {
    required PlanScopeType scopeType,
    String? wordbookId,
    String? unitId,
  }) {
    if (scopeType == PlanScopeType.full) return raw;

    final words = <Map<String, Object?>>[];
    for (final w in raw['words'] ?? const <Map<String, Object?>>[]) {
      if ('${w['wordbook_id']}' != wordbookId) continue;
      if (unitId != null && '${w['unit_id']}' != unitId) continue;
      words.add(w);
    }
    final ids = words.map((w) => '${w['id']}').toSet();

    final books = (raw['wordbooks'] ?? const <Map<String, Object?>>[])
        .where((b) => '${b['id']}' == wordbookId)
        .toList();
    String? languageId;
    if (books.isNotEmpty) languageId = '${books.first['language_id']}';

    final languages = (raw['languages'] ?? const <Map<String, Object?>>[])
        .where((l) => languageId == null || '${l['id']}' == languageId)
        .toList();

    final units = (raw['units'] ?? const <Map<String, Object?>>[])
        .where((u) => '${u['wordbook_id']}' == wordbookId && (unitId == null || '${u['id']}' == unitId))
        .toList();

    List<Map<String, Object?>> byWordId(String table) => (raw[table] ?? const <Map<String, Object?>>[])
        .where((r) => ids.contains('${r['word_id']}'))
        .toList();

    return <String, List<Map<String, Object?>>>{
      'languages': languages,
      'wordbooks': books,
      'units': units,
      'words': words,
      'word_stats': byWordId('word_stats'),
      'study_records': byWordId('study_records'),
      'test_records': byWordId('test_records'),
      'wrong_records': byWordId('wrong_records'),
    };
  }

  /// 生成 .wcard 字节。
  static PlanPackage build({
    required Map<String, List<Map<String, Object?>>> raw,
    required PlanScopeType scopeType,
    String? languageId,
    String? wordbookId,
    String? unitId,
    String? languageName,
    String? wordbookName,
    String? unitName,
    Map<String, String>? scopeSettings,
  }) {
    final now = DateTime.now();
    final tables = filterRaw(raw, scopeType: scopeType, wordbookId: wordbookId, unitId: unitId);
    final words = tables['words'] ?? const <Map<String, Object?>>[];

    final data = <String, Object?>{
      'schemaVersion': AppInfo.schemaVersion,
      'exportedAt': now.toIso8601String(),
      'tables': tables,
      if (scopeSettings != null) 'settings': scopeSettings,
    };
    final dataJson = const JsonEncoder.withIndent('  ').convert(data);
    final dataBytes = utf8.encode(dataJson);
    final checksum = sha256.convert(dataBytes).toString();

    final counts = <String, int>{};
    tables.forEach((k, v) => counts[k] = v.length);
    counts['words'] = words.length;

    final manifest = <String, Object?>{
      'format': formatName,
      'schemaVersion': AppInfo.schemaVersion,
      'minAppVersion': '1.0.0',
      'appName': AppInfo.appName,
      'packageName': AppInfo.packageName,
      'appVersion': AppInfo.version,
      'exportedAt': now.toIso8601String(),
      'scope': <String, Object?>{
        'type': scopeType.name,
        'languageId': languageId,
        'wordbookId': wordbookId,
        'unitId': unitId,
        'languageName': languageName,
        'wordbookName': wordbookName,
        'unitName': unitName,
      },
      'counts': counts,
      'checksum': <String, Object?>{'algo': 'sha256', 'value': checksum},
    };
    final manifestBytes = utf8.encode(const JsonEncoder.withIndent('  ').convert(manifest));

    final archive = Archive();
    archive.addFile(ArchiveFile('manifest.json', manifestBytes.length, manifestBytes));
    archive.addFile(ArchiveFile('data.json', dataBytes.length, dataBytes));
    final zipped = ZipEncoder().encode(archive);
    if (zipped == null) {
      throw const PlanFormatException('打包失败：无法生成 ZIP 数据');
    }

    final safeName = _safeFileName(
      [
        AppInfo.appName,
        if (languageName != null) languageName,
        if (wordbookName != null) wordbookName,
        if (unitName != null) unitName,
        _stamp(now),
      ].where((e) => e != null && e.isNotEmpty).join('_'),
    );

    return PlanPackage(
      bytes: Uint8List.fromList(zipped),
      fileName: '$safeName.${AppInfo.wcardExtension}',
      scope: scopeType,
      wordCount: words.length,
      exportedAt: now,
    );
  }

  /// 解析 .wcard（ZIP）或单 JSON 方案。
  static ParsedPlan parse(Uint8List bytes) {
    if (bytes.isEmpty) {
      throw const PlanFormatException('文件为空');
    }

    // 先尝试 ZIP
    try {
      final archive = ZipDecoder().decodeBytes(bytes, verify: true);
      ArchiveFile? manifestFile;
      ArchiveFile? dataFile;
      for (final f in archive.files) {
        if (!f.isFile) continue;
        if (f.name == 'manifest.json') manifestFile = f;
        if (f.name == 'data.json') dataFile = f;
      }
      if (manifestFile == null || dataFile == null) {
        throw const PlanFormatException('方案文件缺少 manifest.json 或 data.json');
      }
      final manifestJson = _decodeMap(_fileBytes(manifestFile));
      final dataJson = _decodeMap(_fileBytes(dataFile));
      _verify(manifestJson, dataJson, _fileBytes(dataFile));
      return _toPlan(manifestJson, dataJson);
    } on PlanFormatException {
      rethrow;
    } catch (_) {
      // 不是 ZIP（archive 抛的也是 FormatException），继续尝试单 JSON 方案
    }

    Map<String, Object?> json;
    try {
      json = _decodeMap(bytes);
    } catch (_) {
      throw const PlanFormatException('无法识别的文件格式，请选择 .wcard 或方案 JSON 文件');
    }
    if (!json.containsKey('tables') || !json.containsKey('schemaVersion')) {
      throw const PlanFormatException('无法识别的文件格式，请选择 .wcard 或方案 JSON 文件');
    }
    final version = (json['schemaVersion'] as num?)?.toInt() ?? 0;
    if (version <= 0) {
      throw const PlanFormatException('方案文件缺少 schemaVersion');
    }
    if (version > AppInfo.schemaVersion) {
      throw PlanFormatException(
        '方案版本 ($version) 高于当前应用支持的版本 (${AppInfo.schemaVersion})，请升级应用',
      );
    }
    final manifestJson = <String, Object?>{
      'format': formatName,
      'schemaVersion': json['schemaVersion'],
      'appVersion': json['appVersion'] ?? '',
      'exportedAt': json['exportedAt'] ?? '',
      'scope': json['scope'] ?? const <String, Object?>{'type': 'full'},
    };
    return _toPlan(manifestJson, json);
  }

  static void _verify(
    Map<String, Object?> manifest,
    Map<String, Object?> data,
    Uint8List dataBytes,
  ) {
    if ('${manifest['format']}' != formatName) {
      throw const PlanFormatException('不是单词方案文件（format 不匹配）');
    }
    final version = (manifest['schemaVersion'] as num?)?.toInt() ?? 0;
    if (version <= 0) {
      throw const PlanFormatException('方案文件缺少 schemaVersion');
    }
    if (version > AppInfo.schemaVersion) {
      throw FormatException('方案版本 ($version) 高于当前应用支持的版本 (${AppInfo.schemaVersion})，请升级应用');
    }
    final checksum = manifest['checksum'];
    if (checksum is Map && '${checksum['algo']}' == 'sha256') {
      final expected = '${checksum['value']}';
      final actual = sha256.convert(dataBytes).toString();
      if (expected.isNotEmpty && expected != actual) {
        throw const PlanFormatException('方案文件校验失败（数据可能被截断或修改）');
      }
    }
    if (data['tables'] is! Map) {
      throw const PlanFormatException('方案文件缺少数据表');
    }
  }

  static ParsedPlan _toPlan(Map<String, Object?> manifest, Map<String, Object?> data) {
    final rawTables = data['tables'];
    if (rawTables is! Map) {
      throw const PlanFormatException('方案文件缺少数据表');
    }
    final tables = <String, List<Map<String, Object?>>>{};
    for (final entry in rawTables.entries) {
      final key = '${entry.key}';
      final value = entry.value;
      if (value is! List) continue;
      final rows = <Map<String, Object?>>[];
      for (final row in value) {
        if (row is Map) {
          rows.add(row.map((k, v) => MapEntry('$k', v)));
        }
      }
      tables[key] = rows;
    }
    final scopeRaw = manifest['scope'];
    final typeName = scopeRaw is Map ? '${scopeRaw['type'] ?? 'full'}' : 'full';
    final scope = PlanScopeType.values.firstWhere(
      (e) => e.name == typeName,
      orElse: () => PlanScopeType.full,
    );
    return ParsedPlan(manifest: manifest, tables: tables, scope: scope);
  }

  static Uint8List _fileBytes(ArchiveFile file) {
    final content = file.content;
    if (content is Uint8List) return content;
    if (content is List<int>) return Uint8List.fromList(content);
    if (content is List) return Uint8List.fromList(content.cast<int>());
    throw const PlanFormatException('方案文件内容无法读取');
  }

  static Map<String, Object?> _decodeMap(Uint8List bytes) {
    final text = utf8.decode(bytes);
    final decoded = jsonDecode(text);
    if (decoded is! Map) throw const PlanFormatException('JSON 结构不正确');
    return decoded.map((k, v) => MapEntry('$k', v));
  }

  static String _stamp(DateTime t) {
    String two(int v) => v.toString().padLeft(2, '0');
    return '${t.year}${two(t.month)}${two(t.day)}_${two(t.hour)}${two(t.minute)}';
  }

  static String _safeFileName(String raw) {
    final cleaned = raw.replaceAll(RegExp(r'[\\/:*?"<>|\s]+'), '_');
    return cleaned.length > 80 ? cleaned.substring(0, 80) : cleaned;
  }
}

/// 自动备份目录管理（导入前备份 / 手动备份 / 裁剪旧备份）。
class BackupStore {
  const BackupStore._();

  /// 由调用方传入应用文档目录。
  static Future<File> writeBackup({
    required Directory root,
    required Uint8List bytes,
    required String tag,
  }) async {
    final folder = Directory(p.join(root.path, AppInfo.backupDirName));
    if (!await folder.exists()) {
      await folder.create(recursive: true);
    }
    final now = DateTime.now();
    String two(int v) => v.toString().padLeft(2, '0');
    final name =
        '${tag}_${now.year}${two(now.month)}${two(now.day)}_${two(now.hour)}${two(now.minute)}${two(now.second)}.${AppInfo.wcardExtension}';
    final file = File(p.join(folder.path, name));
    await file.writeAsBytes(bytes, flush: true);
    await prune(folder);
    return file;
  }

  /// 只保留最近 [AppInfo.maxAutoBackups] 个备份。
  static Future<void> prune(Directory folder) async {
    if (!await folder.exists()) return;
    final files = await folder
        .list()
        .where((e) => e is File && e.path.endsWith('.${AppInfo.wcardExtension}'))
        .cast<File>()
        .toList();
    if (files.length <= AppInfo.maxAutoBackups) return;
    files.sort((a, b) => a.path.compareTo(b.path));
    for (var i = 0; i < files.length - AppInfo.maxAutoBackups; i++) {
      try {
        await files[i].delete();
      } catch (_) {}
    }
  }

  static Future<List<File>> listBackups(Directory root) async {
    final folder = Directory(p.join(root.path, AppInfo.backupDirName));
    if (!await folder.exists()) return const <File>[];
    final files = await folder
        .list()
        .where((e) => e is File && e.path.endsWith('.${AppInfo.wcardExtension}'))
        .cast<File>()
        .toList();
    files.sort((a, b) => b.path.compareTo(a.path));
    return files;
  }
}
