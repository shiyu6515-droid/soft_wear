/// 应用级常量。改包名/应用名请参考 README「配置」一节。
library;

class AppInfo {
  static const String appName = '单词卡片';
  static const String packageName = 'com.example.wordcards';
  static const String version = '1.1.1';
  static const int buildNumber = 3;

  /// .wcard 方案文件的数据结构版本。
  static const int schemaVersion = 1;

  static const String wcardExtension = 'wcard';
  static const String backupDirName = 'backups';
  static const int maxAutoBackups = 10;
}
