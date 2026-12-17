import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:save_points_animations/src/core/fx_motion.dart';

/// A pointer-driven 3D tilt card with a moving glare highlight — the glossy
/// "trading card" effect.
///
/// ```dart
/// FxTiltGlareCard(child: myCard);
/// ```
///
/// By default it follows a hovering mouse. Set [followTouch] to also follow a
/// finger (touch down and drag tilt it, lifting returns it), give each axis
/// its own limit with [maxTiltXDegrees] / [maxTiltYDegrees], and tune how it
/// chases the pointer ([responseDuration], [responseCurve]) and how it springs
/// back ([returnDuration], [returnCurve]):
///
/// ```dart
/// FxTiltGlareCard(
///   followTouch: true,
///   maxTiltXDegrees: 18.5,
///   maxTiltYDegrees: 19.5,
///   responseDuration: const Duration(milliseconds: 100),
///   responseCurve: FxCurves.glide,
///   returnDuration: const Duration(milliseconds: 560),
///   returnCurve: FxCurves.springBack,
///   child: balanceCard,
/// );
/// ```
///
/// The tilt follows the real pointer position, so it is not mirrored in
/// right-to-left layouts. A new touch during the return resumes from the
/// current angles. Under reduced motion the card stays flat with no glare.
class FxTiltGlareCard extends StatefulWidget {
  /// Creates a tilt card with a glare.
  ///
  /// ```dart
  /// FxTiltGlareCard(maxTilt: 0.2, child: myCard);
  /// ```
  const FxTiltGlareCard({
    super.key,
    required this.child,
    this.maxTilt = 0.18,
    this.glareColor = const Color(0x55FFFFFF),
    this.perspective = 0.001,
    this.maxTiltXDegrees,
    this.maxTiltYDegrees,
    this.followTouch = false,
    this.responseDuration = const Duration(milliseconds: 120),
    this.responseCurve = Curves.easeOut,
    this.returnDuration,
    this.returnCurve,
  });

  /// The card.
  final Widget child;

  /// Maximum tilt in radians at the edges, for both axes unless
  /// [maxTiltXDegrees] / [maxTiltYDegrees] override one.
  final double maxTilt;

  /// The glare color at the pointer (fades to transparent around it).
  final Color glareColor;

  /// Perspective depth (the matrix's (3, 2) entry; smaller = subtler).
  final double perspective;

  /// Maximum rotation about the horizontal (X) axis, in degrees, reached when
  /// the pointer is at the top or bottom edge. `null` uses [maxTilt].
  final double? maxTiltXDegrees;

  /// Maximum rotation about the vertical (Y) axis, in degrees, reached when
  /// the pointer is at the start or end edge. `null` uses [maxTilt].
  final double? maxTiltYDegrees;

  /// Whether a touch (or stylus) press and drag also tilts the card, and
  /// lifting the finger returns it. Off by default: only a hovering mouse
  /// tilts it.
  final bool followTouch;

  /// How long the angles take to catch up with the pointer.
  final Duration responseDuration;

  /// The curve the angles follow toward the pointer.
  final Curve responseCurve;

  /// How long the return to flat takes. `null` uses [responseDuration].
  final Duration? returnDuration;

  /// The curve of the return to flat (an overshooting curve gives a spring).
  /// `null` uses [responseCurve].
  final Curve? returnCurve;

  @override
  State<FxTiltGlareCard> createState() => _FxTiltGlareCardState();
}

