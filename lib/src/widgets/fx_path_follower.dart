import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'package:save_points_animations/src/core/fx_curves.dart';
import 'package:save_points_animations/src/core/fx_motion.dart';
import 'package:save_points_animations/src/core/fx_motion_specs.dart';
import 'package:save_points_animations/src/widgets/fx_focusable.dart';

/// A marker that travels along a curved route through ordered stations — an
/// order-tracking map ("received → prepared → out for delivery → arrived").
///
/// The route is a chain of connected cubic Béziers through [stations]. The
/// marker moves by **arc length**, turns with the route's tangent (mirroring
/// instead of flipping upside down when the route heads left), and the
/// travelled part is drawn in [color]. Tapping a station (or pressing Enter
/// on it) asks the app to go there through [onStationSelected]; when the app
/// updates [station], the marker travels over
/// [durationFor]`(f)` = 370 + 2600·f ms, where `f` is the share of the route
/// to cover. The marker can also be dragged: it snaps to the nearest point of
/// the route, and dragging back un-colours the travelled part.
///
/// [onStationReached] reports the current stage — the last station the
/// marker has passed — whenever it changes, in either direction.
///
/// ```dart
/// FxPathFollower(
///   station: stage,
///   onStationSelected: (i) => setState(() => stage = i),
///   onStationReached: (i) => setState(() => label = names[i]),
/// );
/// ```
class FxPathFollower extends StatefulWidget {
  /// Creates a path follower resting at [station].
  ///
  /// ```dart
  /// FxPathFollower(station: 0, onStationSelected: print);
  /// ```
  const FxPathFollower({
    super.key,
    required this.station,
    this.onStationSelected,
    this.onStationReached,
    this.stations = defaultStations,
    this.stationLabels,
    this.traveler,
    this.color = const Color(0xFF1E9E6A),
    this.trackColor = const Color(0x401E9E6A),
    this.strokeWidth = 6,
  }) : assert(stations.length >= 2, 'A route needs at least two stations.'),
       assert(station >= 0 && station < stations.length);

  /// The station the marker travels to and rests at, owned by the app.
  ///
  /// ```dart
  /// FxPathFollower(station: 2);
  /// ```
  final int station;

  /// Called when the user taps a station or activates it with the keyboard.
  /// Update [station] in response to move the marker there. `null` makes the
  /// follower read-only (no taps, no drag).
  ///
  /// ```dart
  /// FxPathFollower(station: s, onStationSelected: (i) => setState(() => s = i));
  /// ```
  final ValueChanged<int>? onStationSelected;

  /// Called whenever the current stage — the last station the marker has
  /// passed — changes, moving forward or back, by travel or by drag.
  ///
  /// ```dart
  /// FxPathFollower(station: s, onStationReached: (i) => debugPrint('$i'));
  /// ```
  final ValueChanged<int>? onStationReached;

  /// The stations, in route order, as fractions of the widget's size
  /// (`Offset(0, 0)` is the top-left corner, `Offset(1, 1)` the
  /// bottom-right). The route is a fixed illustration, so it is not mirrored
  /// in right-to-left layouts.
  ///
  /// ```dart
  /// FxPathFollower(station: 0, stations: const [Offset(0.1, 0.5), Offset(0.9, 0.5)]);
  /// ```
  final List<Offset> stations;

  /// Screen-reader names of the stations, one per entry in [stations].
  ///
  /// ```dart
  /// FxPathFollower(station: 0, stationLabels: const ['Received', 'Prepared', 'Out', 'Arrived']);
  /// ```
  final List<String>? stationLabels;

  /// What travels along the route, drawn facing right (it is turned to the
  /// route's direction). Defaults to an arrow-head marker.
  ///
  /// ```dart
  /// FxPathFollower(station: 0, traveler: const Text('🚲'));
  /// ```
  final Widget? traveler;

  /// The colour of the travelled part, reached stations and the default
  /// marker.
  ///
  /// ```dart
  /// FxPathFollower(station: 0, color: const Color(0xFF1565C0));
  /// ```
  final Color color;

