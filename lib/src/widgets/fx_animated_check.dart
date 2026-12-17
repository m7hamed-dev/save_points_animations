import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

/// A success indicator that draws a circle then a checkmark stroke-by-stroke.
///
/// ```dart
/// FxAnimatedCheck(color: Colors.green, size: 72);
/// ```
///
/// The check always draws its short stroke first, then the long one. To draw
/// only the mark (e.g. over your own success circle) after a short delay, and
/// redraw it on demand:
///
/// ```dart
/// FxAnimatedCheck(
///   showCircle: false,
///   delay: const Duration(milliseconds: 140),
///   duration: const Duration(milliseconds: 640),
///   curve: FxCurves.glide,
///   trigger: redraws, // bump to redraw
///   onAnimationEnd: () => setState(() => drawn = true),
/// );
/// ```
///
/// Under the OS "reduce motion" setting the finished mark shows at once.
class FxAnimatedCheck extends StatefulWidget {
  const FxAnimatedCheck({
    super.key,
    this.size = 64,
    this.color = const Color(0xFF43A047),
    this.strokeWidth = 4,
    this.autoPlay = true,
    this.play,
    this.duration = const Duration(milliseconds: 700),
    this.delay = Duration.zero,
    this.showCircle = true,
    this.curve = Curves.easeOut,
    this.trigger,
    this.onAnimationEnd,
  });

  final double size;
  final Color color;
  final double strokeWidth;
  final bool autoPlay;

  /// Optional replay trigger. Each time this flips from `false` to `true` the
  /// draw-in animation restarts from the beginning. Leave `null` to rely on
  /// [autoPlay] alone.
  final bool? play;

  /// How long the drawing takes, not counting [delay].
  final Duration duration;

  /// How long to wait, each time the animation starts, before drawing
  /// begins. Defaults to none.
  ///
  /// ```dart
  /// FxAnimatedCheck(delay: const Duration(milliseconds: 140));
  /// ```
  final Duration delay;

  /// Whether to draw the outline circle before the mark. Defaults to `true`;
  /// with `false` the whole [duration] draws the mark.
  ///
  /// ```dart
  /// FxAnimatedCheck(showCircle: false);
  /// ```
  final bool showCircle;

  /// The easing of the drawn length along the path. Defaults to
  /// [Curves.easeOut].
  ///
  /// ```dart
  /// FxAnimatedCheck(curve: FxCurves.glide);
  /// ```
  final Curve curve;

  /// Another replay trigger: whenever this value changes, the animation
  /// restarts from the beginning (delay included) — even mid-draw.
  ///
  /// ```dart
  /// FxAnimatedCheck(trigger: redraws);
  /// ```
  final int? trigger;

  /// Called each time the drawing finishes (also when reduced motion shows
  /// it finished at once). Purely visual: never tie an operation to it.
  ///
  /// ```dart
  /// FxAnimatedCheck(onAnimationEnd: () => setState(() => drawn = true));
  /// ```
  final VoidCallback? onAnimationEnd;

  @override
  State<FxAnimatedCheck> createState() => _FxAnimatedCheckState();
}

class _FxAnimatedCheckState extends State<FxAnimatedCheck>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  Duration get _total => widget.delay + widget.duration;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: _total)
      ..addStatusListener(_onStatus);
    if (widget.autoPlay) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _start();
      });
    }
  }

  void _onStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed) widget.onAnimationEnd?.call();
  }

  void _start() {
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      _controller.value = 1;
    } else {
      _controller.forward(from: 0);
    }
  }

  @override
  void didUpdateWidget(covariant FxAnimatedCheck oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.duration != widget.duration ||
        oldWidget.delay != widget.delay) {
      _controller.duration = _total;
    }
    final replay =
        (widget.play == true && oldWidget.play != true) ||
        widget.trigger != oldWidget.trigger;
    if (replay) {
      if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
        // Jumping to the end would complete the controller synchronously,
        // inside this build: report the end after the frame instead.
        _controller
          ..removeStatusListener(_onStatus)
          ..value = 1
          ..addStatusListener(_onStatus);
        if (widget.onAnimationEnd != null) {
          SchedulerBinding.instance.addPostFrameCallback((_) {
            if (mounted) widget.onAnimationEnd?.call();
          });
        }
      } else {
        _controller.forward(from: 0);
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
    final total = _total.inMicroseconds;
    return RepaintBoundary(
      child: SizedBox.square(
        dimension: widget.size,
        child: CustomPaint(
          painter: _CheckPainter(
            animation: _controller,
            color: widget.color,
            strokeWidth: widget.strokeWidth,
            delayFraction: total == 0 ? 0 : widget.delay.inMicroseconds / total,
            curve: widget.curve,
            showCircle: widget.showCircle,
          ),
        ),
      ),
    );
  }
}

class _CheckPainter extends CustomPainter {
  _CheckPainter({
    required this.animation,
    required this.color,
    required this.strokeWidth,
    required this.delayFraction,
    required this.curve,
    required this.showCircle,
  }) : super(repaint: animation);

  final Animation<double> animation;
  final Color color;
  final double strokeWidth;

  /// The share of the controller's run spent waiting before drawing.
  final double delayFraction;
  final Curve curve;
  final bool showCircle;

  @override
  void paint(Canvas canvas, Size size) {
    final raw = delayFraction <= 0
        ? animation.value
        : ((animation.value - delayFraction) / (1 - delayFraction)).clamp(
            0.0,
            1.0,
          );
    final progress = curve.transform(raw);
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final center = size.center(Offset.zero);
    final radius = size.shortestSide / 2 - strokeWidth;

    // Circle draws over the first 60% of the animation.
    final circleEnd = showCircle ? 0.6 : 0.0;
    if (showCircle) {
      final circleT = (progress / circleEnd).clamp(0.0, 1.0);
      if (circleT > 0) {
        canvas.drawArc(
          Rect.fromCircle(center: center, radius: radius),
          -math.pi / 2,
          2 * math.pi * circleT,
          false,
          paint,
        );
      }
    }

    // Checkmark draws over the rest: short stroke first, then the long one.
    final checkT = ((progress - circleEnd) / (1 - circleEnd)).clamp(0.0, 1.0);
    if (checkT > 0) {
      final path = Path()
        ..moveTo(size.width * 0.28, size.height * 0.52)
        ..lineTo(size.width * 0.44, size.height * 0.68)
        ..lineTo(size.width * 0.72, size.height * 0.34);
      final drawn = Path();
      for (final metric in path.computeMetrics()) {
        drawn.addPath(
          metric.extractPath(0, metric.length * checkT),
          Offset.zero,
        );
      }
      canvas.drawPath(drawn, paint);
    }
  }

  @override
  bool shouldRepaint(_CheckPainter oldDelegate) =>
      oldDelegate.color != color ||
      oldDelegate.strokeWidth != strokeWidth ||
      oldDelegate.delayFraction != delayFraction ||
      oldDelegate.curve != curve ||
      oldDelegate.showCircle != showCircle;
}
