import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

/// 用户通过系统文件选择器挑中的文件。
class PickedFileData {
  const PickedFileData({required this.name, required this.bytes});

  final String name;
  final Uint8List bytes;

  String get extension {
    final dot = name.lastIndexOf('.');
    if (dot < 0 || dot == name.length - 1) return '';
    return name.substring(dot + 1).toLowerCase();
  }
}

/// 保存结果。
enum SaveOutcome { saved, cancelled, shared }

/// 统一的文件出入口：全部走 Android 系统文件选择器（SAF），不需要用户手动找路径。
class FileGateway {
  const FileGateway._();

  /// 应用私有文档目录（自动备份放这里）。
  static Future<Directory> documentsDir() async {
    final dir = await getApplicationDocumentsDirectory();
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  /// 读取应用私有路径下的文件字节（自动备份恢复用）。
  static Future<Uint8List> readBytes(String path) async {
    return File(path).readAsBytes();
  }

  /// 临时目录里落一个文件（分享 / 兜底保存用）。
  static Future<File> writeTemp({required String fileName, required Uint8List bytes}) async {
    final dir = await getTemporaryDirectory();
    final file = File(p.join(dir.path, fileName));
    await file.writeAsBytes(bytes, flush: true);
    return file;
  }

  /// 选择文件。[extensions] 为空表示任意类型。
  static Future<PickedFileData?> pick({
    List<String>? extensions,
    bool allowAny = true,
  }) async {
    // file_picker 的约束：allowedExtensions 只能和 FileType.custom 一起用，
    // 否则会抛 Invalid argument (allowedExtensions)，表现为点按钮毫无反应。
    final useCustom = !allowAny && extensions != null && extensions.isNotEmpty;
    final result = await FilePicker.platform.pickFiles(
      type: useCustom ? FileType.custom : FileType.any,
      allowedExtensions: useCustom ? extensions : null,
      withData: true,
      allowMultiple: false,
    );
    if (result == null || result.files.isEmpty) return null;
    final file = result.files.first;

    Uint8List? bytes = file.bytes;
    if (bytes == null && file.path != null) {
      bytes = await File(file.path!).readAsBytes();
    }
    if (bytes == null) return null;
    return PickedFileData(name: file.name, bytes: bytes);
  }

  /// 用系统「另存为」保存到用户选择的位置（下载目录等）。
  /// 部分 ROM 不支持 bytes 模式时抛异常，调用方可退回 [share]。
  static Future<SaveOutcome> save({
    required String fileName,
    required Uint8List bytes,
    String? dialogTitle,
  }) async {
    try {
      final path = await FilePicker.platform.saveFile(
        dialogTitle: dialogTitle ?? '保存文件',
        fileName: fileName,
        bytes: bytes,
        type: FileType.any,
      );
      if (path == null) return SaveOutcome.cancelled;
      // 某些实现返回真实路径且未写入内容，这里补一次。
      final file = File(path);
      if (!path.startsWith('content://') && path.isNotEmpty) {
        try {
          if (!await file.exists() || await file.length() != bytes.length) {
            await file.writeAsBytes(bytes, flush: true);
          }
        } catch (_) {}
      }
      return SaveOutcome.saved;
    } catch (_) {
      // 落到分享面板，用户仍可保存到文件管理器 / 云盘
      await share(fileName: fileName, bytes: bytes);
      return SaveOutcome.shared;
    }
  }

  /// 调起系统分享面板。
  static Future<void> share({required String fileName, required Uint8List bytes, String? text}) async {
    final file = await writeTemp(fileName: fileName, bytes: bytes);
    await Share.shareXFiles([XFile(file.path, name: fileName)], text: text);
  }
}
