import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import 'package:save_points_animations/src/core/fx_curves.dart';
import 'package:save_points_animations/src/core/fx_motion.dart';

/// Flies temporary copies of widgets along an arc into a target — the
/// "added to cart" flourish, from a product to the cart icon.
///
/// Put one [FxFlyToTarget] around the screen (below a `Navigator` or other
/// [Overlay]) and launch flights with [FxFlyToTargetState.fly]:
///
/// ```dart
/// FxFlyToTarget(child: shopScreen);
///
/// // Later, from inside shopScreen:
/// FxFlyToTarget.of(context).fly(
///   from: productIconKey,
///   to: cartIconKey,
///   child: const Icon(Icons.coffee),
///   onArrive: () => setState(() => cartBadge++),
/// );
/// ```
///
/// The source stays where it is: a copy of [FxFlyToTargetState.fly]'s
/// `child`, sized like the source, is placed in the overlay over the
/// source's center and flown along a quadratic Bézier curve to the target's
/// center. The curve's midpoint rises [arcHeight] above the straight line
/// between the two. Over [duration] the copy turns by [rotation] degrees,
/// shrinks to [endScale] and, in the last fifth, fades out. The target's
/// position is re-read every frame, so the arc follows a target that moves
/// (scrolling, rotation). Flights are independent; leaving the screen
/// removes every copy at once. Copies are hidden from accessibility and
/// never take touches.
///
/// The flight is decoration only: count the action when it is accepted, not
/// when the copy lands. Under the OS "reduce motion" setting nothing flies;
/// `onArrive` runs right away.
class FxFlyToTarget extends StatefulWidget {
  const FxFlyToTarget({
    super.key,
    required this.child,
    this.arcHeight = 69,
    this.duration = const Duration(milliseconds: 720),
    this.rotation = -26,
    this.endScale = 0.2,
    this.arriveAt = const Duration(milliseconds: 600),
  });

  /// The subtree that launches flights.
  final Widget child;

  /// How far, in logical pixels, the middle of the arc rises above the
  /// middle of the straight line from source to target. Negative values
  /// dip below it.
  ///
  /// ```dart
  /// FxFlyToTarget(arcHeight: 100, child: screen);
  /// ```
  final double arcHeight;

  /// How long one flight takes. Defaults to 720ms.
  ///
  /// ```dart
  /// FxFlyToTarget(duration: const Duration(milliseconds: 600), child: s);
  /// ```
  final Duration duration;

  /// How far the copy turns on the way, in degrees; negative is
  /// counter-clockwise. Defaults to −26 (26° counter-clockwise).
  ///
  /// ```dart
  /// FxFlyToTarget(rotation: 0, child: screen);
  /// ```
  final double rotation;

  /// The copy's scale on arrival. Defaults to 0.2.
  ///
  /// ```dart
  /// FxFlyToTarget(endScale: 0.5, child: screen);
  /// ```
  final double endScale;

  /// When, into a flight, its `onArrive` callback runs — a little before the
  /// copy lands, so the target can react as it arrives. Defaults to 600ms.
  ///
  /// ```dart
  /// FxFlyToTarget(arriveAt: const Duration(milliseconds: 700), child: s);
  /// ```
  final Duration arriveAt;

  /// The nearest [FxFlyToTarget]'s state, to launch flights from.
  ///
  /// ```dart
  /// FxFlyToTarget.of(context).fly(from: a, to: b, child: icon);
  /// ```
  static FxFlyToTargetState of(BuildContext context) {
    final state = context.findAncestorStateOfType<FxFlyToTargetState>();
    assert(state != null, 'No FxFlyToTarget above this context.');
    return state!;
  }

  @override
  State<FxFlyToTarget> createState() => FxFlyToTargetState();
}

