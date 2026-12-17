import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import 'package:save_points_animations/src/core/fx_curves.dart';
import 'package:save_points_animations/src/core/fx_motion.dart';

/// Swings [child] like a hanging bell, about the middle of its top edge,
/// each time [trigger] changes — e.g. when a notification arrives.
///
/// The swing visits [angles] (degrees, positive is clockwise) at evenly
/// spaced times over [duration], easing between each pair with [curve]. A
/// trigger that arrives mid-swing does not restart or stack it: the bell
/// finishes the swing it is in. The swing is physical, so it is not
/// mirrored under RTL. Under the OS "reduce motion" setting the bell stays
/// still.
///
/// ```dart
/// FxBellSwing(trigger: notifications, child: const Icon(Icons.notifications));
/// ```
class FxBellSwing extends StatefulWidget {
  const FxBellSwing({
    super.key,
    required this.trigger,
    required this.child,
    this.angles = const [0, 17, -12, 8, -5, 0],
    this.duration = const Duration(milliseconds: 490),
    this.curve = FxCurves.smoothStep,
    this.alignment = Alignment.topCenter,
  });

  /// Changing this value starts a swing (unless one is running). Mounting
  /// does not swing.
  ///
  /// ```dart
  /// FxBellSwing(trigger: unread, child: bell);
  /// ```
  final int trigger;

  /// The widget to swing.
  final Widget child;

  /// The angles, in degrees (positive is clockwise), visited at evenly
  /// spaced times. Give at least two; should start and end at 0.
  ///
  /// ```dart
  /// FxBellSwing(trigger: n, angles: const [0, 10, -10, 0], child: bell);
  /// ```
  final List<double> angles;

  /// How long one swing takes. Defaults to 490ms.
  ///
  /// ```dart
  /// FxBellSwing(
  ///   trigger: n,
  ///   duration: const Duration(milliseconds: 600),
  ///   child: bell,
  /// );
  /// ```
  final Duration duration;

  /// The easing between two neighbouring angles. Defaults to
  /// [FxCurves.smoothStep].
  ///
  /// ```dart
  /// FxBellSwing(trigger: n, curve: Curves.easeInOut, child: bell);
  /// ```
  final Curve curve;

  /// The pivot, relative to the child's box. Defaults to the middle of the
  /// top edge, where a bell hangs.
  ///
  /// ```dart
  /// FxBellSwing(trigger: n, alignment: Alignment.center, child: bell);
  /// ```
  final Alignment alignment;

  @override
  State<FxBellSwing> createState() => _FxBellSwingState();
}

class _FxBellSwingState extends State<FxBellSwing>
    with SingleTickerProviderStateMixin, FxMotionAware {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: widget.duration,
    value: 1,
  );

  @override
  void didUpdateWidget(covariant FxBellSwing oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.duration != widget.duration) {
      _controller.duration = widget.duration;
    }
    if (oldWidget.trigger != widget.trigger &&
        !reduceMotion &&
        !_controller.isAnimating) {
      _controller.forward(from: 0);
    }
  }

  @override
  void onReduceMotionChanged(bool reduceMotion) {
    if (reduceMotion) _controller.value = 1;
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  double _degreesAt(double t) {
    final angles = widget.angles;
    if (angles.length < 2) return angles.isEmpty ? 0 : angles.first;
    final segments = angles.length - 1;
    final x = t.clamp(0.0, 1.0) * segments;
    final i = x.floor().clamp(0, segments - 1);
    final local = widget.curve.transform((x - i).clamp(0.0, 1.0));
    return angles[i] + (angles[i + 1] - angles[i]) * local;
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      child: widget.child,
      builder: (context, child) => Transform.rotate(
        angle: _degreesAt(_controller.value) * math.pi / 180,
        alignment: widget.alignment,
        child: child,
      ),
    );
  }
}
