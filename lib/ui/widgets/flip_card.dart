import 'dart:math' as math;

import 'package:flutter/material.dart';

/// 可翻转卡片：绕 Y 轴 3D 翻转，正面 / 背面各自渲染。
class FlipCard extends StatefulWidget {
  const FlipCard({
    super.key,
    required this.flipped,
    required this.front,
    required this.back,
    this.onTap,
    this.duration = const Duration(milliseconds: 420),
    this.borderRadius = 24,
    this.elevation = 2,
  });

  final bool flipped;
  final Widget front;
  final Widget back;
  final VoidCallback? onTap;
  final Duration duration;
  final double borderRadius;
  final double elevation;

  @override
  State<FlipCard> createState() => _FlipCardState();
}

class _FlipCardState extends State<FlipCard> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: widget.duration,
    value: widget.flipped ? 1 : 0,
  );

  late final Animation<double> _animation =
      CurvedAnimation(parent: _controller, curve: Curves.easeInOutCubic);

  @override
  void didUpdateWidget(covariant FlipCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.flipped != widget.flipped) {
      if (widget.flipped) {
        _controller.forward();
      } else {
        _controller.reverse();
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return GestureDetector(
      onTap: widget.onTap,
      behavior: HitTestBehavior.opaque,
      child: AnimatedBuilder(
        animation: _animation,
        builder: (context, _) {
          final value = _animation.value;
          final angle = value * math.pi;
          final showBack = value >= 0.5;
          final transform = Matrix4.identity()
            ..setEntry(3, 2, 0.0012)
            ..rotateY(angle);
          final face = showBack
              ? Transform(
                  alignment: Alignment.center,
                  transform: Matrix4.identity()..rotateY(math.pi),
                  child: widget.back,
                )
              : widget.front;
          return Transform(
            alignment: Alignment.center,
            transform: transform,
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(widget.borderRadius),
                boxShadow: [
                  BoxShadow(
                    color: scheme.shadow.withOpacity(0.10),
                    blurRadius: 18 + widget.elevation * 4,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              clipBehavior: Clip.antiAlias,
              child: face,
            ),
          );
        },
      ),
    );
  }
}

/// 卡片内容外壳（背景、内边距、内容可滚动，长释义不会溢出）。
class CardFace extends StatelessWidget {
  const CardFace({
    super.key,
    required this.child,
    this.gradient = true,
    this.padding = const EdgeInsets.all(24),
    this.alignment = Alignment.center,
  });

  final Widget child;
  final bool gradient;
  final EdgeInsets padding;
  final Alignment alignment;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final background = gradient
        ? DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  scheme.primaryContainer,
                  scheme.secondaryContainer.withOpacity(0.7),
                  scheme.surfaceContainerHigh,
                ],
              ),
            ),
            child: const SizedBox.expand(),
          )
        : DecoratedBox(
            decoration: BoxDecoration(color: scheme.surfaceContainerLow),
            child: const SizedBox.expand(),
          );

    return Stack(
      fit: StackFit.expand,
      children: [
        background,
        Padding(
          padding: padding,
          child: Align(
            alignment: alignment,
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              child: child,
            ),
          ),
        ),
      ],
    );
  }
}
