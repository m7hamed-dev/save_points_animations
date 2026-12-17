import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:save_points_animations/src/core/fx_curves.dart';
import 'package:save_points_animations/src/core/fx_motion.dart';
import 'package:save_points_animations/src/widgets/fx_focusable.dart';

/// Two glass vessels joined by a tube that move a fixed [step] of points
/// between two balances while showing that their sum never changes.
///
/// The balances are app-owned: [value] is the first vessel's points and the
/// second holds `total − value`. Tapping a vessel (or Enter / Space on it)
/// asks to move [step] points into it from the other one: if the other one
/// holds at least [step], [onChanged] is called at once with the new first
/// value — that is the commit — and when the parent passes it back the
/// vessels animate over [duration]. A glowing flow runs through the tube
/// towards the receiver, the source level falls and the receiver's rises
/// within [transferWindow], and the ripples then calm down. [onAnimationEnd]
/// fires when the picture has settled. If the source holds less than [step],
/// [onInsufficient] is called and nothing moves. Requests are ignored while a
/// transfer is still animating.
///
/// The shown numbers are whole: the source is rounded down and the receiver
/// is always `total` minus it, so the shown sum equals [total] in every frame
/// and no number is ever negative.
///
/// Under reduced motion there is no flow and no ripple; the levels and
/// numbers change at once.
///
/// ```dart
/// FxConnectedVessels(
///   value: gifts,
///   labels: const ['Gifts', 'Purchases'],
///   onChanged: (v) => setState(() => gifts = v),
///   onInsufficient: () => showNotice('Not enough points'),
/// );
/// ```
class FxConnectedVessels extends StatefulWidget {
  /// Creates the two connected vessels.
  ///
  /// ```dart
  /// FxConnectedVessels(value: 200, labels: const ['A', 'B'], onChanged: save);
  /// ```
  const FxConnectedVessels({
    super.key,
    required this.value,
    required this.labels,
    required this.onChanged,
    this.total = 600,
    this.step = 100,
    this.duration = const Duration(milliseconds: 1470),
    this.transferWindow = const Interval(0.08, 0.76, curve: FxCurves.glide),
    this.height = 150,
    this.color = const Color(0xFF2575FC),
    this.glassColor = const Color(0x992575FC),
    this.transferLabel,
    this.onInsufficient,
    this.onAnimationEnd,
  }) : assert(total > 0, 'total must be positive'),
       assert(step > 0, 'step must be positive'),
       assert(value >= 0 && value <= total, 'value must be within 0…total'),
       assert(labels.length == 2, 'labels needs exactly two names');

  /// Points in the first vessel (the one at the start of the reading
  /// direction). The second vessel holds `total − value`.
  ///
  /// ```dart
  /// FxConnectedVessels(value: gifts, labels: names, onChanged: save);
  /// ```
  final int value;

  /// The two vessels' names, first then second, shown above them.
  ///
  /// ```dart
  /// FxConnectedVessels(labels: const ['Gifts', 'Purchases'], value: 200, onChanged: save);
  /// ```
  final List<String> labels;

  /// Commits a transfer: called with the first vessel's new value as soon as
  /// a transfer is accepted (before it animates). Pass the value back as
  /// [value] to play the transfer.
  ///
  /// ```dart
  /// FxConnectedVessels(onChanged: (v) => setState(() => gifts = v), value: gifts, labels: names);
  /// ```
  final ValueChanged<int> onChanged;

  /// The sum of both vessels.
  ///
  /// ```dart
  /// FxConnectedVessels(total: 1000, value: 400, labels: names, onChanged: save);
  /// ```
  final int total;

  /// Points moved by one tap.
  ///
  /// ```dart
  /// FxConnectedVessels(step: 50, value: 200, labels: names, onChanged: save);
  /// ```
  final int step;

  /// How long one transfer animates, flow and settling ripples included.
  ///
  /// ```dart
  /// FxConnectedVessels(duration: const Duration(seconds: 1), value: v, labels: n, onChanged: s);
  /// ```
  final Duration duration;

