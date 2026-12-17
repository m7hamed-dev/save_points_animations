import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

/// A ring that depletes over [duration], with the remaining seconds in the
/// center. Fires [onComplete] at zero.
///
/// ```dart
/// FxCircularCountdown(duration: const Duration(seconds: 10));
/// ```
class FxCircularCountdown extends StatefulWidget {
  const FxCircularCountdown({
    super.key,
    required this.duration,
    this.size = 84,
    this.strokeWidth = 6,
    this.color = const Color(0xFF448AFF),
    this.backgroundColor = const Color(0x22448AFF),
    this.textStyle,
    this.onComplete,
    this.builder,
  });

  final Duration duration;
  final double size;
  final double strokeWidth;
  final Color color;
  final Color backgroundColor;
  final TextStyle? textStyle;
  final VoidCallback? onComplete;

  /// Custom center content given the remaining time.
  final Widget Function(BuildContext context, Duration remaining)? builder;

  @override
  State<FxCircularCountdown> createState() => _FxCircularCountdownState();
}

class _FxCircularCountdownState extends State<FxCircularCountdown>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: _duration);
    _controller
      ..addStatusListener(_onStatus)
      ..forward();
  }

  /// A negative duration (a deadline already passed) counts as zero.
  Duration get _duration =>
      widget.duration.isNegative ? Duration.zero : widget.duration;

  void _onStatus(AnimationStatus status) {
    if (status != AnimationStatus.completed) return;
    // A zero duration completes synchronously in initState / didUpdateWidget,
    // i.e. during build: call back after the frame so it may call setState.
    final binding = SchedulerBinding.instance;
    if (binding.schedulerPhase == SchedulerPhase.persistentCallbacks) {
      binding.addPostFrameCallback((_) {
        if (mounted) widget.onComplete?.call();
      });
    } else {
      widget.onComplete?.call();
    }
  }

  @override
  void didUpdateWidget(covariant FxCircularCountdown oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.duration != widget.duration) {
      _controller.duration = _duration;
      _controller.forward(from: _controller.value);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Duration get _remaining => Duration(
    milliseconds: (_duration.inMilliseconds * (1 - _controller.value)).round(),
  );

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: SizedBox.square(
        dimension: widget.size,
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) {
            final remaining = _remaining;
            // Whole seconds left, rounded up: it reads 0 only once time is up.
            final seconds = (remaining.inMilliseconds / 1000).ceil();
            return Stack(
              alignment: Alignment.center,
              children: [
                Positioned.fill(
                  child: CustomPaint(
                    painter: _RingPainter(
                      fraction: 1 - _controller.value,
                      color: widget.color,
                      backgroundColor: widget.backgroundColor,
                      strokeWidth: widget.strokeWidth,
                    ),
                  ),
                ),
                widget.builder?.call(context, remaining) ??
                    Semantics(
                      liveRegion: true,
                      label: '$seconds seconds remaining',
                      child: Text('$seconds', style: widget.textStyle),
                    ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter({
    required this.fraction,
    required this.color,
    required this.backgroundColor,
    required this.strokeWidth,
  });

  final double fraction;
  final Color color;
  final Color backgroundColor;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final inset = rect.deflate(strokeWidth / 2);
    canvas.drawArc(
      inset,
      0,
      2 * math.pi,
      false,
      Paint()
        ..color = backgroundColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth,
    );
    canvas.drawArc(
      inset,
      -math.pi / 2,
      2 * math.pi * fraction,
      false,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = strokeWidth,
    );
  }

  @override
  bool shouldRepaint(_RingPainter oldDelegate) =>
      oldDelegate.fraction != fraction ||
      oldDelegate.color != color ||
      oldDelegate.backgroundColor != backgroundColor ||
      oldDelegate.strokeWidth != strokeWidth;
}
