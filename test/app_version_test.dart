import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:wordcards/core/app_info.dart';

/// 版本号一致性的护栏：每次改版本都必须同时改 pubspec 与 AppInfo。
void main() {
  test('AppInfo 的版本与 pubspec.yaml 的 version 一致', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    final match = RegExp(r'^version:\s*([0-9]+\.[0-9]+\.[0-9]+)\+(\d+)', multiLine: true)
        .firstMatch(pubspec);
    expect(match, isNotNull, reason: 'pubspec.yaml 需要形如 version: 1.2.3+4');
    expect(match!.group(1), AppInfo.version);
    expect(int.parse(match.group(2)!), AppInfo.buildNumber);
  });
}
