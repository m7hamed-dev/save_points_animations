import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';

import 'package:save_points_animations/src/core/fx_motion.dart';

/// Flip a card programmatically via [FxFlipCard.controller].
class FxFlipCardController {
  VoidCallback? _flip;

  void _attach(VoidCallback flip) => _flip = flip;

  void _detach(VoidCallback flip) {
    if (_flip == flip) _flip = null;
  }

  /// Toggle between the front and back faces.
  void flip() => _flip?.call();
}

/// A card that flips in 3D between [front] and [back].
///
/// Set [draggable] to tie the angle to a drag across the card: it follows
/// the finger and, on release, completes the turn past [dragThreshold] or
/// falls back. [durationFor] times each turn by the angle left to cover.
/// Exactly one face is built at a time, and the back is pre-rotated so its
/// text reads the right way round.
///
/// ```dart
/// FxFlipCard(
///   front: const Card(child: Center(child: Text('Tap me'))),
///   back: const Card(child: Center(child: Text('Hello!'))),
/// );
/// ```
class FxFlipCard extends StatefulWidget {
  const FxFlipCard({
    super.key,
    required this.front,
    required this.back,
    this.axis = Axis.horizontal,
    this.duration = const Duration(milliseconds: 450),
    this.curve = Curves.easeInOut,
    this.flipOnTap = true,
    this.controller,
    this.perspective = 0.001,
    this.draggable = false,
    this.dragThreshold = 0.24,
    this.durationFor,
  }) : assert(dragThreshold >= 0 && dragThreshold <= 1);

  final Widget front;
  final Widget back;
  final Axis axis;
  final Duration duration;
  final Curve curve;
  final bool flipOnTap;
  final FxFlipCardController? controller;

  /// Depth of the 3D perspective applied to the flip (matrix entry (3, 2)).
  /// Larger values exaggerate the fold; the default keeps the original look.
  final double perspective;

  /// Whether a drag along the flip direction turns the card with the finger
  /// (a full card width is half a turn). Off by default.
  ///
  /// ```dart
  /// FxFlipCard(draggable: true, front: front, back: back);
  /// ```
  final bool draggable;

  /// With [draggable], the share of the card's width (height for a vertical
  /// [axis]) a drag must cover for the release to complete the turn to the
  /// other face (default 0.24). A shorter drag falls back.
  ///
  /// ```dart
  /// FxFlipCard(draggable: true, dragThreshold: 0.3, front: f, back: b);
  /// ```
  final double dragThreshold;

  /// How long a turn takes for the degrees it still has to cover (0–180),
  /// for taps, the controller and drag releases. Null (the default) uses
  /// [duration] for a full flip, scaled to the angle left when [draggable].
  ///
  /// ```dart
  /// FxFlipCard(
  ///   durationFor: (degrees) =>
  ///       Duration(milliseconds: (310 + 2 * degrees).round()),
  ///   front: front,
  ///   back: back,
  /// );
  /// ```
  final Duration Function(double remainingDegrees)? durationFor;

  @override
  State<FxFlipCard> createState() => _FxFlipCardState();
}

class _FxFlipCardState extends State<FxFlipCard> with TickerProviderStateMixin {
  late final AnimationController _controller;

  /// The angle in degrees, -180 to 180, when the turn is tied to a drag or
  /// timed by [FxFlipCard.durationFor] ("linear" mode). 0 is the front;
  /// ±180 the back.
  late final AnimationController _angle = AnimationController.unbounded(
    vsync: this,
  );

  /// Fades the new face in under reduced motion (linear mode only).
  late final AnimationController _fade = AnimationController(
    vsync: this,
    value: 1,
    duration: const Duration(milliseconds: 150),
  );

  /// The face the card is turning to: 0, 180 or -180.
  double _target = 0;
  double _dragStart = 0;
  double _dragDelta = 0;

  bool get _linear => widget.draggable || widget.durationFor != null;

