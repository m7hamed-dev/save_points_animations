import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import 'package:save_points_animations/src/core/fx_curves.dart';
import 'package:save_points_animations/src/core/fx_motion.dart';
import 'package:save_points_animations/src/core/fx_motion_specs.dart';

/// Builds the content shown in the middle of an [FxLiquidMorph] for [index].
typedef FxLiquidMorphChildBuilder =
    Widget Function(BuildContext context, int index);

/// An organic gradient blob that morphs, liquid-like, each time [index]
/// changes: it stretches tall, then wide, eases back, and settles on a new
/// outline and gradient, while the old content fades out and the new content
/// rises in at its center.
///
/// The morph over [duration] passes through these keyframes (width × height
/// scale, skew), eased with [FxCurves.smoothStep] between keys:
///
/// | at   | scale       | skew |
/// |------|-------------|------|
/// | 0%   | 1.00 × 1.00 | 0°   |
/// | 20%  | 0.87 × 1.14 | −9°  |
/// | 45%  | 1.20 × 0.80 | 7°   |
/// | 70%  | 0.95 × 1.08 | 0°   |
/// | 100% | 1.00 × 1.00 | 0°   |
///
/// The outline is a closed, smooth, star-shaped curve through a ring of
/// control points, so it stays connected and never crosses itself while it
/// interpolates toward the new [index]'s outline. The gradient blends to the
/// new palette over [colorDuration]. The old content fades out over
/// [contentDelay], then the new one enters with the shared rising entrance.
/// The content sits outside the stretch and skew, always centered, and the
/// blob grows with it.
///
/// Changing [index] mid-morph starts a new morph from the current shape,
/// scale and colors. Content is always built for an index, never for a phase
/// of the animation. Under reduced motion there is no stretch or skew: the
/// colors and content cross-fade over 150 ms.
///
/// ```dart
/// FxLiquidMorph(
///   index: offer,
///   palettes: const [
///     [Color(0xFFFF6B9A), Color(0xFFFFB86B)],
///     [Color(0xFF6B8BFF), Color(0xFF6BFFD8)],
///   ],
///   childBuilder: (context, i) => Text(['HELLO10', 'SAVE20'][i]),
/// );
/// ```
class FxLiquidMorph extends StatefulWidget {
  /// Creates a liquid morph showing [index].
  ///
  /// ```dart
  /// FxLiquidMorph(index: 0, palettes: palettes, childBuilder: build);
  /// ```
  const FxLiquidMorph({
    super.key,
    required this.index,
    required this.palettes,
    required this.childBuilder,
    this.duration = const Duration(milliseconds: 1050),
    this.colorDuration = const Duration(milliseconds: 870),
    this.contentDelay = const Duration(milliseconds: 230),
    this.padding = const EdgeInsets.symmetric(horizontal: 44, vertical: 40),
    this.minSize = 160,
  }) : assert(palettes.length > 0, 'palettes must not be empty');

  /// The view to show. Changing it starts a morph.
  final int index;

  /// The gradient colors of each view; view `i` uses
  /// `palettes[i % palettes.length]`. Each palette needs at least one color.
  final List<List<Color>> palettes;

  /// Builds the content for a view.
  final FxLiquidMorphChildBuilder childBuilder;

  /// The length of the shape morph.
  final Duration duration;

  /// How long the gradient takes to blend to the new palette.
  final Duration colorDuration;

  /// When the new content starts to appear (the old one has faded by then).
  final Duration contentDelay;

  /// Space between the content and the blob's bounding box.
  final EdgeInsetsGeometry padding;

  /// The smallest width and height of the blob.
  final double minSize;

  /// The number of control points of every outline.
  static const int contourPoints = 8;

  /// The outline of view [index]: [contourPoints] radius factors in
  /// `0.9..1.0` of the blob's half-size, one per evenly spaced angle.
  ///
  /// ```dart
  /// final radii = FxLiquidMorph.contourFor(1);
  /// ```
  @visibleForTesting
  static List<double> contourFor(int index) => List<double>.generate(
    contourPoints,
    (k) => 0.95 + 0.05 * math.sin(k * 2.1 + index * 1.7),
  );

  @override
  State<FxLiquidMorph> createState() => _FxLiquidMorphState();
}

