import 'package:flutter/material.dart';

/// 设备形态分类。
enum DeviceKind {
  /// 手机：宽度 < 600dp，单列布局。
  phone,

  /// 平板：宽度 >= 600dp。
  tablet,
}

/// 平板横屏时的分栏阈值（同时兼容 2:3 / 3:2 平板）。
class LayoutSpec {
  const LayoutSpec({
    required this.kind,
    required this.orientation,
    required this.size,
    required this.shortestSide,
    required this.textScale,
  });

  final DeviceKind kind;
  final Orientation orientation;
  final Size size;
  final double shortestSide;
  final double textScale;

  bool get isPhone => kind == DeviceKind.phone;
  bool get isTablet => kind == DeviceKind.tablet;
  bool get isLandscape => orientation == Orientation.landscape;

  /// 平板横屏 → 左右分栏。
  bool get useTwoPane => isTablet && isLandscape;

  /// 平板竖屏 → 上下布局。
  bool get useStackedTablet => isTablet && !isLandscape;

  bool get isWide => size.width >= 900;

  /// 左右分栏时左侧控制区宽度：随宽度自适应，夹在 300–400dp。
  double get sidePanelWidth {
    final raw = size.width * 0.34;
    return raw.clamp(300.0, 400.0);
  }

  /// 页面内容的最大宽度（大屏避免文字行长过宽）。
  double get contentMaxWidth => useTwoPane ? double.infinity : 720.0;

  /// 卡片最大尺寸：手机上更紧凑，平板上更大但不超过合理比例。
  Size maxCardSize() {
    if (isPhone) {
      return Size(size.width - 32, (size.height * 0.52).clamp(220.0, 460.0));
    }
    if (useTwoPane) {
      final w = (size.width - sidePanelWidth - 96).clamp(320.0, 680.0);
      final h = (size.height - 220).clamp(260.0, 560.0);
      return Size(w, h);
    }
    final w = (size.width * 0.86).clamp(320.0, 640.0);
    final h = (size.height * 0.46).clamp(240.0, 520.0);
    return Size(w, h);
  }

  static LayoutSpec of(BuildContext context) {
    final mq = MediaQuery.of(context);
    final size = mq.size;
    final shortest = size.shortestSide;
    final width = size.width;
    final kind = (shortest >= 600 || width >= 720) ? DeviceKind.tablet : DeviceKind.phone;
    return LayoutSpec(
      kind: kind,
      orientation: mq.orientation,
      size: size,
      shortestSide: shortest,
      textScale: mq.textScaler.scale(1.0),
    );
  }
}

/// 平板 / 手机统一的使用间距。
class Insets {
  static const double page = 20;
  static const double gap = 12;
  static const double gapLarge = 20;
}

/// 触摸友好的最小点击区域尺寸（Material 建议 >= 48dp）。
const double kMinTouchTarget = 48;
