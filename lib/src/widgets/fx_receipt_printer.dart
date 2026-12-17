import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:save_points_animations/src/core/fx_curves.dart';
import 'package:save_points_animations/src/core/fx_motion.dart';
import 'package:save_points_animations/src/widgets/fx_focusable.dart';

/// Drives an [FxReceiptPrinter] from outside, e.g. from a «Print» button.
///
/// ```dart
/// final printer = FxReceiptPrinterController();
/// FxReceiptPrinter(controller: printer, receipt: const Text('Total 200'));
/// // printer.printReceipt(); … later: printer.tear();
/// ```
class FxReceiptPrinterController {
  _FxReceiptPrinterState? _state;

  void _attach(_FxReceiptPrinterState state) => _state = state;

  void _detach(_FxReceiptPrinterState state) {
    if (identical(_state, state)) _state = null;
  }

  /// Starts printing. Ignored unless the printer is idle, so a receipt is
  /// never printed twice.
  ///
  /// ```dart
  /// ElevatedButton(onPressed: printer.printReceipt, child: const Text('Print'));
  /// ```
  void printReceipt() => _state?._print();

  /// Tears off a fully printed receipt. Ignored at any other time.
  ///
  /// ```dart
  /// TextButton(onPressed: printer.tear, child: const Text('Tear off'));
  /// ```
  void tear() => _state?._tearOff();
}

enum _Phase { idle, printing, printed, tearing }

/// A thermal receipt printer: a fixed slot that feeds [receipt] out in short
/// steps, then lets the user tear the paper off.
///
/// At rest only the jagged edge of the paper peeks out of the slot. A tap on
/// the printer (or [FxReceiptPrinterController.printReceipt], or Enter while
/// focused) feeds the paper out in [steps] close jerks over [printDuration]
/// while the status light blinks; nothing ever shows above the slot. When it
/// is fully out, [onPrinted] fires. Dragging the paper down more than
/// [tearDistance] and letting go — or tapping it — tears it off: it tilts with
/// the drag, slides away fading over [tearDuration] and the printer resets.
/// A shorter drag springs back, and a drag while printing does nothing.
///
/// Under reduced motion the receipt appears whole with a light fade and is
/// torn off with a light fade; the tear threshold stays the same.
///
/// ```dart
/// FxReceiptPrinter(
///   receipt: const Text('Total 200 · SAVE20'),
///   onPrinted: () => setState(() => printed = true),
///   onTorn: () => setState(() => printed = false),
/// );
/// ```
class FxReceiptPrinter extends StatefulWidget {
  /// Creates a receipt printer for [receipt].
  ///
  /// ```dart
  /// FxReceiptPrinter(receipt: const Text('SAVE20'));
  /// ```
  const FxReceiptPrinter({
    super.key,
    required this.receipt,
    this.controller,
    this.steps = 11,
    this.printDuration = const Duration(milliseconds: 1450),
    this.tearDistance = 44,
    this.tearDuration = const Duration(milliseconds: 620),
    this.color = const Color(0xFF2B2F36),
    this.paperColor = const Color(0xFFFFFFFF),
    this.lightColor = const Color(0xFF34C759),
    this.onPrinted,
    this.onTorn,
  }) : assert(steps > 0, 'steps must be positive');

  /// The receipt's content, laid out on the paper. The paper is as long as
  /// this content.
  ///
  /// ```dart
  /// FxReceiptPrinter(receipt: Column(children: lines));
  /// ```
  final Widget receipt;

  /// Optional controller to print or tear from outside.
  ///
  /// ```dart
  /// FxReceiptPrinter(controller: printer, receipt: content);
  /// ```
  final FxReceiptPrinterController? controller;

  /// How many feed jerks the paper comes out in.
  ///
  /// ```dart
  /// FxReceiptPrinter(steps: 8, receipt: content);
  /// ```
  final int steps;

  /// How long printing takes from the first jerk to the last.
  ///
  /// ```dart
  /// FxReceiptPrinter(printDuration: const Duration(seconds: 2), receipt: r);
  /// ```
  final Duration printDuration;

