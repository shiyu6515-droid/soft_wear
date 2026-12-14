import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/responsive.dart';
import '../../data/models.dart';
import '../../state/app_controller.dart';
import '../../state/app_state.dart';
import 'adaptive_word_text.dart';
import 'flip_card.dart';

/// 记忆模式：可翻转大卡片 + 上一个 / 下一个 / 随机 + 认识 / 不认识。
class MemoryPanel extends ConsumerWidget {
  const MemoryPanel({super.key, required this.layout});

  final LayoutSpec layout;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(appControllerProvider);
    final controller = ref.read(appControllerProvider.notifier);
    final entry = state.currentEntry;

    if (entry == null) {
      return const EmptyScopeHint();
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final target = layout.maxCardSize();
        // 给进度条和操作按钮预留空间；屏幕极矮（手机横屏）时整体可滚动，不硬挤。
        final reserved = layout.isPhone ? 168.0 : 200.0;
        final maxH = math.max(0.0, constraints.maxHeight - reserved);
        final width = math.min(target.width, constraints.maxWidth);
        final height = math.min(target.height, maxH);

        final card = SizedBox(
          width: width,
          height: height,
          child: FlipCard(
            flipped: state.flipped,
            onTap: controller.flip,
            front: _CardFront(entry: entry, cardSize: Size(width, height)),
            back: _CardBack(entry: entry, cardSize: Size(width, height)),
          ),
        );

        final controls = Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _ProgressBar(state: state),
            _MemoryControls(
              state: state,
              onPrevious: controller.previous,
              onNext: controller.next,
              onRandom: controller.randomNext,
              onFlip: controller.flip,
              onKnown: () => controller.markKnown(true),
              onUnknown: () => controller.markKnown(false),
            ),
          ],
        );

        if (constraints.maxHeight < 420) {
          return SingleChildScrollView(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: SizedBox(
                    width: width,
                    height: math.max(height, 200),
                    child: FlipCard(
                      flipped: state.flipped,
                      onTap: controller.flip,
                      front: _CardFront(entry: entry, cardSize: Size(width, math.max(height, 200))),
                      back: _CardBack(entry: entry, cardSize: Size(width, math.max(height, 200))),
                    ),
                  ),
                ),
                controls,
              ],
            ),
          );
        }

        return Column(
          children: [
            Expanded(child: Center(child: card)),
            controls,
          ],
        );
      },
    );
  }
}

class _CardFront extends StatelessWidget {
  const _CardFront({required this.entry, required this.cardSize});

  final WordEntry entry;
  final Size cardSize;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return CardFace(
      child: LayoutBuilder(
        builder: (context, c) {
          final usableWidth = math.max(80.0, cardSize.width - 48);
          final usableHeight = math.max(60.0, cardSize.height - 48);
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AdaptiveWordText(
                text: entry.word.term,
                maxWidth: usableWidth,
                maxHeight: usableHeight * 0.55,
                maxFontSize: (cardSize.height * 0.22).clamp(26.0, 76.0),
                minFontSize: 16,
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.5,
                  height: 1.15,
                  color: scheme.onPrimaryContainer,
                ),
              ),
              if (entry.word.phonetic.isNotEmpty) ...[
                const SizedBox(height: 12),
                SizedBox(
                  width: usableWidth,
                  child: Text(
                    entry.word.phonetic,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          color: scheme.onPrimaryContainer.withOpacity(0.7),
                        ),
                  ),
                ),
              ],
              const SizedBox(height: 20),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.touch_app_outlined, size: 16, color: scheme.onPrimaryContainer.withOpacity(0.6)),
                  const SizedBox(width: 6),
                  Text(
                    '点击卡片查看释义',
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                          color: scheme.onPrimaryContainer.withOpacity(0.6),
                        ),
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}

class _CardBack extends StatelessWidget {
  const _CardBack({required this.entry, required this.cardSize});

