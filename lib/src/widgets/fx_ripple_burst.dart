import 'package:flutter/widgets.dart';

import 'package:save_points_animations/src/core/fx_curves.dart';
import 'package:save_points_animations/src/core/fx_motion.dart';

/// Sends a one-off set of rings out from behind [child] each time [trigger]
/// changes — "this spot is selected" on a map pin, a confirm, a check-in.
///
/// Ring `i` starts `i × interval` after the trigger, grows from [fromScale]
/// to [toScale] times the child's size (eased with [FxCurves.glide]) and
/// fades linearly from [opacity] to nothing over [duration]. With the
/// defaults the three rings start at 0, 195 and 390ms and the last one is
/// gone at 1470ms; nothing is left afterwards. A new trigger clears the
/// rings in flight and starts one fresh set, so at most [rings] are ever
/// visible. The rings are painted behind the child and never take touches.
///
/// For a ring that keeps looping, use `FxPulse` instead. Under the OS
/// "reduce motion" setting no rings are drawn.
///
/// ```dart
/// FxRippleBurst(trigger: selections, child: const Icon(Icons.place));
/// ```
class FxRippleBurst extends StatefulWidget {
  const FxRippleBurst({
    super.key,
    required this.trigger,
    required this.child,
    this.color = const Color(0xFF448AFF),
    this.rings = 3,
    this.interval = const Duration(milliseconds: 195),
    this.duration = const Duration(milliseconds: 1080),
    this.fromScale = 0.94,
    this.toScale = 2.38,
    this.opacity = 0.85,
    this.strokeWidth = 2,
    this.onAnimationEnd,
  }) : assert(rings > 0),
       assert(opacity >= 0 && opacity <= 1);

  /// Changing this value sends out a set of rings. Mounting does not.
  ///
  /// ```dart
  /// FxRippleBurst(trigger: taps, child: pin);
  /// ```
  final int trigger;

  /// The widget the rings spread from.
  final Widget child;

  /// The rings' colour.
  ///
  /// ```dart
  /// FxRippleBurst(trigger: taps, color: scheme.primary, child: pin);
  /// ```
  final Color color;

  /// How many rings one trigger sends. Defaults to 3.
  ///
  /// ```dart
  /// FxRippleBurst(trigger: taps, rings: 2, child: pin);
  /// ```
  final int rings;

  /// The gap between the starts of neighbouring rings. Defaults to 195ms.
  ///
  /// ```dart
  /// FxRippleBurst(
  ///   trigger: taps,
  ///   interval: const Duration(milliseconds: 250),
  ///   child: pin,
  /// );
  /// ```
  final Duration interval;

  /// How long each ring lives. Defaults to 1080ms.
  ///
  /// ```dart
  /// FxRippleBurst(
  ///   trigger: taps,
  ///   duration: const Duration(milliseconds: 900),
  ///   child: pin,
  /// );
  /// ```
  final Duration duration;

  /// A ring's starting diameter, as a multiple of the child's shortest side.
  ///
  /// ```dart
  /// FxRippleBurst(trigger: taps, fromScale: 1, child: pin);
  /// ```
  final double fromScale;

  /// A ring's final diameter, as a multiple of the child's shortest side.
  ///
  /// ```dart
  /// FxRippleBurst(trigger: taps, toScale: 3, child: pin);
  /// ```
  final double toScale;

  /// A ring's starting opacity (it fades to 0). Defaults to 0.85.
  ///
  /// ```dart
  /// FxRippleBurst(trigger: taps, opacity: 0.6, child: pin);
  /// ```
  final double opacity;

  /// The rings' line width, in logical pixels.
  ///
  /// ```dart
  /// FxRippleBurst(trigger: taps, strokeWidth: 3, child: pin);
  /// ```
  final double strokeWidth;

  /// Called when the last ring of a set has faded (not when a set is cut
  /// short by a new trigger).
  ///
  /// ```dart
  /// FxRippleBurst(trigger: taps, onAnimationEnd: log, child: pin);
  /// ```
  final VoidCallback? onAnimationEnd;

  @override
  State<FxRippleBurst> createState() => _FxRippleBurstState();
}

class _FxRippleBurstState extends State<FxRippleBurst>
    with SingleTickerProviderStateMixin, FxMotionAware {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: _total,
    value: 1,
  )..addStatusListener(_onStatus);

  Duration get _total => widget.interval * (widget.rings - 1) + widget.duration;

  void _onStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed) widget.onAnimationEnd?.call();
  }

  @override
  void didUpdateWidget(covariant FxRippleBurst oldWidget) {
    super.didUpdateWidget(oldWidget);
    _controller.duration = _total;
    if (oldWidget.trigger != widget.trigger && !reduceMotion) {
      _controller.forward(from: 0);
    }
  }

  @override
  void onReduceMotionChanged(bool reduceMotion) {
    if (!reduceMotion || !_controller.isAnimating) return;
    // Clear the rings without reporting an end from inside the build.
    _controller
      ..removeStatusListener(_onStatus)
      ..value = 1
      ..addStatusListener(_onStatus);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      alignment: Alignment.center,
      clipBehavior: Clip.none,
      children: [
        Positioned.fill(
          child: IgnorePointer(
            child: CustomPaint(
              painter: _RingsPainter(
                animation: _controller,
                total: _total,
                interval: widget.interval,
                duration: widget.duration,
                rings: widget.rings,
                color: widget.color,
                fromScale: widget.fromScale,
                toScale: widget.toScale,
                opacity: widget.opacity,
                strokeWidth: widget.strokeWidth,
              ),
            ),
          ),
        ),
        widget.child,
      ],
    );
  }
}

class _RingsPainter extends CustomPainter {
  _RingsPainter({
    required this.animation,
    required this.total,
    required this.interval,
    required this.duration,
    required this.rings,
    required this.color,
    required this.fromScale,
    required this.toScale,
    required this.opacity,
    required this.strokeWidth,
  }) : super(repaint: animation);

  final Animation<double> animation;
  final Duration total;
  final Duration interval;
  final Duration duration;
  final int rings;
  final Color color;
  final double fromScale;
  final double toScale;
  final double opacity;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final life = duration.inMicroseconds;
    if (life <= 0) return;
    final elapsed = animation.value * total.inMicroseconds;
    final center = size.center(Offset.zero);
    final base = size.shortestSide / 2;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;
    for (var i = 0; i < rings; i++) {
      final t = (elapsed - interval.inMicroseconds * i) / life;
      if (t < 0 || t >= 1) continue;
      final scale =
          fromScale + (toScale - fromScale) * FxCurves.glide.transform(t);
      paint.color = color.withValues(alpha: color.a * opacity * (1 - t));
      canvas.drawCircle(center, base * scale, paint);
    }
  }

  @override
  bool shouldRepaint(_RingsPainter oldDelegate) =>
      oldDelegate.total != total ||
      oldDelegate.interval != interval ||
      oldDelegate.duration != duration ||
      oldDelegate.rings != rings ||
      oldDelegate.color != color ||
      oldDelegate.fromScale != fromScale ||
      oldDelegate.toScale != toScale ||
      oldDelegate.opacity != opacity ||
      oldDelegate.strokeWidth != strokeWidth;
}