  /// The colour of the part of the route still ahead.
  ///
  /// ```dart
  /// FxPathFollower(station: 0, trackColor: const Color(0x33000000));
  /// ```
  final Color trackColor;

  /// The route's stroke width.
  ///
  /// ```dart
  /// FxPathFollower(station: 0, strokeWidth: 4);
  /// ```
  final double strokeWidth;

  /// Four stations on a gentle S-shaped route.
  static const List<Offset> defaultStations = [
    Offset(0.06, 0.82),
    Offset(0.36, 0.22),
    Offset(0.64, 0.78),
    Offset(0.94, 0.18),
  ];

  /// The fixed part of a travel's duration.
  static const Duration baseTravelDuration = Duration(milliseconds: 370);

  /// The extra duration of a travel across the whole route.
  static const Duration fullTravelDuration = Duration(milliseconds: 2600);

  /// How long a travel covering the fraction [f] (0…1) of the route's length
  /// takes: `370 + 2600 × f` ms.
  ///
  /// ```dart
  /// FxPathFollower.durationFor(2 / 3); // ≈ 2103 ms
  /// ```
  static Duration durationFor(double f) => Duration(
    microseconds:
        baseTravelDuration.inMicroseconds +
        (fullTravelDuration.inMicroseconds * f.clamp(0.0, 1.0)).round(),
  );

  @override
  State<FxPathFollower> createState() => _FxPathFollowerState();
}

/// The route geometry of an [FxPathFollower] laid out in [size]: a smooth
/// chain of cubic Béziers (Catmull-Rom tangents) through [stations] given as
/// fractions of the size, inset by [inset] so the marker stays inside.
@visibleForTesting
FxRoute fxPathFollowerRoute(
  List<Offset> stations,
  Size size, {
  double inset = 28,
}) {
  final w = math.max(0.0, size.width - inset * 2);
  final h = math.max(0.0, size.height - inset * 2);
  final pts = [
    for (final s in stations) Offset(inset + s.dx * w, inset + s.dy * h),
  ];
  return FxRoute._(pts);
}

/// A route's path, its arc-length metric, and where its stations fall along
/// it. Built by [fxPathFollowerRoute].
@visibleForTesting
class FxRoute {
  FxRoute._(this.points) {
    final path = Path()..moveTo(points.first.dx, points.first.dy);
    final stops = <double>[0];
    var total = 0.0;
    Offset at(int i) => points[i.clamp(0, points.length - 1)];
    for (var i = 0; i < points.length - 1; i++) {
      final p0 = at(i - 1), p1 = at(i), p2 = at(i + 1), p3 = at(i + 2);
      final c1 = p1 + (p2 - p0) / 6;
      final c2 = p2 - (p3 - p1) / 6;
      path.cubicTo(c1.dx, c1.dy, c2.dx, c2.dy, p2.dx, p2.dy);
      final segment = Path()
        ..moveTo(p1.dx, p1.dy)
        ..cubicTo(c1.dx, c1.dy, c2.dx, c2.dy, p2.dx, p2.dy);
      for (final m in segment.computeMetrics()) {
        total += m.length;
      }
      stops.add(total);
    }
    this.path = path;
    final metrics = path.computeMetrics().toList();
    metric = metrics.isEmpty ? null : metrics.first;
    length = metric?.length ?? 0;
    stationFractions = [
      for (final s in stops) total == 0 ? 0.0 : (s / total).clamp(0.0, 1.0),
    ];
    // Samples every 2 px for nearest-point search.
    final n = math.max(1, (length / 2).ceil());
    _samples = [
      for (var i = 0; i <= n; i++)
        metric?.getTangentForOffset(length * i / n)?.position ?? points.first,
    ];
  }

  /// The station centres, in local coordinates.
  final List<Offset> points;

  /// The whole route.
  late final Path path;

  /// The route's arc-length metric (`null` for a degenerate route).
  late final ui.PathMetric? metric;

  /// The route's total length, in logical pixels.
  late final double length;