  /// The part of [duration] in which the points actually move, and its
  /// easing. Outside it the surfaces only ripple and calm down.
  ///
  /// ```dart
  /// FxConnectedVessels(transferWindow: const Interval(0.1, 0.7), value: v, labels: n, onChanged: s);
  /// ```
  final Interval transferWindow;

  /// Height of the vessels.
  ///
  /// ```dart
  /// FxConnectedVessels(height: 120, value: v, labels: n, onChanged: s);
  /// ```
  final double height;

  /// Colour of the liquid and of the flow glow.
  ///
  /// ```dart
  /// FxConnectedVessels(color: const Color(0xFF00B894), value: v, labels: n, onChanged: s);
  /// ```
  final Color color;

  /// Colour of the glass outline and tube.
  ///
  /// ```dart
  /// FxConnectedVessels(glassColor: const Color(0xCCFFFFFF), value: v, labels: n, onChanged: s);
  /// ```
  final Color glassColor;

  /// The accessible name of the button on vessel `to` (0 or 1). Defaults to
  /// `'Move <step> to <label>'`.
  ///
  /// ```dart
  /// FxConnectedVessels(transferLabel: (to) => 'انقل 100 إلى ${names[to]}', value: v, labels: names, onChanged: s);
  /// ```
  final String Function(int to)? transferLabel;

  /// Called instead of a transfer when the source holds less than [step].
  ///
  /// ```dart
  /// FxConnectedVessels(onInsufficient: () => setState(() => notice = true), value: v, labels: n, onChanged: s);
  /// ```
  final VoidCallback? onInsufficient;

  /// Called when a transfer's animation has finished (separate from the
  /// commit, which is [onChanged]).
  ///
  /// ```dart
  /// FxConnectedVessels(onAnimationEnd: () => debugPrint('settled'), value: v, labels: n, onChanged: s);
  /// ```
  final VoidCallback? onAnimationEnd;

  @override
  State<FxConnectedVessels> createState() => _FxConnectedVesselsState();
}

