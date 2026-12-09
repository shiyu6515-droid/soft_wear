import 'package:flutter/material.dart';

/// Material 3 主题（浅色 / 深色），主色偏靛蓝，适合长时间阅读。
///
/// 说明：这里刻意不设置 `ThemeData.cardTheme`，因为 Flutter 3.27 起该字段类型
/// 由 `CardTheme` 改为 `CardThemeData`；卡片外观在组件内用装饰器控制，跨 3.22–3.3x
/// 都能编译。
class AppTheme {
  static const Color seed = Color(0xFF3F51B5);

  static ThemeData light() => _base(Brightness.light);

  static ThemeData dark() => _base(Brightness.dark);

  static ThemeData _base(Brightness brightness) {
    final scheme = ColorScheme.fromSeed(seedColor: seed, brightness: brightness);
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      visualDensity: VisualDensity.standard,
      scaffoldBackgroundColor: scheme.surface,
      appBarTheme: AppBarTheme(
        centerTitle: false,
        elevation: 0,
        scrolledUnderElevation: 2,
        backgroundColor: scheme.surface,
        foregroundColor: scheme.onSurface,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: scheme.surfaceContainerHighest.withOpacity(0.55),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide.none,
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      ),
      listTileTheme: const ListTileThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(14))),
        contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(64, 52),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(64, 52),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(minimumSize: const Size(48, 44)),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      dividerTheme: const DividerThemeData(thickness: 1, space: 24),
    );
  }
}


/// 语义色：成功（绿）/ 失败与负反馈（橙红）。
///
/// Material 3 的 tertiary/error 配色会随种子色变化，语义不直观，
/// 这里给题库类应用一套稳定的固定色，浅色/深色各一份。
class SemanticColors {
  const SemanticColors._();

  static bool _dark(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark;

  /// 成功背景：浅绿 / 深绿黑。
  static Color successBg(BuildContext context) =>
      _dark(context) ? const Color(0xFF12351F) : const Color(0xFFE6F4EA);

  /// 成功前景：深绿 / 亮绿。
  static Color successFg(BuildContext context) =>
      _dark(context) ? const Color(0xFFA5E8B8) : const Color(0xFF1B5E20);

  /// 失败背景：浅橙 / 深橙棕。
  static Color warningBg(BuildContext context) =>
      _dark(context) ? const Color(0xFF44210F) : const Color(0xFFFFE8D6);

  /// 失败前景：橙红。
  static Color warningFg(BuildContext context) =>
      _dark(context) ? const Color(0xFFFFB59A) : const Color(0xFFB53A00);
}