  /// Where each station falls along the route, as a fraction of [length].
  late final List<double> stationFractions;

  late final List<Offset> _samples;

  /// The point and direction at fraction [p] of the route.
  ui.Tangent? tangentAt(double p) =>
      metric?.getTangentForOffset(length * p.clamp(0.0, 1.0));

  /// The fraction of the route whose point is nearest to [target]: a search
  /// over samples cached every 2 px, refined locally.
  double nearestFraction(Offset target) {
    if (length == 0) return 0;
    var best = 0;
    var bestD = double.infinity;
    for (var i = 0; i < _samples.length; i++) {
      final d = (_samples[i] - target).distanceSquared;
      if (d < bestD) {
        bestD = d;
        best = i;
      }
    }
    final step = length / (_samples.length - 1);
    var s = best * step;
    var lo = math.max(0.0, s - step), hi = math.min(length, s + step);
    for (var k = 0; k < 24; k++) {
      final a = lo + (hi - lo) / 3, b = hi - (hi - lo) / 3;
      final da =
          (metric!.getTangentForOffset(a)!.position - target).distanceSquared;
      final db =
          (metric!.getTangentForOffset(b)!.position - target).distanceSquared;
      if (da < db) {
        hi = b;
      } else {
        lo = a;
      }
    }
    s = (lo + hi) / 2;
    return s / length;
  }

  /// The current stage at fraction [p]: the last station at or before it.
  int stageAt(double p) {
    var stage = 0;
    for (var i = 0; i < stationFractions.length; i++) {
      if (p >= stationFractions[i] - 1e-6) stage = i;
    }
    return stage;
  }
}