class _FxConnectedVesselsState extends State<FxConnectedVessels>
    with SingleTickerProviderStateMixin, FxMotionAware {
  late final AnimationController _controller =
      AnimationController(vsync: this, duration: widget.duration)
        ..addStatusListener((status) {
          if (status == AnimationStatus.completed && !_jumping) {
            widget.onAnimationEnd?.call();
          }
        });

  /// The first vessel's level when the running transfer began.
  late double _from = widget.value.toDouble();

  /// A request was committed this frame and not yet passed back.
  bool _awaiting = false;

  int get _to => widget.value;

  @override
  void didUpdateWidget(covariant FxConnectedVessels oldWidget) {
    super.didUpdateWidget(oldWidget);
    _controller.duration = widget.duration;
    if (widget.value != oldWidget.value || widget.total != oldWidget.total) {
      // Start from what is on screen now (mid-transfer included).
      _from = _levelOf(
        oldWidget.value,
        _controller.isAnimating ? _controller.value : 1,
      ).clamp(0.0, widget.total.toDouble());
      _awaiting = false;
      if (reduceMotion) {
        _jumpToEnd();
      } else {
        _controller.forward(from: 0);
      }
    }
  }

  @override
  void onReduceMotionChanged(bool reduceMotion) {
    if (reduceMotion && _controller.isAnimating) _jumpToEnd();
  }

  /// Shows the end state at once. Runs during build, so the end is reported
  /// after the frame.
  void _jumpToEnd() {
    _jumping = true;
    _controller.value = 1;
    _jumping = false;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.onAnimationEnd?.call();
    });
  }

  bool _jumping = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// Fraction of the transfer done at animation time [t].
  double _moved(double t) => widget.transferWindow.transform(t.clamp(0, 1));

  /// The first vessel's continuous level at time [t] of a transfer to [to].
  double _levelOf(int to, double t) => _from + (to - _from) * _moved(t);

  /// The whole numbers shown at time [t]: the source rounded down, the
  /// receiver as `total` minus it.
  (int, int) _shown(double t) {
    final total = widget.total;
    final a = _levelOf(_to, t);
    if (_to >= _from) {
      // The second vessel is the source.
      final b = (total - a).floor().clamp(0, total);
      return (total - b, b);
    }
    final first = a.floor().clamp(0, total);
    return (first, total - first);
  }

  void _request(int to) {
    if (_controller.isAnimating || _awaiting) return;
    final step = widget.step;
    final source = to == 0 ? widget.total - widget.value : widget.value;
    if (source < step) {
      widget.onInsufficient?.call();
      return;
    }
    _awaiting = true;
    SchedulerBinding.instance.addPostFrameCallback((_) => _awaiting = false);
    widget.onChanged(to == 0 ? widget.value + step : widget.value - step);
  }

  @override
  Widget build(BuildContext context) {
    final direction = Directionality.of(context);
    final label =
        widget.transferLabel ??
        (int to) => 'Move ${widget.step} to ${widget.labels[to]}';
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : 320.0;
        final vesselWidth = math.min(96.0, width * 0.3);

        Widget vessel(int index) => SizedBox(
          width: vesselWidth,
          child: FxFocusableControl(
            enabled: true,
            onActivate: () => _request(index),
            builder: (context, showFocus) => Semantics(
              button: true,
              label: label(index),
              excludeSemantics: true,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => _request(index),
                child: FxFocusRing(
                  visible: showFocus,
                  color: const Color(0xFF448AFF),
                  borderRadius: BorderRadius.circular(18),
                  child: const SizedBox.expand(),
                ),
              ),
            ),
          ),
        );

        Widget caption(int index, int points) => SizedBox(
          width: vesselWidth + 24,
          child: Column(
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  '$points',
                  textDirection: TextDirection.ltr,
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              Text(
                widget.labels[index],
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 13),
              ),
            ],
          ),
        );

        return AnimatedBuilder(
          animation: _controller,
          builder: (context, _) {
            final t = _controller.isAnimating || _controller.value > 0
                ? _controller.value
                : 1.0;
            final (a, b) = _shown(t);
            final level = _levelOf(_to, t);
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [caption(0, a), caption(1, b)],
                ),
                const SizedBox(height: 8),
                SizedBox(
                  height: widget.height,
                  child: CustomPaint(
                    painter: _VesselsPainter(
                      first: level / widget.total,
                      t: t,
                      animating: _controller.isAnimating && !reduceMotion,
                      towardsFirst: _to >= _from,
                      window: widget.transferWindow,
                      vesselWidth: vesselWidth,
                      firstOnLeft: direction == TextDirection.ltr,
                      color: widget.color,
                      glassColor: widget.glassColor,
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [vessel(0), vessel(1)],
                    ),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }
}

class _VesselsPainter extends CustomPainter {
  _VesselsPainter({
    required this.first,
    required this.t,
    required this.animating,
    required this.towardsFirst,
    required this.window,
    required this.vesselWidth,
    required this.firstOnLeft,
    required this.color,
    required this.glassColor,
  });

  /// The first vessel's fill, 0…1 (the second holds `1 − first`).
  final double first;
  final double t;
  final bool animating;
  final bool towardsFirst;
  final Interval window;
  final double vesselWidth;
  final bool firstOnLeft;
  final Color color;
  final Color glassColor;

  static const double _tubeHeight = 10;
  static const double _tubeLift = 14;

  /// Ripple strength 0…1: follows the transfer's speed, then calms down
  /// between the end of [window] and the end of the animation.
  double _ripple() {
    if (!animating || t < window.begin) return 0;
    const e = 0.01;
    final speed =
        (window.transform(math.min(1, t + e)) - window.transform(t)) / e;
    final calm = t < window.end
        ? 1.0
        : math.pow(1 - (t - window.end) / (1 - window.end), 2).toDouble();
    return math.max(math.min(1.0, speed / 3), 0.6 * calm).clamp(0.0, 1.0);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final left = Rect.fromLTWH(0, 0, vesselWidth, size.height);
    final right = Rect.fromLTWH(
      size.width - vesselWidth,
      0,
      vesselWidth,
      size.height,
    );
    final firstRect = firstOnLeft ? left : right;
    final secondRect = firstOnLeft ? right : left;

    final glass = Paint()
      ..color = glassColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;

    // The tube between the vessels, near their bottoms.
    final tubeY = size.height - _tubeLift - _tubeHeight;
    final tube = Rect.fromLTRB(
      left.right - 1,
      tubeY,
      right.left + 1,
      tubeY + _tubeHeight,
    );
    canvas
      ..drawRect(tube, Paint()..color = color.withValues(alpha: 0.25))
      ..drawLine(tube.topLeft, tube.topRight, glass)
      ..drawLine(tube.bottomLeft, tube.bottomRight, glass);

    final ripple = _ripple();
    _vessel(canvas, firstRect, first, ripple, glass, phase: 0);
    _vessel(canvas, secondRect, 1 - first, ripple, glass, phase: math.pi);

    if (animating) _flow(canvas, tube, firstRect, secondRect);
  }

  void _vessel(
    Canvas canvas,
    Rect rect,
    double fill,
    double ripple,
    Paint glass, {
    required double phase,
  }) {
    final shape = RRect.fromRectAndCorners(
      rect,
      bottomLeft: const Radius.circular(18),
      bottomRight: const Radius.circular(18),
      topLeft: const Radius.circular(6),
      topRight: const Radius.circular(6),
    );
    canvas
      ..save()
      ..clipRRect(shape);
    final inner = rect.deflate(3);
    final surface = inner.bottom - inner.height * fill.clamp(0.0, 1.0);
    final amp = 4 * ripple;
    final path = Path()..moveTo(inner.left, inner.bottom);
    const segments = 24;
    for (var i = 0; i <= segments; i++) {
      final x = inner.left + inner.width * i / segments;
      final y =
          surface +
          amp *
              math.sin(i / segments * 2 * math.pi * 1.5 + t * 18 + phase) *
              (fill > 0 ? 1 : 0);
      path.lineTo(x, y.clamp(inner.top, inner.bottom));
    }
    path
      ..lineTo(inner.right, inner.bottom)
      ..close();
    canvas
      ..drawPath(
        path,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [color.withValues(alpha: 0.75), color],
          ).createShader(inner),
      )
      ..restore()
      ..drawRRect(shape, glass);
  }

  /// A glowing dash running through the tube towards the receiver.
  void _flow(Canvas canvas, Rect tube, Rect firstRect, Rect secondRect) {
    final receiver = towardsFirst ? firstRect : secondRect;
    final toRight = receiver.center.dx > tube.center.dx;
    final travel = (t * 3) % 1;
    final dash = tube.width * 0.35;
    final x0 = toRight
        ? tube.left - dash + (tube.width + dash) * travel
        : tube.right - (tube.width + dash) * travel;
    final rect = Rect.fromLTWH(x0, tube.top + 2, dash, tube.height - 4);
    final envelope = math.sin(math.pi * t).clamp(0.0, 1.0);
    canvas
      ..save()
      ..clipRect(tube)
      ..drawRRect(
        RRect.fromRectAndRadius(rect, const Radius.circular(4)),
        Paint()
          ..shader = LinearGradient(
            colors: toRight
                ? [
                    color.withValues(alpha: 0),
                    color.withValues(alpha: envelope),
                  ]
                : [
                    color.withValues(alpha: envelope),
                    color.withValues(alpha: 0),
                  ],
          ).createShader(rect)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2),
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_VesselsPainter old) =>
      old.first != first ||
      old.t != t ||
      old.animating != animating ||
      old.towardsFirst != towardsFirst ||
      old.window != window ||
      old.vesselWidth != vesselWidth ||
      old.firstOnLeft != firstOnLeft ||
      old.color != color ||
      old.glassColor != glassColor;
}
