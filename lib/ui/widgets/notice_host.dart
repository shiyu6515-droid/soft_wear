import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/app_theme.dart';
import '../../state/notice.dart';

/// 挂在 MaterialApp.builder 的 Stack 里，因此对所有页面都生效，
/// 也不会被 Scaffold / 底部操作区挤压。
class NoticeHost extends ConsumerWidget {
  const NoticeHost({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notice = ref.watch(noticeProvider);
    return IgnorePointer(
      ignoring: notice == null,
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 220),
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeInCubic,
        transitionBuilder: (child, animation) {
          final offset = Tween<Offset>(
            begin: const Offset(0, -0.25),
            end: Offset.zero,
          ).animate(animation);
          return FadeTransition(
            opacity: animation,
            child: SlideTransition(position: offset, child: child),
          );
        },
        child: notice == null
            ? const SizedBox.shrink(key: ValueKey<String>('notice-empty'))
            : _NoticeBanner(key: ValueKey<int>(notice.seq), notice: notice),
      ),
    );
  }
}

class _NoticeBanner extends StatelessWidget {
  const _NoticeBanner({super.key, required this.notice});

  final NoticeMessage notice;

  @override
  Widget build(BuildContext context) {
    final (bg, fg, icon) = switch (notice.kind) {
      NoticeKind.success => (
          SemanticColors.successBg(context),
          SemanticColors.successFg(context),
          Icons.check_circle_outline,
        ),
      NoticeKind.error => (
          SemanticColors.warningBg(context),
          SemanticColors.warningFg(context),
          Icons.error_outline,
        ),
      NoticeKind.info => (
          Theme.of(context).colorScheme.surfaceContainerHighest,
          Theme.of(context).colorScheme.onSurface,
          Icons.info_outline,
        ),
    };

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: Material(
          color: bg,
          elevation: 3,
          borderRadius: BorderRadius.circular(14),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 20, color: fg),
                const SizedBox(width: 10),
                Flexible(
                  child: Text(
                    notice.text,
                    style: TextStyle(color: fg, fontSize: 14, height: 1.3),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