  final WordEntry entry;
  final Size cardSize;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final word = entry.word;
    return CardFace(
      gradient: false,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          AdaptiveWordText(
            text: word.term,
            maxWidth: math.max(80.0, cardSize.width - 56),
            maxHeight: math.min(120, cardSize.height * 0.25),
            maxFontSize: 30,
            minFontSize: 14,
            maxLines: 2,
            style: TextStyle(
              fontWeight: FontWeight.w700,
              height: 1.2,
              color: scheme.primary,
            ),
          ),
          if (word.phonetic.isNotEmpty) ...[
            const SizedBox(height: 6),
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: cardSize.width - 56),
              child: Text(
                word.phonetic,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
              ),
            ),
          ],
          if (word.partOfSpeech.isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
              decoration: BoxDecoration(
                color: scheme.secondaryContainer,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                word.partOfSpeech,
                style: Theme.of(context).textTheme.labelMedium?.copyWith(color: scheme.onSecondaryContainer),
              ),
            ),
          ],
          const SizedBox(height: 14),
          Text(
            word.meaning.isEmpty ? '（未填写释义）' : word.meaning,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleLarge?.copyWith(height: 1.5),
          ),
          if (word.answers.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              '可接受答案：${word.answers.join(' / ')}',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
            ),
          ],
          const SizedBox(height: 10),
          Text(
            _statusText(entry),
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(color: scheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }

  String _statusText(WordEntry entry) {
    final s = entry.stat;
    final parts = <String>[];
    if (s.wrongCount > 0) parts.add('错 ${s.wrongCount} 次');
    if (s.correctStreak > 0) parts.add('连对 ${s.correctStreak} 次');
    if (s.inWrongBook) parts.add('在错题本');
    if (s.mastered) parts.add('已掌握');
    return parts.isEmpty ? '点击卡片翻回正面' : parts.join(' · ');
  }
}

class _ProgressBar extends StatelessWidget {
  const _ProgressBar({required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
      child: Column(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: state.progressValue,
              minHeight: 6,
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Text(
                state.progressLabel,
                maxLines: 1,
                softWrap: false,
                style: Theme.of(context).textTheme.labelMedium,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  state.scopeShortLabel,
                  textAlign: TextAlign.right,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MemoryControls extends StatelessWidget {
  const _MemoryControls({
    required this.state,
    required this.onPrevious,
    required this.onNext,
    required this.onRandom,
    required this.onFlip,
    required this.onKnown,
    required this.onUnknown,
  });

  final AppState state;
  final VoidCallback onPrevious;
  final VoidCallback onNext;
  final VoidCallback onRandom;
  final VoidCallback onFlip;
  final VoidCallback onKnown;
  final VoidCallback onUnknown;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: onPrevious,
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    minimumSize: const Size(0, kMinTouchTarget),
                  ),
                  icon: const Icon(Icons.chevron_left, size: 20),
                  label: const _FitLabel('上一个'),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: FilledButton.tonalIcon(
                  onPressed: onFlip,
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    minimumSize: const Size(0, kMinTouchTarget),
                  ),
                  icon: const Icon(Icons.flip, size: 20),
                  label: const _FitLabel('翻转'),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: onNext,
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    minimumSize: const Size(0, kMinTouchTarget),
                  ),
                  icon: const Icon(Icons.chevron_right, size: 20),
                  label: const _FitLabel('下一个'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: scheme.tertiaryContainer,
                    foregroundColor: scheme.onTertiaryContainer,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    minimumSize: const Size(0, kMinTouchTarget),
                  ),
                  onPressed: onKnown,
                  icon: const Icon(Icons.check_circle_outline, size: 20),
                  label: const _FitLabel('认识'),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: scheme.errorContainer,
                    foregroundColor: scheme.onErrorContainer,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    minimumSize: const Size(0, kMinTouchTarget),
                  ),
                  onPressed: onUnknown,
                  icon: const Icon(Icons.help_outline, size: 20),
                  label: const _FitLabel('不认识'),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filledTonal(
                onPressed: onRandom,
                icon: const Icon(Icons.shuffle),
                tooltip: '随机下一个',
                constraints: const BoxConstraints(minWidth: kMinTouchTarget, minHeight: kMinTouchTarget),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// 单行标签，宽度不够时等比缩小而不是换行。
class _FitLabel extends StatelessWidget {
  const _FitLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(text, maxLines: 1, softWrap: false),
    );
  }
}

/// 当前范围没有单词时的提示。
class EmptyScopeHint extends StatelessWidget {
  const EmptyScopeHint({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.inbox_outlined, size: 56, color: scheme.outline),
            const SizedBox(height: 12),
            Text('这个范围还没有单词', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 6),
            Text(
              '去「词库管理」添加或导入单词，或切换到其他单元',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}
