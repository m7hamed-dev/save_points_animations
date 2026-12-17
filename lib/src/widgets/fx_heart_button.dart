import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'package:save_points_animations/src/core/fx_curves.dart';
import 'package:save_points_animations/src/core/fx_motion.dart';
import 'package:save_points_animations/src/widgets/fx_focusable.dart';

/// A "like" heart that pops and emits a small burst when toggled on. It is
/// keyboard-focusable; Enter / Space toggle it.
///
/// ```dart
/// FxHeartButton(isLiked: liked, onChanged: (v) => setState(() => liked = v));
/// ```
///
/// The burst and the pop can be tuned. For example, 14 particles flying
/// 67 / 83 px over 650ms, with the shared pulse on both like and unlike:
///
/// ```dart
/// FxHeartButton(
///   isLiked: liked,
///   onChanged: (v) => setState(() => liked = v),
///   burstCount: 14,
///   burstDistances: const [67, 83],
///   burstDuration: const Duration(milliseconds: 650),
///   popScale: FxMotionSpecs.pulseScale,
///   popDuration: FxMotionSpecs.pulseDuration,
///   pulseOnUnlike: true,
/// );
/// ```
///
/// Under the OS "reduce motion" setting the heart fills or empties at once,
/// with no pop and no particles.
class FxHeartButton extends StatefulWidget {
  const FxHeartButton({
    super.key,
    required this.isLiked,
    required this.onChanged,
    this.size = 32,
    this.color = const Color(0xFFE53935),
    this.inactiveColor = const Color(0xFFBDBDBD),
    this.burstCount,
    this.burstDistances,
    this.burstDuration,
    this.popScale,
    this.popDuration,
    this.pulseOnUnlike = false,
  }) : assert(burstCount == null || burstCount > 0);

  final bool isLiked;
  final ValueChanged<bool> onChanged;
  final double size;
  final Color color;
  final Color inactiveColor;

  /// How many particles one burst emits, spread evenly around the heart.
  /// `null` keeps the default of 8.
  ///
  /// ```dart
  /// FxHeartButton(isLiked: liked, onChanged: onLike, burstCount: 14);
  /// ```
  final int? burstCount;

  /// How far, in logical pixels from the heart's center, each particle
  /// travels; particle `i` uses `burstDistances[i % length]`, so `[67, 83]`
  /// alternates a near and a far particle. When set, particles grow to 5px
  /// by a quarter of the burst, shrink to nothing at its end, stay opaque
  /// until half-way and then fade, and up to two bursts may overlap (the
  /// oldest is dropped). `null` keeps the default burst, which reaches the
  /// edge of the button.
  ///
  /// ```dart
  /// FxHeartButton(
  ///   isLiked: liked,
  ///   onChanged: onLike,
  ///   burstDistances: const [67, 83],
  /// );
  /// ```
  final List<double>? burstDistances;

  /// How long one burst lasts. `null` keeps the default of 600ms.
  ///
  /// ```dart
  /// FxHeartButton(
  ///   isLiked: liked,
  ///   onChanged: onLike,
  ///   burstDuration: const Duration(milliseconds: 650),
  /// );
  /// ```
  final Duration? burstDuration;

  /// The heart's scale over the pop, sampled from 0 to 1 (it must end at
  /// 1). `null` keeps the default swell-and-return pop.
  ///
  /// ```dart
  /// FxHeartButton(
  ///   isLiked: liked,
  ///   onChanged: onLike,
  ///   popScale: FxMotionSpecs.pulseScale,
  /// );
  /// ```
  final Animatable<double>? popScale;

  /// How long the pop lasts. `null` uses the burst's duration.
  ///
  /// ```dart
  /// FxHeartButton(
  ///   isLiked: liked,
  ///   onChanged: onLike,
  ///   popDuration: FxMotionSpecs.pulseDuration,
  /// );
  /// ```
  final Duration? popDuration;