  /// How far (px) the paper must be pulled down before a release tears it.
  ///
  /// ```dart
  /// FxReceiptPrinter(tearDistance: 60, receipt: content);
  /// ```
  final double tearDistance;

  /// How long the torn paper takes to slide away and fade.
  ///
  /// ```dart
  /// FxReceiptPrinter(tearDuration: const Duration(milliseconds: 500), receipt: r);
  /// ```
  final Duration tearDuration;

  /// Colour of the printer body.
  ///
  /// ```dart
  /// FxReceiptPrinter(color: const Color(0xFF1C1F24), receipt: content);
  /// ```
  final Color color;

  /// Colour of the thermal paper (white in both themes by default).
  ///
  /// ```dart
  /// FxReceiptPrinter(paperColor: const Color(0xFFFFFDF5), receipt: content);
  /// ```
  final Color paperColor;

  /// Colour of the status light.
  ///
  /// ```dart
  /// FxReceiptPrinter(lightColor: const Color(0xFF00C2A8), receipt: content);
  /// ```
  final Color lightColor;

  /// Called once the receipt is fully printed.
  ///
  /// ```dart
  /// FxReceiptPrinter(onPrinted: () => setState(() => printed = true), receipt: r);
  /// ```
  final VoidCallback? onPrinted;

  /// Called when the receipt is torn off (when the tear is decided, before
  /// the paper has finished sliding away).
  ///
  /// ```dart
  /// FxReceiptPrinter(onTorn: () => setState(() => printed = false), receipt: r);
  /// ```
  final VoidCallback? onTorn;

  @override
  State<FxReceiptPrinter> createState() => _FxReceiptPrinterState();
}

