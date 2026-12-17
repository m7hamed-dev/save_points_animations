import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import 'package:save_points_animations/src/core/fx_motion.dart';

/// Bubbles that rise and gently wobble over [child] — an airy, playful backdrop.
///
/// ```dart
/// FxBubbles(child: const Card(child: SizedBox(height: 160)));
/// ```
class FxBubbles extends StatefulWidget {
  const FxBubbles({
    super.key,
    this.count = 22,
    this.color = const Color(0x33FFFFFF),
    this.maxRadius = 14,
    this.speed = 0.14,
    this.seed,
    this.child,
  });

  final int count;
  final Color color;
  final double maxRadius;

  /// Rise speed in fractions of the height per second.
  final double speed;

  /// Optional seed for the random layout, so bursts are reproducible.
  /// When null (the default) the layout is random each time.
  final int? seed;
  final Widget? child;

  @override
  State<FxBubbles> createState() => _FxBubblesState();
}

class _FxBubblesState extends State<FxBubbles>
    with SingleTickerProviderStateMixin, FxMotionAware {
  late math.Random _random = math.Random(widget.seed);
  late final Ticker _ticker;
  late List<_Bubble> _bubbles;
  Duration _last = Duration.zero;

  // Bumped each tick to drive the painter's `repaint:` without rebuilding the
  // widget subtree (the bubble list is mutated in place).
  final ValueNotifier<int> _frame = ValueNotifier<int>(0);

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_tick);
    _bubbles = List.generate(widget.count, (_) => _spawn(_random.nextDouble()));
    _ticker.start();
  }

  @override
  void onReduceMotionChanged(bool reduce) {
    if (reduce) {
      _ticker.stop();
    } else if (!_ticker.isTicking) {
      _last = Duration.zero;
      _ticker.start();
    }
  }

  @override
  void didUpdateWidget(covariant FxBubbles oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.seed != widget.seed) {
      // A new seed means a new (reproducible) layout, as on mount.
      _random = math.Random(widget.seed);
      _bubbles = List.generate(
        widget.count,
        (_) => _spawn(_random.nextDouble()),
      );
      return;
    }
    if (oldWidget.speed != widget.speed ||
        oldWidget.maxRadius != widget.maxRadius) {
      // Speed and size are drawn per bubble at spawn: draw them again,
      // keeping every bubble where it is.
      _bubbles = [
        for (final b in _bubbles)
          _spawn(b.y)
            ..x = b.x
            ..wobble = b.wobble,
      ];
    }
    if (widget.count < _bubbles.length) {
      _bubbles = _bubbles.sublist(0, math.max(0, widget.count));
    } else if (widget.count > _bubbles.length) {
      _bubbles = [
        ..._bubbles,
        for (var i = _bubbles.length; i < widget.count; i++)
          _spawn(_random.nextDouble()),
      ];
    }
  }

  _Bubble _spawn(double y) => _Bubble(
    x: _random.nextDouble(),
    y: y,
    rise: widget.speed * (0.6 + _random.nextDouble() * 0.8),
    wobble: _random.nextDouble() * 2 * math.pi,
    radius: 3 + _random.nextDouble() * widget.maxRadius,
  );

  void _tick(Duration elapsed) {
    // Elapsed time includes time spent muted (e.g. TickerMode off). Clamp the
    // step so a long pause doesn't push every bubble past the top at once
    // and respawn them all in one row.
    final dt = math.min((elapsed - _last).inMicroseconds / 1e6, 0.1);
    _last = elapsed;
    for (final b in _bubbles) {
      b
        ..y -= b.rise * dt
        ..wobble += dt;
      if (b.y < -0.1) {
        b
          ..y = 1.1
          ..x = _random.nextDouble();
      }
    }
    _frame.value++;
  }

  @override
  void dispose() {
    _ticker.dispose();
    _frame.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: Stack(
        fit: StackFit.passthrough,
        children: [
          Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(
                painter: _BubblePainter(
                  _bubbles,
                  widget.color,
                  repaint: _frame,
                ),
              ),
            ),
          ),
          if (widget.child != null) widget.child!,
        ],
      ),
    );
  }
}

class _Bubble {
  _Bubble({
    required this.x,
    required this.y,
    required this.rise,
    required this.wobble,
    required this.radius,
  });
  double x;
  double y;
  double wobble;
  final double rise;
  final double radius;
}

class _BubblePainter extends CustomPainter {
  _BubblePainter(this.bubbles, this.color, {required Listenable repaint})
    : super(repaint: repaint);

  final List<_Bubble> bubbles;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final fill = Paint()..color = color;
    final stroke = Paint()
      ..color = color.withValues(alpha: color.a * 1.6)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    for (final b in bubbles) {
      final cx = (b.x + math.sin(b.wobble) * 0.03) * size.width;
      final cy = b.y * size.height;
      canvas
        ..drawCircle(Offset(cx, cy), b.radius, fill)
        ..drawCircle(Offset(cx, cy), b.radius, stroke);
    }
  }

  @override
  bool shouldRepaint(_BubblePainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.bubbles != bubbles;
}
