import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import 'package:save_points_animations/src/core/fx_motion.dart';

/// An animated grid of dots with a wave rippling diagonally across it — a
/// subtle, modern tech backdrop.
///
/// ```dart
/// FxDotGrid(child: const Center(child: Text('Dashboard')));
/// ```
class FxDotGrid extends StatefulWidget {
  const FxDotGrid({
    super.key,
    this.spacing = 26,
    this.dotRadius = 2,
    this.color = const Color(0x33448AFF),
    this.duration = const Duration(seconds: 4),
    this.child,
  });

  final double spacing;
  final double dotRadius;
  final Color color;
  final Duration duration;
  final Widget? child;

  @override
  State<FxDotGrid> createState() => _FxDotGridState();
}

class _FxDotGridState extends State<FxDotGrid>
    with SingleTickerProviderStateMixin, FxMotionAware {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: widget.duration);
    _loop();
  }

  // A zero duration has no period to repeat over: hold still instead.
  void _loop() {
    if (widget.duration > Duration.zero) {
      _controller.repeat();
    } else {
      _controller.stop();
    }
  }

  @override
  void didUpdateWidget(covariant FxDotGrid oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.duration != oldWidget.duration) {
      _controller.duration = widget.duration;
      // A running repeat keeps its old period until restarted; a
      // controller stopped for reduced motion stays stopped.
      if (!reduceMotion) _loop();
    }
  }

  @override
  void onReduceMotionChanged(bool reduce) {
    if (reduce) {
      _controller.stop();
    } else {
      _loop();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: Stack(
        fit: StackFit.passthrough,
        children: [
          Positioned.fill(
            child: CustomPaint(
              painter: _DotGridPainter(
                repaint: _controller,
                spacing: widget.spacing,
                dotRadius: widget.dotRadius,
                color: widget.color,
              ),
            ),
          ),
          if (widget.child != null) widget.child!,
        ],
      ),
    );
  }
}

class _DotGridPainter extends CustomPainter {
  _DotGridPainter({
    required Animation<double> repaint,
    required this.spacing,
    required this.dotRadius,
    required this.color,
  }) : _animation = repaint,
       super(repaint: repaint);

  final Animation<double> _animation;
  final double spacing;
  final double dotRadius;
  final Color color;

  // One Paint reused for every dot every frame; only its alpha is mutated.
  final Paint _paint = Paint();

  @override
  void paint(Canvas canvas, Size size) {
    // A non-positive spacing would never advance the loops below.
    if (spacing <= 0) return;
    final phase = _animation.value * 2 * math.pi;
    final invPeriod = 1 / (spacing * 3);
    for (var y = spacing / 2; y < size.height; y += spacing) {
      for (var x = spacing / 2; x < size.width; x += spacing) {
        final wave = (math.sin((x + y) * invPeriod - phase) + 1) / 2; // 0..1
        final r = dotRadius * (0.4 + 0.8 * wave);
        _paint.color = color.withValues(alpha: color.a * (0.4 + 0.6 * wave));
        canvas.drawCircle(Offset(x, y), r, _paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DotGridPainter oldDelegate) =>
      oldDelegate.color != color ||
      oldDelegate.spacing != spacing ||
      oldDelegate.dotRadius != dotRadius;
}
