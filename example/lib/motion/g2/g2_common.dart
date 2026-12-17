import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:save_points_animations/save_points_animations.dart';

/// Scroll-safe frame for a group-2 scene: centered, padded, never
/// overflowing at narrow widths or with large text.
class G2Frame extends StatelessWidget {
  const G2Frame({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: math.max(0, constraints.maxHeight - 32),
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}

/// The shared pulse (0.72 → 1.13 → 1) on [child] each time [trigger]
/// changes (and when first built, with [onMount]). Skipped under reduced
/// motion.
class G2Pulse extends StatefulWidget {
  const G2Pulse({
    super.key,
    required this.trigger,
    required this.child,
    this.onMount = false,
  });

  final int trigger;
  final Widget child;
  final bool onMount;

  @override
  State<G2Pulse> createState() => _G2PulseState();
}

class _G2PulseState extends State<G2Pulse> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: FxMotionSpecs.pulseDuration,
    value: 1,
  );
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (widget.onMount && !fxReduceMotion(context)) _c.forward(from: 0);
  }

  @override
  void didUpdateWidget(G2Pulse oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.trigger != widget.trigger && !fxReduceMotion(context)) {
      _c.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ScaleTransition(
    scale: _c.drive(FxMotionSpecs.pulseScale),
    child: widget.child,
  );
}

/// The shared rising entrance for [child], played when it is first built
/// (after [delay]) and again whenever [trigger] changes. Under reduced
/// motion it is a light 150ms fade instead.
class G2Rise extends StatefulWidget {
  const G2Rise({
    super.key,
    required this.child,
    this.trigger = 0,
    this.delay = Duration.zero,
  });

  final Widget child;
  final int trigger;
  final Duration delay;

  @override
  State<G2Rise> createState() => _G2RiseState();
}

class _G2RiseState extends State<G2Rise> with SingleTickerProviderStateMixin {
  static const Duration _fade = Duration(milliseconds: 150);

  late final AnimationController _c = AnimationController(vsync: this);
  CurvedAnimation? _progress;
  bool _reduce = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduce = fxReduceMotion(context);
    final first = _c.duration == null;
    _reduce = reduce;
    if (first) _play();
  }

  @override
  void didUpdateWidget(G2Rise oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.trigger != widget.trigger) _play();
  }

  void _play() {
    final total = widget.delay + (_reduce ? _fade : FxMotionSpecs.riseDuration);
    final start = total == Duration.zero
        ? 0.0
        : widget.delay.inMicroseconds / total.inMicroseconds;
    _progress?.dispose();
    _progress = CurvedAnimation(parent: _c, curve: Interval(start, 1));
    _c.duration = total;
    _c.forward(from: 0);
  }

  @override
  void dispose() {
    _progress?.dispose();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final progress = _progress!;
    if (_reduce) {
      return FadeTransition(
        opacity: progress.drive(CurveTween(curve: FxCurves.smoothStep)),
        child: widget.child,
      );
    }
    return FxMotionSpecs.rise(progress, child: widget.child);
  }
}

/// A screen-reader announcement line that is also shown as text.
class G2Status extends StatelessWidget {
  const G2Status(this.message, {super.key});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      child: Text(
        message,
        textAlign: TextAlign.center,
        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}
