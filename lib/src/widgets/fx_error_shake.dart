import 'package:flutter/widgets.dart';

import 'package:save_points_animations/src/core/fx_motion.dart';

/// Shakes [child] sideways through a fixed series of offsets each time
/// [trigger] changes — the "wrong code" nudge for a rejected input.
///
/// The offsets are keyframes spaced evenly over [duration] and joined
/// linearly, so the default `0, 7, −6, 5, −4, 3, −2, 0` px over 420ms puts
/// the child 7px right at 60ms, 6px left at 120ms and back home at 420ms.
/// A new trigger while shaking restarts the shake from its beginning. Only
/// the paint moves: layout, focus and the caret are untouched, so a wrapped
/// text field stays editable while it shakes.
///
/// The shake is symmetric, so it is the same under RTL and LTR. Under the OS
/// "reduce motion" setting nothing moves — pair the shake with a visible
/// message, as the motion alone carries no meaning.
///
/// ```dart
/// FxErrorShake(
///   trigger: errors, // bump on each rejected submit
///   child: TextField(onSubmitted: verify),
/// );
/// ```
class FxErrorShake extends StatefulWidget {
  const FxErrorShake({
    super.key,
    required this.trigger,
    required this.child,
    this.offsets = const [0, 7, -6, 5, -4, 3, -2, 0],
    this.duration = const Duration(milliseconds: 420),
    this.onAnimationEnd,
  });

  /// Changing this value starts (or restarts) the shake. Mounting does not
  /// shake.
  ///
  /// ```dart
  /// FxErrorShake(trigger: errors, child: field);
  /// ```
  final int trigger;

  /// The widget to shake.
  final Widget child;

  /// The horizontal offsets, in logical pixels (positive is right), visited
  /// at evenly spaced times over [duration]. Give at least two; should start
  /// and end at 0.
  ///
  /// ```dart
  /// FxErrorShake(trigger: errors, offsets: const [0, 10, -10, 0], child: f);
  /// ```
  final List<double> offsets;

  /// How long one shake takes. Defaults to 420ms.
  ///
  /// ```dart
  /// FxErrorShake(
  ///   trigger: errors,
  ///   duration: const Duration(milliseconds: 300),
  ///   child: field,
  /// );
  /// ```
  final Duration duration;

  /// Called when a shake finishes (not when it is restarted midway).
  ///
  /// ```dart
  /// FxErrorShake(trigger: errors, onAnimationEnd: log, child: field);
  /// ```
  final VoidCallback? onAnimationEnd;

  @override
  State<FxErrorShake> createState() => _FxErrorShakeState();
}

class _FxErrorShakeState extends State<FxErrorShake>
    with SingleTickerProviderStateMixin, FxMotionAware {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: widget.duration,
    value: 1,
  )..addStatusListener(_onStatus);

  void _onStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed) widget.onAnimationEnd?.call();
  }

  @override
  void didUpdateWidget(covariant FxErrorShake oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.duration != widget.duration) {
      _controller.duration = widget.duration;
    }
    if (oldWidget.trigger != widget.trigger && !reduceMotion) {
      _controller.forward(from: 0);
    }
  }

  @override
  void onReduceMotionChanged(bool reduceMotion) {
    if (!reduceMotion || !_controller.isAnimating) return;
    // Settle without reporting an end from inside the build.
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

  double _offsetAt(double t) {
    final offsets = widget.offsets;
    if (offsets.length < 2) return offsets.isEmpty ? 0 : offsets.first;
    final segments = offsets.length - 1;
    final x = t.clamp(0.0, 1.0) * segments;
    final i = x.floor().clamp(0, segments - 1);
    final local = x - i;
    return offsets[i] + (offsets[i + 1] - offsets[i]) * local;
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      child: widget.child,
      builder: (context, child) => Transform.translate(
        offset: Offset(_offsetAt(_controller.value), 0),
        child: child,
      ),
    );
  }
}