class _Keys {
  const _Keys(this.sx, this.sy, this.skewDeg);

  final double sx;
  final double sy;
  final double skewDeg;
}

class _FxLiquidMorphState extends State<FxLiquidMorph>
    with SingleTickerProviderStateMixin {
  static const _times = <double>[0, 0.2, 0.45, 0.7, 1];
  static const _sx = <double>[0.87, 1.2, 0.95, 1];
  static const _sy = <double>[1.14, 0.8, 1.08, 1];
  static const _skew = <double>[-9, 7, 0, 0];
  static const _reducedDuration = Duration(milliseconds: 150);

  late final AnimationController _controller = AnimationController(vsync: this)
    ..value = 1;

  // Where the current morph started from.
  _Keys _start = const _Keys(1, 1, 0);
  late List<double> _fromRadii = FxLiquidMorph.contourFor(widget.index);
  late List<Color> _fromColors = _palette(widget.index);

  int? _outgoing;
  late int _incoming = widget.index;
  bool _changed = false;
  bool _reduced = false;

  Duration get _total {
    if (_reduced) return _reducedDuration;
    final contentEnd = widget.contentDelay + FxMotionSpecs.riseDuration;
    var total = widget.duration;
    if (widget.colorDuration > total) total = widget.colorDuration;
    if (contentEnd > total) total = contentEnd;
    return total;
  }

  double get _elapsedMs => _controller.value * _total.inMicroseconds / 1000;

  List<Color> _palette(int index) =>
      widget.palettes[index % widget.palettes.length];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduced = fxReduceMotion(context);
  }

  @override
  void didUpdateWidget(FxLiquidMorph oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.index != oldWidget.index) _morphTo(widget.index);
  }

  void _morphTo(int index) {
    // Start from what is on screen right now.
    _start = _currentKeys();
    _fromRadii = _currentRadii();
    _fromColors = _currentColors();
    final contentStarted =
        _controller.isCompleted || _elapsedMs >= _contentDelayMs;
    final outgoing = contentStarted ? _incoming : _outgoing;
    _outgoing = outgoing == index ? null : outgoing;
    _incoming = index;
    _changed = true;
    _controller.duration = _total;
    _controller.forward(from: 0);
  }

  double get _contentDelayMs =>
      _reduced ? 0 : widget.contentDelay.inMicroseconds / 1000;

  double _ms(Duration d) => d.inMicroseconds / 1000;

  double _shapeT() {
    if (_controller.isCompleted) return 1;
    final ms = _reduced ? _ms(_reducedDuration) : _ms(widget.duration);
    return ms <= 0 ? 1 : (_elapsedMs / ms).clamp(0.0, 1.0);
  }

  double _colorT() {
    if (_controller.isCompleted) return 1;
    final ms = _reduced ? _ms(_reducedDuration) : _ms(widget.colorDuration);
    final t = ms <= 0 ? 1.0 : (_elapsedMs / ms).clamp(0.0, 1.0);
    return FxCurves.smoothStep.transform(t);
  }

  static double _keyed(List<double> values, double from, double t) {
    final all = <double>[from, ...values];
    for (var i = 1; i < _times.length; i++) {
      if (t <= _times[i]) {
        final local = (t - _times[i - 1]) / (_times[i] - _times[i - 1]);
        final e = FxCurves.smoothStep.transform(local.clamp(0.0, 1.0));
        return all[i - 1] + (all[i] - all[i - 1]) * e;
      }
    }
    return all.last;
  }

  _Keys _currentKeys() {
    if (_reduced || _controller.isCompleted) return const _Keys(1, 1, 0);
    final t = _shapeT();
    return _Keys(
      _keyed(_sx, _start.sx, t),
      _keyed(_sy, _start.sy, t),
      _keyed(_skew, _start.skewDeg, t),
    );
  }

  List<double> _currentRadii() {
    final to = FxLiquidMorph.contourFor(_incoming);
    final e = FxCurves.smoothStep.transform(_shapeT());
    return [
      for (var i = 0; i < to.length; i++)
        _fromRadii[i] + (to[i] - _fromRadii[i]) * e,
    ];
  }

  List<Color> _currentColors() {
    final to = _palette(_incoming);
    final n = math.max(math.max(to.length, _fromColors.length), 2);
    final a = _resample(_fromColors, n);
    final b = _resample(to, n);
    final t = _colorT();
    return [for (var i = 0; i < n; i++) Color.lerp(a[i], b[i], t)!];
  }

  static List<Color> _resample(List<Color> colors, int n) {
    if (colors.length == 1) return List<Color>.filled(n, colors.first);
    return List<Color>.generate(n, (i) {
      final pos = i / (n - 1) * (colors.length - 1);
      final lo = pos.floor().clamp(0, colors.length - 1);
      final hi = pos.ceil().clamp(0, colors.length - 1);
      return Color.lerp(colors[lo], colors[hi], pos - lo)!;
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final incoming = KeyedSubtree(
      key: ValueKey<int>(_incoming),
      child: widget.childBuilder(context, _incoming),
    );
    final outgoing = _outgoing == null
        ? null
        : KeyedSubtree(
            key: ValueKey<int>(_outgoing!),
            child: widget.childBuilder(context, _outgoing!),
          );
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final keys = _currentKeys();
        final matrix = Matrix4.diagonal3Values(keys.sx, keys.sy, 1)
          ..multiply(Matrix4.skewX(keys.skewDeg * math.pi / 180));
        final elapsed = _elapsedMs;
        final done = _controller.isCompleted;
        final delay = _contentDelayMs;
        // Outgoing: fades out over the content delay (or the whole
        // cross-fade under reduced motion).
        final outT = done
            ? 1.0
            : _reduced
            ? _controller.value
            : (delay <= 0 ? 1.0 : (elapsed / delay).clamp(0.0, 1.0));
        Widget content;
        if (_reduced) {
          content = Opacity(
            opacity: done || !_changed ? 1 : _controller.value,
            child: incoming,
          );
        } else {
          final riseMs = _ms(FxMotionSpecs.riseDuration);
          final inT = done || !_changed
              ? 1.0
              : ((elapsed - delay) / riseMs).clamp(0.0, 1.0);
          content = FxMotionSpecs.rise(
            AlwaysStoppedAnimation<double>(inT),
            child: incoming,
          );
        }
        content = Semantics(
          container: true,
          liveRegion: _changed,
          child: content,
        );
        return ConstrainedBox(
          constraints: BoxConstraints(
            minWidth: widget.minSize,
            minHeight: widget.minSize,
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              Positioned.fill(
                child: Transform(
                  transform: matrix,
                  alignment: Alignment.center,
                  child: CustomPaint(
                    painter: _LiquidPainter(
                      radii: _currentRadii(),
                      colors: _currentColors(),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: widget.padding,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    if (outgoing != null && outT < 1)
                      ExcludeSemantics(
                        child: Opacity(
                          opacity: FxCurves.smoothStep.transform(1 - outT),
                          child: outgoing,
                        ),
                      ),
                    content,
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _LiquidPainter extends CustomPainter {
  _LiquidPainter({required this.radii, required this.colors});

  final List<double> radii;
  final List<Color> colors;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final path = _liquidPath(size, radii);
    final paint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: colors,
      ).createShader(Offset.zero & size);
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(_LiquidPainter oldDelegate) =>
      !listEquals(oldDelegate.radii, radii) ||
      !listEquals(oldDelegate.colors, colors);
}

/// A closed, smooth outline through [radii] (factors of the half-size of
/// [size]) at evenly spaced angles, joined by quadratic curves through the
/// midpoints. Positive radii give a star-shaped, non-self-intersecting path.
Path _liquidPath(Size size, List<double> radii) {
  final c = size.center(Offset.zero);
  final n = radii.length;
  Offset point(int k) {
    final i = k % n;
    final a = 2 * math.pi * i / n - math.pi / 2;
    return c +
        Offset(
          math.cos(a) * size.width / 2 * radii[i],
          math.sin(a) * size.height / 2 * radii[i],
        );
  }

  Offset mid(Offset a, Offset b) =>
      Offset((a.dx + b.dx) / 2, (a.dy + b.dy) / 2);
  final path = Path();
  final start = mid(point(n - 1), point(0));
  path.moveTo(start.dx, start.dy);
  for (var k = 0; k < n; k++) {
    final p = point(k);
    final m = mid(p, point(k + 1));
    path.quadraticBezierTo(p.dx, p.dy, m.dx, m.dy);
  }
  return path..close();
}
