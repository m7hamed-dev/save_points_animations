import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import 'package:save_points_animations/src/core/fx_curves.dart';
import 'package:save_points_animations/src/core/fx_motion.dart';

/// A card whose [background] layer turns and swells each time [trigger]
/// changes, while the [child] (text, icons) stays still on top.
///
/// Each change adds [turnDegrees] (clockwise) to the target angle. Over
/// [duration] the layer turns toward it along [turnCurve] (a bit slower in
/// the first half: 56° of 125° at the midpoint), and scales from 1 to
/// [peakScale] at the midpoint and back, with [FxCurves.smoothStep] on each
/// half. A change mid-turn continues in the same direction from the current
/// angle, so the angle never goes backward and never jumps; it is folded
/// into `[0, 360)` only once at rest. The scale starts its new cycle from its
/// current value.
///
/// The layer is clipped to [borderRadius] and sized to the card's diagonal,
/// so no corner is ever uncovered at any angle. When [trigger] changes, the
/// new [background] cross-fades in over the first half of the turn.
///
/// Under reduced motion there is no turn and no scale: the new background
/// only cross-fades in over 150 ms.
///
/// ```dart
/// FxRotatingBackdrop(
///   trigger: _paletteIndex,
///   background: Blobs(palette: palettes[_paletteIndex]),
///   child: const Padding(
///     padding: EdgeInsets.all(24),
///     child: Text('30% off'),
///   ),
/// );
/// ```
class FxRotatingBackdrop extends StatefulWidget {
  /// Creates a card with a turning background layer.
  ///
  /// ```dart
  /// FxRotatingBackdrop(trigger: 0, background: bg, child: content);
  /// ```
  const FxRotatingBackdrop({
    super.key,
    required this.trigger,
    required this.background,
    required this.child,
    this.turnDegrees = 125,
    this.duration = const Duration(milliseconds: 2200),
    this.peakScale = 1.25,
    this.borderRadius = const BorderRadius.all(Radius.circular(20)),
  });

  /// Each change of this value adds one turn of [turnDegrees].
  final Object? trigger;

  /// The turning layer, laid out as a square the size of the card's
  /// diagonal.
  final Widget background;

  /// The content, which does not move. It sizes the card.
  final Widget child;

  /// How far each change turns the layer, in degrees (clockwise).
  final double turnDegrees;

  /// How long one turn takes.
  final Duration duration;

  /// The scale of the layer at the middle of a turn.
  final double peakScale;

  /// The corners the layer is clipped to.
  final BorderRadiusGeometry borderRadius;

  /// The angle curve of a turn: a smooth ease-in-out that is at 0.448
  /// (56° of 125°) at the halfway point, so the second half is slightly
  /// faster. It never decreases.
  static const Curve turnCurve = _TurnCurve();

  @override
  State<FxRotatingBackdrop> createState() => _FxRotatingBackdropState();
}

/// `smoothStep(t^k)` with `k` chosen so the value at `t = 0.5` is 56/125.
class _TurnCurve extends Curve {
  const _TurnCurve();

  static const double _k = 1.1038366234893469;

  @override
  double transformInternal(double t) =>
      FxCurves.smoothStep.transform(math.pow(t, _k).toDouble());
}

class _FxRotatingBackdropState extends State<FxRotatingBackdrop>
    with SingleTickerProviderStateMixin {
  static const _lightFade = Duration(milliseconds: 150);

  late final AnimationController _controller =
      AnimationController(vsync: this, duration: widget.duration)
        ..value = 1
        ..addStatusListener(_onStatus);

  double _from = 0;
  double _to = 0;
  double _scaleFrom = 1;
  bool _reduced = false;

  double get _t => _controller.value;

  double get _angle =>
      _from + (_to - _from) * FxRotatingBackdrop.turnCurve.transform(_t);

  double get _scale {
    final t = _t;
    if (t <= 0.5) {
      final e = FxCurves.smoothStep.transform(t / 0.5);
      return _scaleFrom + (widget.peakScale - _scaleFrom) * e;
    }
    final e = FxCurves.smoothStep.transform((t - 0.5) / 0.5);
    return widget.peakScale + (1 - widget.peakScale) * e;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduced = fxReduceMotion(context);
    if (_reduced && _controller.isAnimating) {
      // Settle where the turn was heading, without motion.
      _controller.value = 1;
    }
  }

  @override
  void didUpdateWidget(FxRotatingBackdrop oldWidget) {
    super.didUpdateWidget(oldWidget);
    _controller.duration = widget.duration;
    if (widget.trigger != oldWidget.trigger && !_reduced) {
      final angle = _angle;
      final scale = _controller.isAnimating ? _scale : 1.0;
      _from = angle;
      _to = _to + widget.turnDegrees;
      _scaleFrom = scale;
      _controller.forward(from: 0);
    }
  }

  void _onStatus(AnimationStatus status) {
    if (status != AnimationStatus.completed) return;
    // At rest: fold the accumulated angle back into [0, 360).
    final folded = _to % 360;
    _from = folded;
    _to = folded;
    _scaleFrom = 1;
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final fade = _reduced
        ? _lightFade
        : Duration(microseconds: widget.duration.inMicroseconds ~/ 2);
    final background = ExcludeSemantics(
      child: AnimatedSwitcher(
        duration: fade,
        switchInCurve: FxCurves.smoothStep,
        switchOutCurve: FxCurves.smoothStep,
        layoutBuilder: (current, previous) =>
            Stack(fit: StackFit.expand, children: [...previous, ?current]),
        child: KeyedSubtree(
          key: ValueKey<Object?>(widget.trigger),
          child: widget.background,
        ),
      ),
    );
    return ClipRRect(
      borderRadius: widget.borderRadius,
      child: Stack(
        children: [
          Positioned.fill(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final w = constraints.maxWidth;
                final h = constraints.maxHeight;
                final d = math.sqrt(w * w + h * h);
                return OverflowBox(
                  minWidth: d,
                  maxWidth: d,
                  minHeight: d,
                  maxHeight: d,
                  child: AnimatedBuilder(
                    animation: _controller,
                    child: RepaintBoundary(child: background),
                    builder: (context, child) {
                      final radians = _angle * math.pi / 180;
                      final scale = _controller.isAnimating ? _scale : 1.0;
                      return Transform(
                        alignment: Alignment.center,
                        transform: Matrix4.rotationZ(radians)
                          ..scaleByDouble(scale, scale, 1, 1),
                        child: child,
                      );
                    },
                  ),
                );
              },
            ),
          ),
          widget.child,
        ],
      ),
    );
  }
}
