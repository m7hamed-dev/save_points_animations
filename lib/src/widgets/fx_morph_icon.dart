import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import 'package:save_points_animations/src/core/fx_motion.dart';

/// An icon that morphs between a hamburger (☰) and a close (✕) as [isOpen]
/// changes — the classic app-bar menu toggle.
///
/// ```dart
/// FxMorphIcon(isOpen: _open, onTap: () => setState(() => _open = !_open));
/// ```
///
/// A change mid-morph reverses from the current shape. The timing can be
/// tuned, e.g. a 470ms morph whose middle bar vanishes within the first
/// 200ms, with the outer bars meeting before they rotate:
///
/// ```dart
/// FxMorphIcon(
///   isOpen: open,
///   duration: const Duration(milliseconds: 470),
///   curve: FxCurves.glide,
///   middleBarDuration: const Duration(milliseconds: 200),
///   staggeredCross: true,
/// );
/// ```
///
/// Under the OS "reduce motion" setting the icon switches at once.
class FxMorphIcon extends StatefulWidget {
  const FxMorphIcon({
    super.key,
    required this.isOpen,
    this.size = 24,
    this.color = const Color(0xFF333333),
    this.strokeWidth = 2,
    this.duration = const Duration(milliseconds: 300),
    this.onTap,
    this.curve = Curves.easeInOut,
    this.middleBarDuration,
    this.staggeredCross = false,
  });

  final bool isOpen;
  final double size;
  final Color color;
  final double strokeWidth;
  final Duration duration;
  final VoidCallback? onTap;

  /// The easing of the morph. Defaults to [Curves.easeInOut].
  ///
  /// ```dart
  /// FxMorphIcon(isOpen: open, curve: FxCurves.glide);
  /// ```
  final Curve curve;

  /// When set, the middle bar shrinks about its center and fades out within
  /// this long from the start of opening (and comes back within the last
  /// this-long of closing). `null` keeps the default: it shrinks toward the
  /// start and fades over the whole [duration].
  ///
  /// ```dart
  /// FxMorphIcon(
  ///   isOpen: open,
  ///   middleBarDuration: const Duration(milliseconds: 200),
  /// );
  /// ```
  final Duration? middleBarDuration;

  /// Whether the outer bars reach the center (by 60% of the morph) before
  /// they finish rotating (from 20% to 100%), so they never cross on the
  /// way. Defaults to `false`: they move and rotate together.
  ///
  /// ```dart
  /// FxMorphIcon(isOpen: open, staggeredCross: true);
  /// ```
  final bool staggeredCross;

  @override
  State<FxMorphIcon> createState() => _FxMorphIconState();
}

class _FxMorphIconState extends State<FxMorphIcon>
    with SingleTickerProviderStateMixin, FxMotionAware {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: widget.duration,
      value: widget.isOpen ? 1 : 0,
    );
  }

  @override
  void didUpdateWidget(covariant FxMorphIcon oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.duration != widget.duration) {
      _controller.duration = widget.duration;
    }
    if (oldWidget.isOpen != widget.isOpen) {
      if (reduceMotion) {
        _controller.value = widget.isOpen ? 1 : 0;
      } else {
        widget.isOpen ? _controller.forward() : _controller.reverse();
      }
    }
  }

  @override
  void onReduceMotionChanged(bool reduceMotion) {
    if (reduceMotion) _controller.value = widget.isOpen ? 1 : 0;
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: GestureDetector(
        onTap: widget.onTap,
        behavior: HitTestBehavior.opaque,
        child: CustomPaint(
          size: Size.square(widget.size),
          painter: _MorphIconPainter(
            animation: _controller,
            color: widget.color,
            strokeWidth: widget.strokeWidth,
            curve: widget.curve,
            middleFraction: _middleFraction,
            staggeredCross: widget.staggeredCross,
          ),
        ),
      ),
    );
  }

  /// The middle bar's share of the morph, or `null` for the default.
  double? get _middleFraction {
    final middle = widget.middleBarDuration;
    if (middle == null) return null;
    final total = widget.duration.inMicroseconds;
    if (total <= 0) return 1;
    return (middle.inMicroseconds / total).clamp(0.0, 1.0);
  }
}

class _MorphIconPainter extends CustomPainter {
  _MorphIconPainter({
    required this.animation,
    required this.color,
    required this.strokeWidth,
    required this.curve,
    required this.middleFraction,
    required this.staggeredCross,
  }) : super(repaint: animation);

  final Animation<double> animation;
  final Color color;
  final double strokeWidth;
  final Curve curve;
  final double? middleFraction;
  final bool staggeredCross;

  // Hoisted out of paint() so they aren't reallocated every frame. The bar
  // paint is fully static; only the middle bar's alpha is reassigned per frame.
  late final Paint _barPaint = Paint()
    ..color = color
    ..strokeWidth = strokeWidth
    ..strokeCap = StrokeCap.round;
  late final Paint _middlePaint = Paint()
    ..strokeWidth = strokeWidth
    ..strokeCap = StrokeCap.round;

  @override
  void paint(Canvas canvas, Size size) {
    final v = animation.value;
    final t = curve.transform(v);
    // Movement toward the center and rotation share t unless staggered.
    final move = staggeredCross
        ? curve.transform((v / 0.6).clamp(0.0, 1.0))
        : t;
    final turn = staggeredCross
        ? curve.transform(((v - 0.2) / 0.8).clamp(0.0, 1.0))
        : t;
    double lerpMove(double a, double b) => a + (b - a) * move;
    double lerpTurn(double a, double b) => a + (b - a) * turn;
    final w = size.width;
    final h = size.height;
    final cx = w / 2;
    final cy = h / 2;
    final half = w * 0.35;

    // Top bar -> one diagonal of the X.
    canvas
      ..save()
      ..translate(cx, lerpMove(h * 0.28, cy))
      ..rotate(lerpTurn(0, math.pi / 4))
      ..drawLine(Offset(-half, 0), Offset(half, 0), _barPaint)
      ..restore();

    // Bottom bar -> other diagonal.
    canvas
      ..save()
      ..translate(cx, lerpMove(h * 0.72, cy))
      ..rotate(lerpTurn(0, -math.pi / 4))
      ..drawLine(Offset(-half, 0), Offset(half, 0), _barPaint)
      ..restore();

    final middleFraction = this.middleFraction;
    if (middleFraction != null) {
      // Middle bar shrinks about its center and fades within its own window.
      final m = middleFraction <= 0
          ? 1.0
          : curve.transform((v / middleFraction).clamp(0.0, 1.0));
      if (m >= 1) return;
      final reach = half * (1 - m);
      canvas.drawLine(
        Offset(cx - reach, cy),
        Offset(cx + reach, cy),
        _middlePaint..color = color.withValues(alpha: color.a * (1 - m)),
      );
      return;
    }

    // Middle bar fades and shrinks away.
    canvas.drawLine(
      Offset(cx - half, cy),
      Offset(cx + half * (1 - t), cy),
      _middlePaint..color = color.withValues(alpha: 1 - t),
    );
  }

  @override
  bool shouldRepaint(_MorphIconPainter oldDelegate) =>
      oldDelegate.color != color ||
      oldDelegate.strokeWidth != strokeWidth ||
      oldDelegate.curve != curve ||
      oldDelegate.middleFraction != middleFraction ||
      oldDelegate.staggeredCross != staggeredCross;
}