class _FxReceiptPrinterState extends State<FxReceiptPrinter>
    with TickerProviderStateMixin, FxMotionAware {
  static const double _teaser = 6;
  static const double _headHeight = 44;
  static const Duration _fade = Duration(milliseconds: 150);
  static const Duration _springDuration = Duration(milliseconds: 300);

  late final AnimationController _feed = AnimationController(
    vsync: this,
    duration: widget.printDuration,
  )..addStatusListener(_onFeedStatus);

  /// Drives tear-off and spring-back from the paper's current drag pose.
  late final AnimationController _motion = AnimationController(vsync: this)
    ..addListener(_onMotion)
    ..addStatusListener(_onMotionStatus);

  /// The paper's visible pose (drag offset, tilt, opacity), repainted without
  /// rebuilding the receipt.
  final ValueNotifier<_PaperPose> _pose = ValueNotifier(const _PaperPose());

  /// Feed progress 0…1 as the paper shows it (stepped while printing).
  final ValueNotifier<double> _fed = ValueNotifier(0);

  _Phase _phase = _Phase.idle;
  _PaperPose _from = const _PaperPose();
  _PaperPose _to = const _PaperPose();
  Curve _curve = Curves.linear;
  bool _dragging = false;
  Offset _drag = Offset.zero;
  Offset _lastFinger = Offset.zero;

  @override
  void initState() {
    super.initState();
    widget.controller?._attach(this);
    _feed.addListener(_onFeed);
  }

  @override
  void didUpdateWidget(covariant FxReceiptPrinter oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.controller, widget.controller)) {
      oldWidget.controller?._detach(this);
      widget.controller?._attach(this);
    }
    if (oldWidget.printDuration != widget.printDuration &&
        _phase != _Phase.printing) {
      _feed.duration = widget.printDuration;
    }
  }

  @override
  void dispose() {
    widget.controller?._detach(this);
    _feed.dispose();
    _motion.dispose();
    _pose.dispose();
    _fed.dispose();
    super.dispose();
  }

  // ── Printing ──────────────────────────────────────────────────────────

  /// Stepped feed: each of the [FxReceiptPrinter.steps] jerks moves during
  /// its first 70% (eased with [FxCurves.glide]) and pauses for the rest.
  double _stepped(double t) {
    if (t >= 1) return 1;
    final n = widget.steps;
    final s = t * n;
    final k = s.floor();
    final f = s - k;
    final move = f < 0.7 ? FxCurves.glide.transform(f / 0.7) : 1.0;
    return (k + move) / n;
  }

  /// Whether the status light is lit at feed time [t].
  bool _lightOn(double t) {
    if (_phase != _Phase.printing) return _phase == _Phase.printed;
    final s = t * widget.steps;
    return s - s.floor() < 0.7;
  }

  void _onFeed() {
    _fed.value = reduceMotion ? 1 : _stepped(_feed.value);
  }

  void _print() {
    if (!mounted || _phase != _Phase.idle) return;
    setState(() => _phase = _Phase.printing);
    _pose.value = reduceMotion
        ? const _PaperPose(opacity: 0)
        : const _PaperPose();
    if (reduceMotion) {
      _fed.value = 1;
      _animatePose(
        const _PaperPose(),
        _fade,
        FxCurves.smoothStep,
        then: _finishPrint,
      );
    } else {
      _feed
        ..duration = widget.printDuration
        ..forward(from: 0);
    }
  }

  VoidCallback? _then;

  void _onFeedStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed && _phase == _Phase.printing) {
      _finishPrint();
    }
  }

  void _finishPrint() {
    if (!mounted) return;
    setState(() => _phase = _Phase.printed);
    _fed.value = 1;
    widget.onPrinted?.call();
  }

  // ── Tearing ───────────────────────────────────────────────────────────

  void _animatePose(
    _PaperPose to,
    Duration duration,
    Curve curve, {
    VoidCallback? then,
  }) {
    _from = _pose.value;
    _to = to;
    _curve = curve;
    _then = then;
    _motion
      ..duration = duration
      ..forward(from: 0);
  }

  void _onMotion() {
    _pose.value = _PaperPose.lerp(_from, _to, _curve.transform(_motion.value));
  }

  void _onMotionStatus(AnimationStatus status) {
    if (status != AnimationStatus.completed) return;
    final then = _then;
    _then = null;
    then?.call();
  }

  void _tearOff() {
    if (!mounted || _phase != _Phase.printed) return;
    _dragging = false;
    setState(() => _phase = _Phase.tearing);
    widget.onTorn?.call();
    final now = _pose.value;
    if (reduceMotion) {
      _animatePose(
        now.copyWith(opacity: 0),
        _fade,
        FxCurves.smoothStep,
        then: _reset,
      );
    } else {
      _animatePose(
        now.copyWith(dy: now.dy + 140, opacity: 0),
        widget.tearDuration,
        FxCurves.glide,
        then: _reset,
      );
    }
  }

  void _reset() {
    if (!mounted) return;
    _feed.value = 0;
    _fed.value = 0;
    _pose.value = const _PaperPose();
    setState(() => _phase = _Phase.idle);
  }

  void _onDragStart(DragStartDetails details) {
    if (_phase != _Phase.printed) return;
    _motion.stop();
    _then = null;
    _dragging = true;
    // Resume from the visible pose: the tilt maps back to its sideways pull.
    _drag = Offset(_pose.value.tilt * 180 / math.pi / 0.1, _pose.value.dy);
    _lastFinger = details.globalPosition;
  }

  void _onDragUpdate(DragUpdateDetails details) {
    if (!_dragging || _phase != _Phase.printed) return;
    _drag += details.globalPosition - _lastFinger;
    _lastFinger = details.globalPosition;
    final dy = math.max(0.0, _drag.dy);
    // Tilt with the sideways pull: 0.1° per px, at most ±8°.
    final tilt = (_drag.dx * 0.1).clamp(-8.0, 8.0) * math.pi / 180;
    _pose.value = _PaperPose(dx: 0, dy: dy, tilt: tilt);
  }

  void _onDragEnd(DragEndDetails details) => _endDrag();

  void _endDrag() {
    if (!_dragging) return;
    _dragging = false;
    if (_phase != _Phase.printed) return;
    if (_pose.value.dy > widget.tearDistance) {
      _tearOff();
    } else if (reduceMotion) {
      _pose.value = const _PaperPose();
    } else {
      _animatePose(const _PaperPose(), _springDuration, FxCurves.springBack);
    }
  }

  void _onPaperTap() {
    if (_phase == _Phase.printed) _tearOff();
  }

  void _activate() {
    if (_phase == _Phase.idle) {
      _print();
    } else if (_phase == _Phase.printed) {
      _tearOff();
    }
  }

  @override
  Widget build(BuildContext context) {
    final paper = GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _onPaperTap,
      // A vertical drag (it wins over an enclosing scroll view); the
      // sideways pull for the tilt is read from the finger's position.
      onVerticalDragStart: _onDragStart,
      onVerticalDragUpdate: _onDragUpdate,
      onVerticalDragEnd: _onDragEnd,
      onVerticalDragCancel: _endDrag,
      child: ValueListenableBuilder<_PaperPose>(
        valueListenable: _pose,
        builder: (context, pose, child) => Opacity(
          opacity: pose.opacity.clamp(0.0, 1.0),
          child: Transform.translate(
            offset: Offset(pose.dx, pose.dy),
            child: Transform.rotate(
              angle: pose.tilt,
              alignment: Alignment.topCenter,
              child: child,
            ),
          ),
        ),
        child: ExcludeSemantics(
          excluding: _phase != _Phase.printed,
          child: Semantics(
            container: true,
            liveRegion: _phase == _Phase.printed,
            child: MergeSemantics(
              child: _Paper(color: widget.paperColor, child: widget.receipt),
            ),
          ),
        ),
      ),
    );

    return FxFocusableControl(
      enabled: _phase == _Phase.idle || _phase == _Phase.printed,
      onActivate: _activate,
      builder: (context, showFocus) => FxFocusRing(
        visible: showFocus,
        color: const Color(0xFF448AFF),
        borderRadius: BorderRadius.circular(12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _print,
              child: AnimatedBuilder(
                animation: _feed,
                builder: (context, _) => CustomPaint(
                  size: const Size.fromHeight(_headHeight),
                  painter: _HeadPainter(
                    color: widget.color,
                    lightColor: widget.lightColor,
                    lit: _lightOn(_feed.value),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              child: ClipRect(
                clipper: const _BelowSlot(),
                child: _PaperFeed(fed: _fed, teaser: _teaser, child: paper),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

@immutable
class _PaperPose {
  const _PaperPose({this.dx = 0, this.dy = 0, this.tilt = 0, this.opacity = 1});

  final double dx;
  final double dy;
  final double tilt;
  final double opacity;

  _PaperPose copyWith({double? dy, double? opacity}) => _PaperPose(
    dx: dx,
    dy: dy ?? this.dy,
    tilt: tilt,
    opacity: opacity ?? this.opacity,
  );

  static _PaperPose lerp(_PaperPose a, _PaperPose b, double t) => _PaperPose(
    dx: a.dx + (b.dx - a.dx) * t,
    dy: a.dy + (b.dy - a.dy) * t,
    tilt: a.tilt + (b.tilt - a.tilt) * t,
    opacity: a.opacity + (b.opacity - a.opacity) * t,
  );
}

/// Clips everything above the slot (the top of the paper area); the torn
/// paper may still slide out below and to the sides.
class _BelowSlot extends CustomClipper<Rect> {
  const _BelowSlot();

  @override
  Rect getClip(Size size) =>
      Rect.fromLTRB(-size.width, 0, size.width * 2, size.height + 4000);

  @override
  bool shouldReclip(_BelowSlot oldClipper) => false;
}

/// The paper: the receipt on thermal paper with a jagged bottom edge.
class _Paper extends StatelessWidget {
  const _Paper({required this.color, required this.child});

  final Color color;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            color: color,
            border: const Border.symmetric(
              vertical: BorderSide(color: Color(0x1F000000)),
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
            child: DefaultTextStyle.merge(
              style: const TextStyle(color: Color(0xFF1F2328)),
              child: child,
            ),
          ),
        ),
        CustomPaint(
          size: const Size.fromHeight(_FxReceiptPrinterState._teaser),
          painter: _JaggedEdgePainter(color),
        ),
      ],
    );
  }
}

class _JaggedEdgePainter extends CustomPainter {
  const _JaggedEdgePainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    const tooth = 8.0;
    final path = Path()..moveTo(0, 0);
    final count = math.max(1, (size.width / tooth).round());
    final w = size.width / count;
    for (var i = 0; i < count; i++) {
      path
        ..lineTo(i * w + w / 2, size.height)
        ..lineTo((i + 1) * w, 0);
    }
    path.close();
    canvas
      ..drawPath(path, Paint()..color = color)
      ..drawPath(
        path,
        Paint()
          ..color = const Color(0x1F000000)
          ..style = PaintingStyle.stroke,
      );
  }

  @override
  bool shouldRepaint(_JaggedEdgePainter old) => old.color != color;
}

class _HeadPainter extends CustomPainter {
  const _HeadPainter({
    required this.color,
    required this.lightColor,
    required this.lit,
  });

  final Color color;
  final Color lightColor;
  final bool lit;

  @override
  void paint(Canvas canvas, Size size) {
    final body = RRect.fromRectAndCorners(
      Offset.zero & size,
      topLeft: const Radius.circular(12),
      topRight: const Radius.circular(12),
      bottomLeft: const Radius.circular(6),
      bottomRight: const Radius.circular(6),
    );
    canvas.drawRRect(body, Paint()..color = color);
    // The slot the paper comes out of.
    final slot = Rect.fromLTRB(
      12,
      size.height - 5,
      size.width - 12,
      size.height,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(slot, const Radius.circular(2)),
      Paint()..color = const Color(0xFF0B0C0E),
    );
    final light = Offset(size.width - 20, 16);
    if (lit) {
      canvas.drawCircle(
        light,
        9,
        Paint()
          ..color = lightColor.withValues(alpha: 0.35)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
      );
    }
    canvas.drawCircle(
      light,
      4.5,
      Paint()..color = lit ? lightColor : lightColor.withValues(alpha: 0.3),
    );
  }

  @override
  bool shouldRepaint(_HeadPainter old) =>
      old.color != color || old.lightColor != lightColor || old.lit != lit;
}

/// Reserves the paper's full height and paints it shifted up so that only
/// the fed part, `teaser + (height − teaser) × fed`, shows below the slot.
class _PaperFeed extends SingleChildRenderObjectWidget {
  const _PaperFeed({
    required this.fed,
    required this.teaser,
    required super.child,
  });

  final ValueNotifier<double> fed;
  final double teaser;

  @override
  _RenderPaperFeed createRenderObject(BuildContext context) =>
      _RenderPaperFeed(fed, teaser);

  @override
  void updateRenderObject(BuildContext context, _RenderPaperFeed renderObject) {
    renderObject
      ..fed = fed
      ..teaser = teaser;
  }
}

class _RenderPaperFeed extends RenderProxyBox {
  _RenderPaperFeed(this._fed, this._teaser);

  ValueNotifier<double> _fed;
  set fed(ValueNotifier<double> value) {
    if (identical(value, _fed)) return;
    if (attached) {
      _fed.removeListener(markNeedsPaint);
      value.addListener(markNeedsPaint);
    }
    _fed = value;
    markNeedsPaint();
  }

  double _teaser;
  set teaser(double value) {
    if (value == _teaser) return;
    _teaser = value;
    markNeedsPaint();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _fed.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    _fed.removeListener(markNeedsPaint);
    super.detach();
  }

  Offset get _shift {
    final h = size.height;
    final shown = _teaser + (h - _teaser) * _fed.value.clamp(0.0, 1.0);
    return Offset(0, shown - h);
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (child != null) context.paintChild(child!, offset + _shift);
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    final s = _shift;
    transform.multiply(Matrix4.translationValues(s.dx, s.dy, 0));
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    final s = _shift;
    if (position.dy < 0) return false;
    return result.addWithPaintOffset(
      offset: s,
      position: position,
      hitTest: (result, transformed) =>
          child?.hitTest(result, position: transformed) ?? false,
    );
  }
}