class _FxPathFollowerState extends State<FxPathFollower>
    with TickerProviderStateMixin {
  static const double _markerSize = 44;

  late final AnimationController _travel = AnimationController(vsync: this)
    ..addListener(_onTravelTick);
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: FxMotionSpecs.pulseDuration,
    value: 1,
  );

  /// Position along the route, as a fraction of its length.
  final ValueNotifier<double> _p = ValueNotifier<double>(-1);
  final ValueNotifier<int> _pulseStation = ValueNotifier<int>(-1);

  FxRoute? _route;
  Size? _routeSize;
  List<Offset>? _routeStations;

  int _stage = 0;
  double _from = 0;
  double _to = 0;
  int? _target;

  @override
  void initState() {
    super.initState();
    _stage = widget.station;
  }

  @override
  void didUpdateWidget(FxPathFollower oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.station != widget.station) _travelTo(widget.station);
  }

  @override
  void dispose() {
    _travel.dispose();
    _pulse.dispose();
    _p.dispose();
    _pulseStation.dispose();
    super.dispose();
  }

  FxRoute _routeFor(Size size) {
    if (_route == null ||
        _routeSize != size ||
        !listEquals(_routeStations, widget.stations)) {
      _route = fxPathFollowerRoute(widget.stations, size);
      _routeSize = size;
      _routeStations = widget.stations;
      if (_p.value < 0) {
        _p.value = _route!.stationFractions[widget.station];
      }
    }
    return _route!;
  }

  void _setProgress(double p) {
    _p.value = p.clamp(0.0, 1.0);
    final route = _route;
    if (route == null) return;
    final stage = route.stageAt(_p.value);
    if (stage != _stage) {
      final forward = stage > _stage;
      _stage = stage;
      if (forward) _pulseAt(stage);
      _report(stage);
    }
  }

  /// Reports a stage change; a change made while building (e.g. a jump
  /// under reduced motion from [didUpdateWidget]) is reported after the
  /// frame, so the app may call `setState` in response.
  void _report(int stage) {
    final phase = SchedulerBinding.instance.schedulerPhase;
    if (phase != SchedulerPhase.persistentCallbacks) {
      widget.onStationReached?.call(stage);
      return;
    }
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.onStationReached?.call(stage);
    });
  }

  void _pulseAt(int station) {
    if (fxReduceMotion(context)) return;
    _pulseStation.value = station;
    _pulse.forward(from: 0);
  }

  void _travelTo(int station) {
    final route = _route;
    if (route == null) return;
    final to = route.stationFractions[station];
    _travel.stop();
    if (fxReduceMotion(context) || (to - _p.value).abs() < 1e-9) {
      _setProgress(to);
      _target = null;
      return;
    }
    _from = _p.value;
    _to = to;
    _target = station;
    _travel.duration = FxPathFollower.durationFor((_to - _from).abs());
    _travel.forward(from: 0).whenCompleteOrCancel(() {
      if (!mounted || _target != station || _travel.value < 1) return;
      _target = null;
      if (_stage == station) _pulseAt(station);
    });
  }

  void _onTravelTick() {
    final t = FxCurves.glide.transform(_travel.value);
    _setProgress(_from + (_to - _from) * t);
  }

  void _select(int station) {
    final onSelected = widget.onStationSelected;
    if (onSelected == null) return;
    onSelected(station);
    // The app already rests here (e.g. after a drag): nothing will change,
    // so go back to the station now.
    if (station == widget.station) _travelTo(station);
  }

  void _dragTo(Offset global) {
    final box = context.findRenderObject() as RenderBox?;
    final route = _route;
    if (box == null || route == null) return;
    _setProgress(route.nearestFraction(box.globalToLocal(global)));
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.hasBoundedWidth ? constraints.maxWidth : 320.0;
        final h = constraints.hasBoundedHeight
            ? constraints.maxHeight
            : w * 0.6;
        final size = constraints.constrain(Size(w, h));
        final route = _routeFor(size);
        return SizedBox.fromSize(
          size: size,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(
                child: RepaintBoundary(
                  child: CustomPaint(
                    painter: _RoutePainter(
                      route: route,
                      progress: _p,
                      pulse: _pulse,
                      pulseStation: _pulseStation,
                      color: widget.color,
                      trackColor: widget.trackColor,
                      strokeWidth: widget.strokeWidth,
                    ),
                  ),
                ),
              ),
              ..._stations(route),
              _marker(route),
            ],
          ),
        );
      },
    );
  }

  List<Widget> _stations(FxRoute route) {
    final interactive = widget.onStationSelected != null;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return [
      Positioned.fill(
        child: FocusTraversalGroup(
          policy: OrderedTraversalPolicy(),
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              for (var i = 0; i < route.points.length; i++)
                Positioned(
                  left: route.points[i].dx - 22,
                  top: route.points[i].dy - 22,
                  width: 44,
                  height: 44,
                  child: FocusTraversalOrder(
                    order: NumericFocusOrder(i.toDouble()),
                    child: Semantics(
                      button: interactive,
                      selected: i == widget.station,
                      label:
                          widget.stationLabels != null &&
                              i < widget.stationLabels!.length
                          ? widget.stationLabels![i]
                          : '${i + 1}',
                      child: FxFocusableControl(
                        enabled: interactive,
                        onActivate: () => _select(i),
                        shortcuts: {
                          SingleActivator(
                            rtl
                                ? LogicalKeyboardKey.arrowLeft
                                : LogicalKeyboardKey.arrowRight,
                          ): const NextFocusIntent(),
                          SingleActivator(
                            rtl
                                ? LogicalKeyboardKey.arrowRight
                                : LogicalKeyboardKey.arrowLeft,
                          ): const PreviousFocusIntent(),
                          const SingleActivator(LogicalKeyboardKey.arrowDown):
                              const NextFocusIntent(),
                          const SingleActivator(LogicalKeyboardKey.arrowUp):
                              const PreviousFocusIntent(),
                        },
                        actions: {
                          NextFocusIntent: NextFocusAction(),
                          PreviousFocusIntent: PreviousFocusAction(),
                        },
                        builder: (context, showFocus) => GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: interactive ? () => _select(i) : null,
                          child: FxFocusRing(
                            visible: showFocus,
                            color: widget.color,
                            circle: true,
                            child: const SizedBox.expand(),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    ];
  }

  Widget _marker(FxRoute route) {
    final interactive = widget.onStationSelected != null;
    final traveler = ExcludeSemantics(
      child: widget.traveler ?? _DefaultTraveler(color: widget.color),
    );
    return ValueListenableBuilder<double>(
      valueListenable: _p,
      child: traveler,
      builder: (context, p, child) {
        final tangent = route.tangentAt(math.max(0, p));
        final pos = tangent?.position ?? route.points.first;
        // Tangent.angle is counter-clockwise; the screen turns clockwise.
        final heading = tangent == null
            ? 0.0
            : math.atan2(tangent.vector.dy, tangent.vector.dx);
        final leftward = math.cos(heading) < 0;
        final turn = leftward ? heading - math.pi : heading;
        return Positioned(
          left: pos.dx - _markerSize / 2,
          top: pos.dy - _markerSize / 2,
          width: _markerSize,
          height: _markerSize,
          child: GestureDetector(
            key: const ValueKey('fx-path-follower-marker'),
            behavior: HitTestBehavior.opaque,
            onPanStart: interactive
                ? (d) {
                    _travel.stop();
                    _target = null;
                    _dragTo(d.globalPosition);
                  }
                : null,
            onPanUpdate: interactive ? (d) => _dragTo(d.globalPosition) : null,
            child: Transform(
              alignment: Alignment.center,
              transform: Matrix4.rotationZ(turn)
                ..scaleByDouble(leftward ? -1.0 : 1.0, 1.0, 1.0, 1.0),
              child: Center(child: child),
            ),
          ),
        );
      },
    );
  }
}

class _DefaultTraveler extends StatelessWidget {
  const _DefaultTraveler({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 30,
      height: 30,
      child: CustomPaint(painter: _ArrowPainter(color)),
    );
  }
}

class _ArrowPainter extends CustomPainter {
  _ArrowPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2;
    canvas.drawCircle(c, r, Paint()..color = color);
    final head = Path()
      ..moveTo(c.dx + r * 0.55, c.dy)
      ..lineTo(c.dx - r * 0.35, c.dy - r * 0.45)
      ..lineTo(c.dx - r * 0.12, c.dy)
      ..lineTo(c.dx - r * 0.35, c.dy + r * 0.45)
      ..close();
    canvas.drawPath(head, Paint()..color = const Color(0xFFFFFFFF));
  }

  @override
  bool shouldRepaint(_ArrowPainter old) => old.color != color;
}

class _RoutePainter extends CustomPainter {
  _RoutePainter({
    required this.route,
    required this.progress,
    required this.pulse,
    required this.pulseStation,
    required this.color,
    required this.trackColor,
    required this.strokeWidth,
  }) : super(repaint: Listenable.merge([progress, pulse]));

  final FxRoute route;
  final ValueListenable<double> progress;
  final Animation<double> pulse;
  final ValueListenable<int> pulseStation;
  final Color color;
  final Color trackColor;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(route.path, stroke..color = trackColor);
    final p = math.max(0.0, progress.value);
    final metric = route.metric;
    if (metric != null && p > 0) {
      canvas.drawPath(
        metric.extractPath(0, route.length * p),
        stroke..color = color,
      );
    }
    for (var i = 0; i < route.points.length; i++) {
      final reached = p >= route.stationFractions[i] - 1e-6;
      var scale = 1.0;
      if (i == pulseStation.value && pulse.value < 1) {
        scale = FxMotionSpecs.pulseScale.transform(pulse.value);
      }
      final r = (strokeWidth + 4) * scale;
      final c = route.points[i];
      canvas.drawCircle(
        c,
        r,
        Paint()..color = reached ? color : const Color(0xFFFFFFFF),
      );
      canvas.drawCircle(
        c,
        r,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5
          ..color = reached ? const Color(0xFFFFFFFF) : color,
      );
    }
  }

  @override
  bool shouldRepaint(_RoutePainter old) =>
      old.route != route ||
      old.color != color ||
      old.trackColor != trackColor ||
      old.strokeWidth != strokeWidth;
}
