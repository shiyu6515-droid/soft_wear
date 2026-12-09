import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';
import 'data/app_database.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // 手机与平板都支持横竖屏切换（平板 2:3 / 3:2 需要横屏左右分栏）。
  await SystemChrome.setPreferredOrientations(const [
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ]);

  // 提前打开本地数据库，首页直接读数据，避免白屏。
  await AppDatabase.instance.init();

  runApp(const ProviderScope(child: WordCardsApp()));
}