  bool get _reduceMotion => fxReduceMotion(context);

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: widget.duration);
    widget.controller?._attach(_flip);
  }

  @override
  void didUpdateWidget(covariant FxFlipCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.duration != widget.duration) {
      _controller.duration = widget.duration;
    }
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller?._detach(_flip);
      widget.controller?._attach(_flip);
    }
  }

  void _flip() {
    if (_linear) {
      final rtl = Directionality.maybeOf(context) == TextDirection.rtl;
      _turnTo(_target == 0 ? (rtl ? -180 : 180) : 0);
      return;
    }
    if (_controller.value < 0.5) {
      _controller.forward();
    } else {
      _controller.reverse();
    }
  }

  Duration _durationFor(double degrees) {
    final custom = widget.durationFor;
    if (custom != null) return custom(degrees);
    return widget.duration * (degrees / 180);
  }

  void _turnTo(double target) {
    _target = target;
    if (_reduceMotion) {
      _angle.value = target;
      _fade.forward(from: 0);
      return;
    }
    final remaining = (target - _angle.value).abs();
    if (remaining == 0) return;
    _angle.animateTo(
      target,
      duration: _durationFor(remaining),
      curve: widget.curve,
    );
  }

  double get _extent {
    final size = context.size;
    if (size == null) return 1;
    final extent = widget.axis == Axis.horizontal ? size.width : size.height;
    return extent <= 0 ? 1 : extent;
  }

  void _dragStarted(DragStartDetails _) {
    _angle.stop();
    _dragStart = _angle.value;
    _dragDelta = 0;
  }

  void _dragUpdated(DragUpdateDetails d) {
    _dragDelta += d.primaryDelta ?? 0;
    // A vertical flip turns the other way for the same finger direction.
    final sign = widget.axis == Axis.horizontal ? 1 : -1;
    if (_reduceMotion) return;
    final lo = (_dragStart - 180).clamp(-180.0, 180.0);
    final hi = (_dragStart + 180).clamp(-180.0, 180.0);
    _angle.value = (_dragStart + sign * _dragDelta / _extent * 180).clamp(
      lo,
      hi,
    );
  }

  void _dragEnded(DragEndDetails _) {
    final sign = widget.axis == Axis.horizontal ? 1 : -1;
    if (_dragDelta.abs() > widget.dragThreshold * _extent) {
      final step = _dragDelta.sign * sign * 180;
      _turnTo((_target + step).clamp(-180.0, 180.0));
    } else {
      _turnTo(_target);
    }
  }

  @override
  void dispose() {
    widget.controller?._detach(_flip);
    _angle.dispose();
    _fade.dispose();
    _controller.dispose();
    super.dispose();
  }

  Widget _face(double angle) {
    final showFront = angle.abs() < math.pi / 2;
    final matrix = Matrix4.identity()..setEntry(3, 2, widget.perspective);
    if (widget.axis == Axis.horizontal) {
      matrix.rotateY(angle);
    } else {
      matrix.rotateX(angle);
    }
    Widget face;
    if (showFront) {
      face = widget.front;
    } else {
      // Un-mirror the back face by pre-rotating it 180°.
      final correction = Matrix4.identity();
      if (widget.axis == Axis.horizontal) {
        correction.rotateY(math.pi);
      } else {
        correction.rotateX(math.pi);
      }
      face = Transform(
        transform: correction,
        alignment: Alignment.center,
        child: widget.back,
      );
    }
    return Transform(
      transform: matrix,
      alignment: Alignment.center,
      child: KeyedSubtree(key: ValueKey<bool>(showFront), child: face),
    );
  }

  Widget _buildLinear() {
    final horizontal = widget.axis == Axis.horizontal;
    final drag = widget.draggable;
    return RepaintBoundary(
      child: GestureDetector(
        onTap: widget.flipOnTap ? _flip : null,
        // The angle follows the finger from where it landed.
        dragStartBehavior: DragStartBehavior.down,
        onHorizontalDragStart: drag && horizontal ? _dragStarted : null,
        onHorizontalDragUpdate: drag && horizontal ? _dragUpdated : null,
        onHorizontalDragEnd: drag && horizontal ? _dragEnded : null,
        onVerticalDragStart: drag && !horizontal ? _dragStarted : null,
        onVerticalDragUpdate: drag && !horizontal ? _dragUpdated : null,
        onVerticalDragEnd: drag && !horizontal ? _dragEnded : null,
        child: AnimatedBuilder(
          animation: Listenable.merge([_angle, _fade]),
          builder: (context, _) {
            final face = _face(_angle.value * math.pi / 180);
            return _fade.value >= 1
                ? face
                : Opacity(opacity: _fade.value, child: face);
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_linear) return _buildLinear();
    return RepaintBoundary(
      child: GestureDetector(
        onTap: widget.flipOnTap ? _flip : null,
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) {
            final t = widget.curve.transform(_controller.value);
            final angle = t * math.pi;
            final showFront = angle <= math.pi / 2;
            final matrix = Matrix4.identity()
              ..setEntry(3, 2, widget.perspective);
            if (widget.axis == Axis.horizontal) {
              matrix.rotateY(angle);
            } else {
              matrix.rotateX(angle);
            }

            Widget face;
            if (showFront) {
              face = widget.front;
            } else {
              // Un-mirror the back face by pre-rotating it 180°.
              final correction = Matrix4.identity();
              if (widget.axis == Axis.horizontal) {
                correction.rotateY(math.pi);
              } else {
                correction.rotateX(math.pi);
              }
              face = Transform(
                transform: correction,
                alignment: Alignment.center,
                child: widget.back,
              );
            }

            return Transform(
              transform: matrix,
              alignment: Alignment.center,
              child: face,
            );
          },
        ),
      ),
    );
  }
}