class _FxTiltGlareCardState extends State<FxTiltGlareCard>
    with SingleTickerProviderStateMixin, FxMotionAware {
  // Drives the transform/glare without rebuilding widget.child each move.
  final ValueNotifier<_TiltState> _state = ValueNotifier(
    const _TiltState(target: Offset.zero, active: false),
  );

  // The tilt eases from where it is ([_from]) to the pointer ([_state]'s
  // target) along [_curve]; a new target restarts from the current value.
  late final AnimationController _controller = AnimationController(
    vsync: this,
    value: 1,
  );
  Offset _from = Offset.zero;
  Curve _curve = Curves.easeOut;

  Offset get _value => Offset.lerp(
    _from,
    _state.value.target,
    _curve.transform(_controller.value),
  )!;

  void _setState(_TiltState next) {
    final previous = _state.value;
    if (next.target != previous.target) {
      // Freeze the current value (with the curve it was moving along)
      // before switching to the response or return timing.
      _from = _value;
      final returning = !next.active;
      _curve = returning
          ? widget.returnCurve ?? widget.responseCurve
          : widget.responseCurve;
      _controller.duration = returning
          ? widget.returnDuration ?? widget.responseDuration
          : widget.responseDuration;
      _state.value = next;
      _controller.forward(from: 0);
    } else {
      _state.value = next;
    }
  }

  void _reset() {
    // A pointer that went down on the card can still report up / cancel
    // after the card left the tree.
    if (!mounted) return;
    _setState(const _TiltState(target: Offset.zero, active: false));
  }

  @override
  void onReduceMotionChanged(bool reduce) {
    if (reduce) {
      _reset();
      _controller.value = 1;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    _state.dispose();
    super.dispose();
  }

  void _track(Offset local) {
    if (!mounted) return;
    // The laid-out size, not `constraints.biggest`, which is infinite along
    // a scroll view's axis.
    final box = context.findRenderObject();
    final size = box is RenderBox && box.hasSize ? box.size : Size.zero;
    if (size.isEmpty) return;
    _setState(
      _TiltState(
        target: Offset(
          ((local.dx / size.width) * 2 - 1).clamp(-1.0, 1.0),
          ((local.dy / size.height) * 2 - 1).clamp(-1.0, 1.0),
        ),
        active: true,
      ),
    );
  }

  bool _isTouch(PointerEvent event) => event.kind != PointerDeviceKind.mouse;

  static const double _degToRad = math.pi / 180;

  double get _maxX => widget.maxTiltXDegrees == null
      ? widget.maxTilt
      : widget.maxTiltXDegrees! * _degToRad;

  double get _maxY => widget.maxTiltYDegrees == null
      ? widget.maxTilt
      : widget.maxTiltYDegrees! * _degToRad;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final region = MouseRegion(
          // Under reduced motion the tilt/glare is disabled (vestibular
          // trigger) — the card renders statically.
          onEnter: reduceMotion
              ? null
              : (_) => _setState(
                  _TiltState(target: _state.value.target, active: true),
                ),
          onHover: reduceMotion ? null : (event) => _track(event.localPosition),
          onExit: reduceMotion ? null : (_) => _reset(),
          child: AnimatedBuilder(
            animation: Listenable.merge([_controller, _state]),
            child: widget.child,
            builder: (context, child) {
              final value = _value;
              final matrix = Matrix4.identity()
                ..setEntry(3, 2, widget.perspective)
                ..rotateX(-value.dy * _maxX)
                ..rotateY(value.dx * _maxY);
              return Transform(
                transform: matrix,
                alignment: Alignment.center,
                child: Stack(
                  fit: StackFit.passthrough,
                  children: [
                    child!,
                    Positioned.fill(
                      child: IgnorePointer(
                        child: CustomPaint(
                          painter: _GlarePainter(
                            align: Alignment(value.dx, value.dy),
                            color: widget.glareColor,
                            active: _state.value.active,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        );
        if (!widget.followTouch || reduceMotion) return region;
        // A Listener does not join the gesture arena, so a surrounding
        // scroll view or tap handler keeps working.
        return Listener(
          onPointerDown: (e) {
            if (_isTouch(e)) _track(e.localPosition);
          },
          onPointerMove: (e) {
            if (_isTouch(e)) _track(e.localPosition);
          },
          onPointerUp: (e) {
            if (_isTouch(e)) _reset();
          },
          onPointerCancel: (e) {
            if (_isTouch(e)) _reset();
          },
          child: region,
        );
      },
    );
  }
}

class _TiltState {
  const _TiltState({required this.target, required this.active});

  final Offset target;
  final bool active;
}

class _GlarePainter extends CustomPainter {
  _GlarePainter({
    required this.align,
    required this.color,
    required this.active,
  });

  final Alignment align;
  final Color color;
  final bool active;

  @override
  void paint(Canvas canvas, Size size) {
    if (!active) return;
    final center =
        size.center(Offset.zero) +
        Offset(align.x * size.width / 2, align.y * size.height / 2);
    final shader = RadialGradient(colors: [color, color.withValues(alpha: 0)])
        .createShader(
          Rect.fromCircle(center: center, radius: size.shortestSide * 0.7),
        );
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = shader
        ..blendMode = BlendMode.plus,
    );
  }

  @override
  bool shouldRepaint(_GlarePainter oldDelegate) =>
      oldDelegate.align != align ||
      oldDelegate.color != color ||
      oldDelegate.active != active;
}