/// Launches flights for an [FxFlyToTarget]; get it with
/// [FxFlyToTarget.of].
///
/// ```dart
/// await FxFlyToTarget.of(context).fly(from: a, to: b, child: icon);
/// ```
class FxFlyToTargetState extends State<FxFlyToTarget>
    with TickerProviderStateMixin, FxMotionAware {
  final List<_Flight> _flights = <_Flight>[];

  /// Flies a copy of [child] from the center of the widget keyed [from] to
  /// the center of the widget keyed [to].
  ///
  /// [onArrive] runs once, [FxFlyToTarget.arriveAt] into the flight. The
  /// returned future completes when the copy is gone — when it lands, or
  /// when this widget leaves the tree (then [onArrive] does not run). If
  /// either key is not on screen, or motion is reduced, nothing flies:
  /// [onArrive] runs right away and the future completes.
  ///
  /// ```dart
  /// FxFlyToTarget.of(context).fly(
  ///   from: productKey,
  ///   to: cartKey,
  ///   child: const Icon(Icons.coffee),
  ///   onArrive: () => setState(() => shown++),
  /// );
  /// ```
  Future<void> fly({
    required GlobalKey from,
    required GlobalKey to,
    required Widget child,
    VoidCallback? onArrive,
  }) {
    final overlay = Overlay.maybeOf(context);
    final source = _box(from);
    final overlayBox = overlay?.context.findRenderObject();
    if (reduceMotion ||
        overlay == null ||
        source == null ||
        _box(to) == null ||
        overlayBox is! RenderBox) {
      onArrive?.call();
      return Future<void>.value();
    }
    final flight = _Flight(
      controller: AnimationController(vsync: this, duration: widget.duration),
      start: overlayBox.globalToLocal(
        source.localToGlobal(source.size.center(Offset.zero)),
      ),
      size: source.size,
      onArrive: onArrive,
    );
    flight.lastEnd = _targetCenter(to, overlayBox) ?? flight.start;
    final arriveAt = widget.duration.inMicroseconds == 0
        ? 1.0
        : (widget.arriveAt.inMicroseconds / widget.duration.inMicroseconds)
              .clamp(0.0, 1.0);
    flight.entry = OverlayEntry(
      builder: (context) => _FlightView(
        flight: flight,
        endOf: () => _targetCenter(to, overlayBox),
        arcHeight: widget.arcHeight,
        rotation: widget.rotation,
        endScale: widget.endScale,
        child: child,
      ),
    );
    flight.controller
      ..addListener(() {
        if (!flight.arrived && flight.controller.value >= arriveAt) {
          flight.arrived = true;
          flight.onArrive?.call();
        }
      })
      ..addStatusListener((status) {
        if (status == AnimationStatus.completed) _finish(flight);
      });
    _flights.add(flight);
    overlay.insert(flight.entry!);
    flight.controller.forward();
    return flight.done.future;
  }

  RenderBox? _box(GlobalKey key) {
    // Element.renderObject, not findRenderObject: the key's widget may be
    // leaving the tree in this very frame, and then reads as detached.
    final element = key.currentContext;
    final box = element is Element ? element.renderObject : null;
    return box is RenderBox && box.attached && box.hasSize ? box : null;
  }

  Offset? _targetCenter(GlobalKey key, RenderBox overlayBox) {
    final box = _box(key);
    if (box == null || !overlayBox.attached) return null;
    return overlayBox.globalToLocal(
      box.localToGlobal(box.size.center(Offset.zero)),
    );
  }

  void _finish(_Flight flight) {
    if (!_flights.remove(flight)) return;
    if (!flight.arrived) {
      flight.arrived = true;
      flight.onArrive?.call();
    }
    flight.entry?.remove();
    flight.entry?.dispose();
    flight.controller.dispose();
    flight.done.complete();
  }

  @override
  void dispose() {
    for (final flight in _flights) {
      flight.entry?.remove();
      flight.entry?.dispose();
      flight.controller.dispose();
      flight.done.complete();
    }
    _flights.clear();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class _Flight {
  _Flight({
    required this.controller,
    required this.start,
    required this.size,
    required this.onArrive,
  });

  final AnimationController controller;
  final Offset start;
  final Size size;
  final VoidCallback? onArrive;
  final Completer<void> done = Completer<void>();
  OverlayEntry? entry;
  bool arrived = false;

  /// The target's last known center, used if it leaves the screen.
  Offset lastEnd = Offset.zero;
}

class _FlightView extends StatelessWidget {
  const _FlightView({
    required this.flight,
    required this.endOf,
    required this.arcHeight,
    required this.rotation,
    required this.endScale,
    required this.child,
  });

  final _Flight flight;
  final Offset? Function() endOf;
  final double arcHeight;
  final double rotation;
  final double endScale;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final size = flight.size;
    return AnimatedBuilder(
      animation: flight.controller,
      child: IgnorePointer(
        child: ExcludeSemantics(
          child: SizedBox.fromSize(size: size, child: child),
        ),
      ),
      builder: (context, child) {
        final v = flight.controller.value;
        final end = flight.lastEnd = endOf() ?? flight.lastEnd;
        final p = FxCurves.glide.transform(v);
        final a = flight.start;
        // The control point sits twice the arc height above the chord's
        // middle, so the curve's own middle rises exactly arcHeight.
        final c = Offset(
          (a.dx + end.dx) / 2,
          (a.dy + end.dy) / 2 - 2 * arcHeight,
        );
        final q = 1 - p;
        final point = a * (q * q) + c * (2 * q * p) + end * (p * p);
        // Opaque for four fifths of the flight, then fades out.
        final opacity = v < 0.8 ? 1.0 : ((1 - v) / 0.2).clamp(0.0, 1.0);
        final scale = 1 + (endScale - 1) * p;
        return Positioned(
          left: point.dx - size.width / 2,
          top: point.dy - size.height / 2,
          width: size.width,
          height: size.height,
          child: Opacity(
            opacity: opacity,
            child: Transform(
              alignment: Alignment.center,
              transform: Matrix4.rotationZ(rotation * p * math.pi / 180)
                ..scaleByDouble(scale, scale, 1, 1),
              child: child,
            ),
          ),
        );
      },
    );
  }
}
