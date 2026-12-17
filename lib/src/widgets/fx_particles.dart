import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import 'package:save_points_animations/src/core/fx_motion.dart';

/// An ambient field of slowly drifting particles — a subtle living backdrop
/// for hero sections, splash screens, or empty states.
///
/// ```dart
/// FxParticles(child: const Center(child: Text('Welcome')));
/// ```
class FxParticles extends StatefulWidget {
  const FxParticles({
    super.key,
    this.count = 30,
    this.color = const Color(0x33FFFFFF),
    this.maxRadius = 3,
    this.speed = 0.03,
    this.seed,
    this.child,
  });

  final int count;
  final Color color;
  final double maxRadius;

  /// Drift speed in fractions of the box per second.
  final double speed;

  /// Optional seed for the random layout, so it's reproducible.
  /// When null (the default) the layout is random each time.
  final int? seed;
  final Widget? child;

  @override
  State<FxParticles> createState() => _FxParticlesState();
}

class _FxParticlesState extends State<FxParticles>
    with SingleTickerProviderStateMixin, FxMotionAware {
  late math.Random _random = math.Random(widget.seed);
  late final Ticker _ticker;
  late List<_Particle> _particles;
  Duration _last = Duration.zero;

  // Bumped each tick to drive the painter's `repaint:` without rebuilding the
  // widget subtree (the particle list is mutated in place).
  final ValueNotifier<int> _frame = ValueNotifier<int>(0);

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_tick);
    _particles = List.generate(widget.count, (_) => _spawn());
    _ticker.start();
  }

  // Velocity and size are stored as unit factors and scaled by the current
  // `speed` / `maxRadius` when used, so changing those takes effect at once.
  _Particle _spawn() => _Particle(
    x: _random.nextDouble(),
    y: _random.nextDouble(),
    vx: _random.nextDouble() - 0.5,
    vy: _random.nextDouble() - 0.5,
    radius: _random.nextDouble(),
  );

  @override
  void didUpdateWidget(covariant FxParticles oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.seed != oldWidget.seed) {
      // A new seed is a new layout.
      _random = math.Random(widget.seed);
      _particles = List.generate(widget.count, (_) => _spawn());
    } else if (widget.count != oldWidget.count) {
      // Keep the particles already on screen; add or drop the difference.
      _particles = widget.count < _particles.length
          ? _particles.sublist(0, math.max(0, widget.count))
          : [
              ..._particles,
              for (var i = _particles.length; i < widget.count; i++) _spawn(),
            ];
    }
  }

  @override
  void onReduceMotionChanged(bool reduce) {
    if (reduce) {
      _ticker.stop();
    } else if (!_ticker.isTicking) {
      _last = Duration.zero;
      _ticker.start();
    }
  }

  void _tick(Duration elapsed) {
    final dt = (elapsed - _last).inMicroseconds / 1e6;
    _last = elapsed;
    final speed = widget.speed;
    for (final p in _particles) {
      p.x = (p.x + p.vx * speed * dt + 1) % 1;
      p.y = (p.y + p.vy * speed * dt + 1) % 1;
    }
    _frame.value++;
  }

  @override
  void dispose() {
    _ticker.dispose();
    _frame.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: Stack(
        fit: StackFit.passthrough,
        children: [
          Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(
                painter: _ParticlePainter(
                  _particles,
                  widget.color,
                  widget.maxRadius,
                  repaint: _frame,
                ),
              ),
            ),
          ),
          if (widget.child != null) widget.child!,
        ],
      ),
    );
  }
}

class _Particle {
  _Particle({
    required this.x,
    required this.y,
    required this.vx,
    required this.vy,
    required this.radius,
  });

  double x;
  double y;

  /// Unit velocity in `-0.5..0.5`, scaled by `speed`.
  final double vx;
  final double vy;

  /// Unit size in `0..1`, scaled by `maxRadius`.
  final double radius;
}

class _ParticlePainter extends CustomPainter {
  _ParticlePainter(
    this.particles,
    this.color,
    this.maxRadius, {
    required Listenable repaint,
  }) : super(repaint: repaint);

  final List<_Particle> particles;
  final Color color;
  final double maxRadius;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    for (final p in particles) {
      canvas.drawCircle(
        Offset(p.x * size.width, p.y * size.height),
        1 + p.radius * maxRadius,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_ParticlePainter oldDelegate) =>
      oldDelegate.color != color ||
      oldDelegate.particles != particles ||
      oldDelegate.maxRadius != maxRadius;
}
