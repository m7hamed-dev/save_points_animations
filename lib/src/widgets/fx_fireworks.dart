import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import 'package:save_points_animations/src/core/fx_motion.dart';

/// Periodic firework bursts over [child] — celebratory particles that radiate,
/// arc under gravity, and fade.
///
/// ```dart
/// FxFireworks(child: const Center(child: Text('Congrats!')));
/// ```
class FxFireworks extends StatefulWidget {
  const FxFireworks({
    super.key,
    this.colors = const [
      Color(0xFFE53935),
      Color(0xFF43A047),
      Color(0xFF1E88E5),
      Color(0xFFFDD835),
      Color(0xFF8E24AA),
    ],
    this.interval = const Duration(milliseconds: 850),
    this.particlesPerBurst = 26,
    this.seed,
    this.child,
  });

  final List<Color> colors;
  final Duration interval;
  final int particlesPerBurst;

  /// Optional seed for the random bursts, so they're reproducible.
  /// When null (the default) bursts are random each time.
  final int? seed;
  final Widget? child;

  @override
  State<FxFireworks> createState() => _FxFireworksState();
}

class _FxFireworksState extends State<FxFireworks>
    with SingleTickerProviderStateMixin, FxMotionAware {
  late final math.Random _random = math.Random(widget.seed);
  late final Ticker _ticker;
  final List<_Burst> _bursts = [];
  double _now = 0;
  double _lastSpawn = 0;
  static const double _life = 1.5;

  // Bumped each tick to drive the painter's `repaint:` without rebuilding the
  // widget subtree (the burst list is mutated in place).
  final ValueNotifier<int> _frame = ValueNotifier<int>(0);

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_tick);
    _ticker.start();
  }

  @override
  void onReduceMotionChanged(bool reduce) {
    if (reduce) {
      _ticker.stop();
      // Settle to a static, empty frame — no lingering half-faded bursts.
      _bursts.clear();
      _frame.value++;
    } else if (!_ticker.isTicking) {
      // A restarted ticker counts from zero again: restart the spawn clock
      // with it, or no burst would spawn until it caught up with the old one.
      _now = 0;
      _lastSpawn = 0;
      _ticker.start();
    }
  }

  // Read by the painter at paint time; ticks only repaint, never rebuild.
  double _clock() => _now;

  void _tick(Duration elapsed) {
    _now = elapsed.inMicroseconds / 1e6;
    final intervalS = widget.interval.inMicroseconds / 1e6;
    if (_now - _lastSpawn >= intervalS) {
      _lastSpawn = _now;
      _spawn();
    }
    _bursts.removeWhere((b) => _now - b.birth > _life);
    _frame.value++;
  }

  void _spawn() {
    final color = widget.colors[_random.nextInt(widget.colors.length)];
    _bursts.add(
      _Burst(
        birth: _now,
        center: Offset(
          0.15 + _random.nextDouble() * 0.7,
          0.15 + _random.nextDouble() * 0.45,
        ),
        color: color,
        particles: List.generate(widget.particlesPerBurst, (i) {
          final angle = i / widget.particlesPerBurst * 2 * math.pi;
          return _Spark(angle: angle, speed: 0.2 + _random.nextDouble() * 0.2);
        }),
      ),
    );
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
                painter: _FireworksPainter(
                  bursts: _bursts,
                  now: _clock,
                  life: _life,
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

class _Spark {
  const _Spark({required this.angle, required this.speed});
  final double angle;
  final double speed;
}

class _Burst {
  const _Burst({
    required this.birth,
    required this.center,
    required this.color,
    required this.particles,
  });
  final double birth;
  final Offset center;
  final Color color;
  final List<_Spark> particles;
}

class _FireworksPainter extends CustomPainter {
  _FireworksPainter({
    required this.bursts,
    required this.now,
    required this.life,
    required Listenable repaint,
  }) : super(repaint: repaint);

  final List<_Burst> bursts;

  /// The current time in seconds, read when painting.
  final double Function() now;
  final double life;

  // One Paint reused for every spark every frame; only its color is mutated.
  final Paint _paint = Paint();

  @override
  void paint(Canvas canvas, Size size) {
    final now = this.now();
    for (final b in bursts) {
      final t = ((now - b.birth) / life).clamp(0.0, 1.0);
      final origin = Offset(
        b.center.dx * size.width,
        b.center.dy * size.height,
      );
      // Eased fade (quadratic) reads more natural than a linear ramp.
      _paint.color = b.color.withValues(alpha: 1 - t * t);
      final spread = size.shortestSide;
      for (final s in b.particles) {
        final dist = s.speed * spread * t;
        final gravity = 0.5 * spread * t * t;
        final pos =
            origin +
            Offset(
              math.cos(s.angle) * dist,
              math.sin(s.angle) * dist + gravity,
            );
        canvas.drawCircle(pos, 2.2 * (1 - t), _paint);
      }
    }
  }

  @override
  bool shouldRepaint(_FireworksPainter oldDelegate) =>
      oldDelegate.bursts != bursts ||
      oldDelegate.now != now ||
      oldDelegate.life != life;
}