  /// Whether un-liking also pops the heart (without particles). Defaults to
  /// `false`: un-liking simply empties the heart.
  ///
  /// ```dart
  /// FxHeartButton(isLiked: liked, onChanged: onLike, pulseOnUnlike: true);
  /// ```
  final bool pulseOnUnlike;

  @override
  State<FxHeartButton> createState() => _FxHeartButtonState();
}

class _FxHeartButtonState extends State<FxHeartButton>
    with TickerProviderStateMixin, FxMotionAware {
  static const Duration _defaultDuration = Duration(milliseconds: 600);

  late final AnimationController _pop;
  late final Ticker _ticker;

  /// Start times (ticker time) of the bursts in flight, oldest first.
  final List<Duration> _bursts = <Duration>[];
  Duration _now = Duration.zero;

  /// Progress (0 → 1) of each burst in flight; repaints the particles.
  final ValueNotifier<List<double>> _progress = ValueNotifier(const []);

  Duration get _burstDuration => widget.burstDuration ?? _defaultDuration;
  Duration get _popDuration => widget.popDuration ?? _burstDuration;
  bool get _specBurst => widget.burstDistances?.isNotEmpty ?? false;

  @override
  void initState() {
    super.initState();
    _pop = AnimationController(
      vsync: this,
      duration: _popDuration,
      // A custom pop scale rests at its end (t = 1).
      value: widget.popScale == null ? 0 : 1,
    );
    _ticker = createTicker(_onTick);
  }

  void _onTick(Duration elapsed) {
    _now = elapsed;
    final total = _burstDuration.inMicroseconds;
    _bursts.removeWhere((start) => (elapsed - start).inMicroseconds >= total);
    _progress.value = [
      for (final start in _bursts) (elapsed - start).inMicroseconds / total,
    ];
    if (_bursts.isEmpty) _ticker.stop();
  }

  void _startBurst() {
    if (!_ticker.isActive) {
      _bursts.clear();
      _now = Duration.zero;
    }
    // One burst at a time by default; up to two overlapping with
    // [FxHeartButton.burstDistances].
    final max = _specBurst ? 2 : 1;
    while (_bursts.length >= max) {
      _bursts.removeAt(0);
    }
    _bursts.add(_now);
    if (!_ticker.isActive) _ticker.start();
  }

  void _celebrate() {
    if (fxReduceMotion(context)) return;
    _pop.forward(from: 0);
    _startBurst();
  }

  void _pulse() {
    if (fxReduceMotion(context)) return;
    _pop.forward(from: 0);
  }

  void _tap() {
    final next = !widget.isLiked;
    HapticFeedback.lightImpact();
    widget.onChanged(next);
    if (next) {
      _celebrate();
    } else if (widget.pulseOnUnlike) {
      _pulse();
    }
  }

  @override
  void didUpdateWidget(covariant FxHeartButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_popDuration != _pop.duration) _pop.duration = _popDuration;
    // Liked from outside (e.g. a double-tap on the photo): pop too. A tap here
    // has already started the pop, so don't restart it.
    if (widget.isLiked && !oldWidget.isLiked && !_pop.isAnimating) {
      _celebrate();
    } else if (!widget.isLiked &&
        oldWidget.isLiked &&
        widget.pulseOnUnlike &&
        !_pop.isAnimating) {
      _pulse();
    }
  }

  @override
  void onReduceMotionChanged(bool reduceMotion) {
    if (!reduceMotion) return;
    _pop.value = widget.popScale == null ? 0 : 1;
    _bursts.clear();
    _ticker.stop();
    _progress.value = const [];
  }

  @override
  void dispose() {
    _ticker.dispose();
    _pop.dispose();
    _progress.dispose();
    super.dispose();
  }

  double _scale(double v) {
    final popScale = widget.popScale;
    if (popScale == null) {
      return widget.isLiked
          ? 1 + math.sin(v.clamp(0.0, 1.0) * math.pi) * 0.45
          : 1.0;
    }
    return widget.isLiked || widget.pulseOnUnlike ? popScale.transform(v) : 1.0;
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      enabled: true,
      toggled: widget.isLiked,
      // Enter / Space toggle the like when it has keyboard focus.
      child: FxFocusableControl(
        enabled: true,
        onActivate: _tap,
        builder: (context, showFocus) => RepaintBoundary(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: _tap,
            child: FxFocusRing(
              visible: showFocus,
              color: widget.color,
              circle: true,
              child: SizedBox.square(
                dimension: widget.size * 1.8,
                child: CustomPaint(
                  painter: _BurstPainter(
                    progress: _progress,
                    color: widget.color,
                    count: widget.burstCount ?? 8,
                    distances: _specBurst ? widget.burstDistances : null,
                  ),
                  child: Center(
                    child: AnimatedBuilder(
                      animation: _pop,
                      builder: (context, child) => Transform.scale(
                        scale: _scale(_pop.value),
                        child: child,
                      ),
                      child: CustomPaint(
                        size: Size.square(widget.size),
                        painter: _HeartPainter(
                          color: widget.isLiked
                              ? widget.color
                              : widget.inactiveColor,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _HeartPainter extends CustomPainter {
  _HeartPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final path = Path()
      ..moveTo(w * 0.5, h * 0.36)
      ..cubicTo(w * 0.5, h * 0.28, w * 0.35, h * 0.08, w * 0.19, h * 0.24)
      ..cubicTo(w * 0.02, h * 0.42, w * 0.14, h * 0.68, w * 0.5, h * 0.92)
      ..cubicTo(w * 0.86, h * 0.68, w * 0.98, h * 0.42, w * 0.81, h * 0.24)
      ..cubicTo(w * 0.65, h * 0.08, w * 0.5, h * 0.28, w * 0.5, h * 0.36)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_HeartPainter oldDelegate) => oldDelegate.color != color;
}

class _BurstPainter extends CustomPainter {
  _BurstPainter({
    required this.progress,
    required this.color,
    required this.count,
    required this.distances,
  }) : super(repaint: progress);

  final ValueListenable<List<double>> progress;
  final Color color;
  final int count;
  final List<double>? distances;

  /// Largest particle diameter of the tuned burst, in logical pixels.
  static const double _maxParticle = 5;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    for (final p in progress.value) {
      if (p <= 0 || p >= 1) continue;
      final distances = this.distances;
      if (distances == null) {
        _paintDefault(canvas, size, center, p);
      } else {
        _paintTuned(canvas, center, p, distances);
      }
    }
  }

  void _paintDefault(Canvas canvas, Size size, Offset center, double p) {
    final maxR = size.shortestSide / 2;
    final paint = Paint()..color = color.withValues(alpha: (1 - p) * 0.8);
    for (var i = 0; i < count; i++) {
      final angle = i / count * 2 * math.pi;
      final r = maxR * p;
      final pos = Offset(
        center.dx + math.cos(angle) * r,
        center.dy + math.sin(angle) * r,
      );
      canvas.drawCircle(pos, 2.5 * (1 - p), paint);
    }
  }

  void _paintTuned(
    Canvas canvas,
    Offset center,
    double p,
    List<double> distances,
  ) {
    // Grows to full size by 25%, then shrinks to nothing at the end.
    final diameter = p < 0.25
        ? _maxParticle * p / 0.25
        : _maxParticle * (1 - p) / 0.75;
    // Opaque until half-way, then fades out.
    final alpha = p < 0.5 ? 1.0 : (1 - p) / 0.5;
    if (diameter <= 0 || alpha <= 0) return;
    final travel = FxCurves.glide.transform(p);
    final paint = Paint()..color = color.withValues(alpha: color.a * alpha);
    for (var i = 0; i < count; i++) {
      final angle = i / count * 2 * math.pi - math.pi / 2;
      final r = distances[i % distances.length] * travel;
      canvas.drawCircle(
        center + Offset(math.cos(angle) * r, math.sin(angle) * r),
        diameter / 2,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_BurstPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.color != color ||
      oldDelegate.count != count ||
      !listEquals(oldDelegate.distances, distances);
}
