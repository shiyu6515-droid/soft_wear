import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'core/app_info.dart';
import 'core/app_theme.dart';
import 'ui/screens/home_screen.dart';
import 'ui/widgets/notice_host.dart';

class WordCardsApp extends StatelessWidget {
  const WordCardsApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: AppInfo.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: ThemeMode.system,
      locale: const Locale('zh', 'CN'),
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [Locale('zh', 'CN'), Locale('en', 'US')],
      home: const HomeScreen(),
      builder: (context, child) {
        final media = MediaQuery.of(context);
        // 限制系统字体缩放，避免大字号把卡片 / 按钮撑破。
        return MediaQuery(
          data: media.copyWith(
            textScaler: media.textScaler.clamp(minScaleFactor: 0.85, maxScaleFactor: 1.35),
          ),
          child: Stack(
            fit: StackFit.expand,
            children: [
              child ?? const SizedBox.shrink(),
              // 提示浮层固定在 AppBar 下方：既压不到顶部的功能按钮，
              // 也压不到底部的「认识 / 提交」等操作按钮。
              Positioned(
                top: media.padding.top + kToolbarHeight + 8,
                left: 12,
                right: 12,
                child: const NoticeHost(),
              ),
            ],
          ),
        );
      },
    );
  }
}
